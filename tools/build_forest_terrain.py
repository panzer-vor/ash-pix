"""
灰松林地面合成器 v2：三层台地。

布局（与 forest.gd 同一份常量，改动两边同步）：
- 西台地（中，开局区）：环路道路网，入口在西南
- 北高地（高，封锁）：地图东北，密林
- 中央谷地（低，封锁）：水潭、头目老巢、南口
- 台地之间石崖带（远古森林包 cliff-face/lip），断口一处可跳下
- 道路模型改为「中心线 + 半宽」的走廊，GDScript 侧用点到线段距离判定

分层（先画下层）：
1. 台地草地基底（每层色调不同：高地暖亮、谷地湿暗）
2. 土路（仅西台地）：HardSand 三档 + 软边草指
3. 石崖带：草唇(高侧) + 石面(低侧) + 崖底阴影，断口处土坡
4. 水潭：teal 水面 + 石岸圈 + 水线阴影

输出 godot/assets/forest/ground-terrain.png（2240×1900，含上方 220 留边）。
"""

import math
import os

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

SRC = r"D:\workspace\wuqi-pixel\sources\图片\Environment"
ASSETS = r"D:\workspace\wuqi-pixel\godot\assets\forest"
ANCIENT = os.path.join(ASSETS, "ancient")
OUT = os.path.join(ASSETS, "ground-terrain.png")
PREVIEW = r"D:\workspace\wuqi-pixel\tools\_terrain_preview.png"
DEBUG_MASK = r"D:\workspace\wuqi-pixel\tools\_terrain_mask.png"

# --- forest.gd 常量，改动时要两边同步 ---
MAP_W = 2240
MAP_H = 1680
TOP_PAD = 220
TAU = math.tau

W = MAP_W
H = MAP_H + TOP_PAD

SEED = 20261116

# 道路中心线（地图坐标）+ 半宽。西台地：入口 + 北环 + 南环 + 塌方岔路 + 池塘小径。
ROAD_HW = 46.0
ROADS_MAP = [
    # 入口直路
    [(20, 1040), (260, 1020), (460, 1000)],
    # 北环
    [(460, 1000), (425, 785), (330, 610), (270, 475), (385, 375), (600, 395),
     (695, 550), (675, 765), (580, 920), (460, 1000)],
    # 南环
    [(460, 1000), (500, 1215), (425, 1430), (330, 1565), (465, 1640),
     (675, 1620), (755, 1470), (715, 1235), (580, 1080), (460, 1000)],
    # 塌方岔路（坡道，被挡死）
    [(675, 765), (790, 690), (870, 660)],
    # 南环通往开局池塘的短径
    [(425, 1430), (455, 1405)],
]
# 谷地小路（纯装饰，画淡土路，后续才开放）：断口下 → 头目老巢 → 绕水潭 → 塌石阶
VALLEY_ROAD_HW = 34.0
VALLEY_ROADS_MAP = [
    [(995, 1375), (1200, 1480), (1420, 1250), (1450, 1210)],
    [(1450, 1210), (1600, 1040), (1680, 820), (1670, 560)],
]
# 北高地小路（纯装饰）：坡道上方 → 东口
HIGHLAND_ROAD_HW = 30.0
HIGHLAND_ROADS_MAP = [
    [(1000, 400), (1250, 360), (1550, 380), (1850, 350), (2120, 300)],
]
# 头目老巢（地图坐标，地面压暗一圈）
DEN = (1450.0, 1210.0, 58.0)

# 台地分界线（画布坐标）
CLIFF_JUNCTION_X = 950.0   # 竖崖大致位置
CLIFF_JUNCTION_Y = 650.0   # 三条崖线交汇处（画布 y）
CLIFF_X2_WOB = (18.0, 0.010)   # 上段（西台地|北高地）摆动 amp/freq
CLIFF_X_WOB = (25.0, 0.008, 12.0, 0.023)
CLIFF_Y_WOB = (22.0, 0.009, 10.0, 0.021)
FACE_W = 64.0       # 石面带宽
LIP_W = 14.0        # 草唇带宽
SHADOW_W = 18.0     # 崖底阴影带
GAP_Y = (1340.0, 1410.0)  # 断口（画布 y 区间，石面变土坡）

# 水潭（画布坐标）
POND = (1430.0, 1050.0, 165.0, 90.0)   # 东谷后期水潭：cx, cy, rx, ry
STARTER_POND = (575.0, 1390.0 + TOP_PAD, 112.0, 68.0)  # 开局南环池塘
POND_RING_W = 26.0
POND_LIP_W = 14.0
WATER_RGB = np.array([51.0, 166.0, 138.0]) / 255.0
WATER_DEEP = np.array([26.0, 96.0, 86.0]) / 255.0


def block_noise(shape, cell, rng):
    gh, gw = shape[0] // cell + 2, shape[1] // cell + 2
    grid = rng.random((gh, gw)) * 2.0 - 1.0
    full = np.repeat(np.repeat(grid, cell, axis=0), cell, axis=1)
    return full[: shape[0], : shape[1]]


def load_rgb(rel):
    return np.array(Image.open(os.path.join(SRC, rel)).convert("RGB"), dtype=np.float32) / 255.0


def load_asset(path):
    return np.array(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0


def tile_arr(tex, h, w):
    th, tw = tex.shape[:2]
    yy, xx = np.meshgrid(np.arange(h) % th, np.arange(w) % tw, indexing="ij")
    return tex[yy, xx]


def lowfreq_mask(size, seed):
    rng = np.random.default_rng(seed)
    yy, xx = np.meshgrid(np.arange(size), np.arange(size), indexing="ij")
    u = xx / float(size) * TAU
    v = yy / float(size) * TAU
    field = np.zeros((size, size), dtype=np.float32)
    for fx in (1, 2, 3):
        for fy in (1, 2, 3):
            ph = rng.uniform(0, TAU)
            amp = 1.0 / (fx + fy)
            field += amp * np.cos(fx * u + fy * v * rng.choice([-1, 1]) + ph)
    return (field - field.min()) / (field.max() - field.min() + 1e-6)


def upsample_tile(field, h, w):
    reps_y = h // field.shape[0] + 1
    reps_x = w // field.shape[1] + 1
    return np.tile(field, (reps_y, reps_x))[:h, :w]


def grade_sand(tex, light):
    srgb = np.clip(tex, 0.0, 1.0) ** (1.0 / 2.2)
    out = np.zeros_like(srgb)
    out[:, :, 0] = srgb[:, :, 0] * (0.98 + light * 0.10) + 0.10 + light * 0.04
    out[:, :, 1] = srgb[:, :, 1] * (0.74 + light * 0.08) + 0.055 + light * 0.03
    out[:, :, 2] = srgb[:, :, 2] * (0.55 + light * 0.05) + 0.028 + light * 0.02
    return np.clip(out, 0.0, 1.0)


# ---------- 几何：走廊距离场 ----------

def seg_distance(px, py, a, b):
    """全场像素到线段 ab 的距离"""
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy
    if L2 < 1e-6:
        return np.hypot(px - ax, py - ay)
    t = np.clip(((px - ax) * dx + (py - ay) * dy) / L2, 0.0, 1.0)
    return np.hypot(px - (ax + t * dx), py - (ay + t * dy))


def corridor_sd(px, py, roads, hw):
    """距离场：负值在走廊内。外加平滑低频漂移让路带蜿蜒。"""
    sd = None
    for line in roads:
        for i in range(len(line) - 1):
            d = seg_distance(px, py, line[i], line[i + 1]) - hw
            sd = d if sd is None else np.minimum(sd, d)
    drift = 7.0 * np.sin((px + py) * 0.006) + 4.0 * np.sin(py * 0.013 + 2.0)
    return sd + drift


# ---------- 台地分界 ----------

def cliff_x_upper(yy):
    amp, fq = CLIFF_X2_WOB
    return CLIFF_JUNCTION_X + amp * np.sin(yy * fq)


def cliff_x_lower(yy):
    a1, f1, a2, f2 = CLIFF_X_WOB
    return CLIFF_JUNCTION_X + a1 * np.sin(yy * f1 + 1.3) + a2 * np.sin(yy * f2)


def cliff_y(xx):
    a1, f1, a2, f2 = CLIFF_Y_WOB
    return CLIFF_JUNCTION_Y + a1 * np.sin(xx * f1 + 0.7) + a2 * np.sin(xx * f2)


def tier_masks(yy, xx):
    """返回 (A 西台地, C 北高地, B 谷地) 三个布尔场。画布坐标。"""
    upper = yy < CLIFF_JUNCTION_Y
    bx = np.where(upper, cliff_x_upper(yy), cliff_x_lower(yy))
    by = cliff_y(xx)
    A = xx < bx
    C = (~A) & (yy < by)
    B = (~A) & (~C)
    return A, C, B


# ---------- 石崖带 ----------

def make_face_sampler():
    faces = [load_asset(os.path.join(ANCIENT, f"cliff-face-{i}.png")) for i in range(3)]
    lip = load_asset(os.path.join(ANCIENT, "cliff-lip.png"))
    # 石面压暗一点点融进我们的 palette
    faces = [np.clip(f * 0.94, 0.0, 1.0) for f in faces]
    # 草唇的绿色校到我们的草色
    lip = grade_lip(lip)
    return faces, lip


def grade_lip(lip):
    g = lip[:, :, 1]
    greenish = (g > lip[:, :, 0] * 1.05) & (g > lip[:, :, 2] * 1.05)
    if greenish.sum() < 10:
        return lip
    src = lip[greenish].mean(axis=0)
    dst = np.array([0.255, 0.427, 0.235])  # 我们的草色 (65,109,60)/255
    shift = dst - src
    out = lip.copy()
    out[greenish] = np.clip(out[greenish] + shift * 0.85, 0.0, 1.0)
    return out


def stamp_band(base, region, u, v01, faces, lip, sand, gap_mask=None):
    """在 region 内画：v01<0 → 草唇（高侧），0..1 → 石面，>1 → 阴影。u 沿崖线。"""
    fh, fw = faces[0].shape[:2]
    lh, lw = lip.shape[:2]
    # 草唇（高侧 v01∈[-1,0)）
    lip_m = region & (v01 < 0.0) & (v01 >= -1.0)
    if lip_m.any():
        lu = (u[lip_m].astype(np.int64) % lw + lw) % lw
        lv = np.clip((v01[lip_m] + 1.0) * (lh - 1), 0, lh - 1).astype(np.int64)
        base[lip_m] = lip[lv, lu]
    # 石面（低侧 v01∈[0,1)）
    face_m = region & (v01 >= 0.0) & (v01 < 1.0)
    if face_m.any():
        uu = u[face_m]
        chunk = (uu / fw).astype(np.int64)
        variant = ((chunk * 2654435761) >> 16) % 3
        fu = (uu.astype(np.int64) % fw + fw) % fw
        fv = np.clip(v01[face_m] * (fh - 1), 0, fh - 1).astype(np.int64)
        out = np.empty((int(face_m.sum()), 3), dtype=np.float32)
        for v in range(3):
            sel = variant == v
            if sel.any():
                out[sel] = faces[v][fv[sel], fu[sel]]
        # 断口：石面换土坡
        if gap_mask is not None:
            gm = gap_mask[face_m]
            if gm.any():
                out[gm] = sand[face_m][gm] * np.array([0.85, 0.82, 0.75])
        base[face_m] = out
    # 崖底软阴影（v01∈[1, 1+SHADOW_W/FACE_W)）
    sh_m = region & (v01 >= 1.0) & (v01 < 1.0 + SHADOW_W / FACE_W)
    if sh_m.any():
        t = (v01[sh_m] - 1.0) / (SHADOW_W / FACE_W)
        base[sh_m] *= (1.0 - 0.35 * (1.0 - t))[:, None]
    return base


def main():
    rng = np.random.default_rng(SEED)
    yy, xx = np.meshgrid(np.arange(H, dtype=np.float64),
                         np.arange(W, dtype=np.float64), indexing="ij")
    mx = xx
    my = yy - TOP_PAD  # 地图坐标（道路定义用）

    # ---------- 道路距离场 ----------
    sd = corridor_sd(mx, my, ROADS_MAP, ROAD_HW)
    clump = block_noise((H, W), 6, rng) * 5.0
    fine = block_noise((H, W), 3, rng) * 2.5
    sd_p = sd + clump + fine
    sd_valley = corridor_sd(mx, my, VALLEY_ROADS_MAP, VALLEY_ROAD_HW)
    sd_highland = corridor_sd(mx, my, HIGHLAND_ROADS_MAP, HIGHLAND_ROAD_HW)

    A, C, B = tier_masks(yy, xx)

    # ---------- 1. 草地基底 ----------
    g_light = tile_arr(load_asset(os.path.join(ASSETS, "ground-path.png")), H, W)
    g_dark = tile_arr(load_asset(os.path.join(ASSETS, "ground-grass.png")), H, W)
    variation = upsample_tile(lowfreq_mask(512, 77), H, W)
    base = g_light * (1.0 - variation[:, :, None]) + g_dark * variation[:, :, None]
    # 路沿亮、远处暗（仅西台地有路）
    depth_m = np.clip((sd_p - 6.0) / 64.0, 0.0, 1.0)
    depth_m = depth_m * depth_m * (3.0 - 2.0 * depth_m)
    near_road = g_light * (1.0 - depth_m[:, :, None]) + g_dark * depth_m[:, :, None]
    base = np.where(A[:, :, None], near_road, base)
    far = np.clip((sd_p - 50.0) / 120.0, 0.0, 1.0)
    base = np.where(A[:, :, None], base * (1.0 - 0.18 * far)[:, :, None], base)
    # 台地色调：高地暖亮、谷地湿暗
    base = np.where(C[:, :, None], base * np.array([1.07, 1.05, 0.94]), base)
    base = np.where(B[:, :, None], base * np.array([0.90, 0.99, 1.03]), base)
    # 路沿踩踏环
    ring = np.clip(1.0 - sd_p / 16.0, 0.0, 1.0)
    ring = ring * ring * (3.0 - 2.0 * ring)
    ring3 = (ring * 0.16)[:, :, None]
    trample = base * np.array([1.06, 0.94, 0.78])
    base = base * (1.0 - ring3) + trample * ring3
    # 地图边缘压暗（森林合拢感）
    rim = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, H - 1 - yy)) / 60.0
    base *= (0.85 + 0.15 * np.clip(rim, 0.0, 1.0))[:, :, None]

    # ---------- 2. 土路 ----------
    sand_mid = tile_arr(grade_sand(load_rgb(r"Landscape\EnvLsc_Forest\Texture\EnvLndTX_Fst_Grd_HardSand_cl.png"), 0.0), H, W)
    sand_dark = tile_arr(grade_sand(load_rgb(r"Landscape\EnvLsc_Forest\Texture\EnvLndTX_Fst_Grd_HardSand_cl_Dark.png"), 0.0), H, W)
    sand_light = tile_arr(grade_sand(load_rgb(r"Landscape\EnvLsc_Forest\Texture\EnvLndTX_Fst_Grd_HardSand_Light_cl.png"), 1.0), H, W)
    mix = upsample_tile(lowfreq_mask(256, 31), H, W)[:, :, None]
    sand = sand_mid * (1.0 - mix * 0.5) + sand_dark * (mix * 0.5)
    center = np.clip((-sd_p - 6.0) / 14.0, 0.0, 1.0)[:, :, None]
    sand = sand * (1.0 - center * 0.38) + sand_light * (center * 0.38)

    alpha = np.clip(-sd_p / 3.5, 0.0, 1.0)
    finger_zone = (sd_p > -9.0) & (sd_p < 2.0)
    depth01 = np.clip((sd_p + 9.0) / 11.0, 0.0, 1.0)
    finger_thr = 1.0 - depth01 * 0.62
    fingers = finger_zone & (block_noise((H, W), 3, rng) * 0.5 + 0.5 > finger_thr)
    alpha = np.where(fingers, 0.0, alpha)
    out = base * (1.0 - alpha[:, :, None]) + sand * alpha[:, :, None]

    # 谷地装饰路：更淡，压在草上（alpha 低，带磨损感）
    va = np.clip(-sd_valley / 4.0, 0.0, 1.0) * 0.55
    worn = 0.5 + 0.5 * block_noise((H, W), 5, rng)
    va = va * np.clip(worn + 0.35, 0.0, 1.0)
    out = out * (1.0 - va[:, :, None]) + (sand * np.array([0.92, 0.95, 0.9])) * va[:, :, None]
    # 北高地装饰路，同理更淡
    ha = np.clip(-sd_highland / 4.0, 0.0, 1.0) * 0.42
    ha = ha * np.clip(worn + 0.35, 0.0, 1.0)
    out = out * (1.0 - ha[:, :, None]) + (sand * np.array([0.95, 0.97, 0.9])) * ha[:, :, None]
    # 头目老巢：地面踩秃压暗一圈
    dx_d = mx - DEN[0]
    dy_d = my - DEN[1]
    den_d = np.sqrt(dx_d * dx_d + dy_d * dy_d) / DEN[2]
    den_m = np.clip(1.0 - den_d, 0.0, 1.0) ** 1.5
    out = out * (1.0 - den_m[:, :, None] * 0.45) + (sand * np.array([0.72, 0.70, 0.62])) * (den_m[:, :, None] * 0.45)

    # ---------- 3. 石崖带 ----------
    faces, lip = make_face_sampler()

    # 3a. 西台地 | 谷地（竖崖，高侧西）：d = x - bx(y)，东低
    bx_low = cliff_x_lower(yy)
    vband = (yy >= CLIFF_JUNCTION_Y) & (xx > bx_low - LIP_W) & (xx < bx_low + FACE_W + SHADOW_W)
    d1 = xx - bx_low
    v01 = np.clip(d1, -LIP_W, FACE_W + SHADOW_W - 1) / FACE_W
    gap = (yy >= GAP_Y[0]) & (yy <= GAP_Y[1])
    out = stamp_band(out, vband, yy, v01, faces, lip, sand, gap_mask=gap)

    # 3b. 北高地 | 谷地（横崖，高侧北）：d = y - by(x)，南低
    byv = cliff_y(xx)
    hband = (xx >= CLIFF_JUNCTION_X - 40) & (yy > byv - LIP_W) & (yy < byv + FACE_W + SHADOW_W)
    d2 = yy - byv
    v02 = np.clip(d2, -LIP_W, FACE_W + SHADOW_W - 1) / FACE_W
    out = stamp_band(out, hband, xx, v02, faces, lip, sand)

    # 3c. 西台地 | 北高地（上段竖崖，高侧东）：d = x - bx2(y)，西低，方向反过来
    bx_up = cliff_x_upper(yy)
    uband = (yy < CLIFF_JUNCTION_Y) & (xx > bx_up - FACE_W - SHADOW_W) & (xx < bx_up + LIP_W)
    d3 = bx_up - xx   # 西低：向西为正
    v03 = np.clip(d3, -LIP_W, FACE_W + SHADOW_W - 1) / FACE_W
    out = stamp_band(out, uband, yy, v03, faces, lip, sand)

    # ---------- 4. 水潭 ----------
    cx, cy, rx, ry = POND
    er = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)  # 1 在岸线上
    pd = (er - 1.0) * min(rx, ry)  # 近似带符号距离，外侧为正
    in_pond = pd < POND_RING_W + POND_LIP_W + 30
    if in_pond.any():
        water_m = pd < 0
        depth = np.clip(1.0 - er, 0.0, 1.0) ** 1.5
        ripple = 1.0 + block_noise((H, W), 4, rng) * 0.06
        water = (WATER_RGB[None, None, :] * (1.0 - depth[:, :, None])
                 + WATER_DEEP[None, None, :] * depth[:, :, None]) * ripple[:, :, None]
        sparkle = block_noise((H, W), 3, rng) > 0.90
        water[sparkle] = np.array([120.0, 210.0, 190.0]) / 255.0
        out[water_m] = water[water_m]
        # 水线阴影（贴岸内侧一圈）
        wl = (pd >= -6.0) & (pd < 0)
        out[wl] *= 0.78
        # 石岸圈
        ring_m = in_pond & (pd >= 0) & (pd < POND_RING_W)
        v_r = pd / POND_RING_W
        out = stamp_band(out, ring_m, xx + yy, v_r, faces, lip, sand)
        # 草唇圈
        lip_m = in_pond & (pd >= POND_RING_W) & (pd < POND_RING_W + POND_LIP_W)
        v_l = pd / POND_RING_W
        out = stamp_band(out, lip_m, xx + yy, v_l, faces, lip, sand)

    # ---------- 5. 开局池塘：有机岸线、湿泥岸，不做石壁 ----------
    cx, cy, rx, ry = STARTER_POND
    organic = block_noise((H, W), 8, rng) * 0.065 + block_noise((H, W), 3, rng) * 0.022
    er = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2) + organic
    pd = (er - 1.0) * min(rx, ry)
    in_pond = pd < 20.0
    if in_pond.any():
        water_m = pd < 0.0
        depth = np.clip(1.0 - er, 0.0, 1.0) ** 1.3
        shallow = np.array([49.0, 91.0, 80.0]) / 255.0
        deep = np.array([24.0, 53.0, 50.0]) / 255.0
        ripple = 1.0 + block_noise((H, W), 4, rng) * 0.075
        ripple += np.sin(xx * 0.075 + yy * 0.025) * 0.018
        water = (shallow[None, None, :] * (1.0 - depth[:, :, None])
                 + deep[None, None, :] * depth[:, :, None]) * ripple[:, :, None]
        sparkle = block_noise((H, W), 3, rng) > 0.955
        water[sparkle] = np.array([93.0, 132.0, 108.0]) / 255.0
        out[water_m] = water[water_m]
        # 内侧深色水线，外侧湿泥向草地渐隐。
        waterline = (pd >= -5.0) & (pd < 0.0)
        out[waterline] *= 0.78
        bank_m = in_pond & (pd >= 0.0) & (pd < 11.0)
        bank_alpha = np.clip(1.0 - pd / 11.0, 0.0, 1.0) * 0.72
        mud = sand * np.array([0.62, 0.72, 0.64])
        out[bank_m] = (out[bank_m] * (1.0 - bank_alpha[bank_m, None])
                       + mud[bank_m] * bank_alpha[bank_m, None])
        grass_fade = in_pond & (pd >= 11.0)
        shade = (1.0 - np.clip((pd - 11.0) / 9.0, 0.0, 1.0)) * 0.12
        out[grass_fade] *= (1.0 - shade[grass_fade, None])

    img = Image.fromarray(np.clip(out * 255.0, 0, 255).astype(np.uint8), "RGB")
    img.save(OUT, optimize=True)
    img.resize((W // 2, H // 2), Image.LANCZOS).save(PREVIEW)

    debug = np.zeros((H, W, 3), dtype=np.uint8)
    debug[A] = (80, 120, 60)
    debug[C] = (120, 130, 50)
    debug[B] = (50, 90, 90)
    debug[sd_p < 0] = (190, 150, 90)
    Image.fromarray(debug).resize((W // 2, H // 2), Image.NEAREST).save(DEBUG_MASK)
    print(f"ground-terrain: {OUT} ({W}x{H})")
    print(f"preview: {PREVIEW}")


if __name__ == "__main__":
    main()
