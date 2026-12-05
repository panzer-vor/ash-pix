import os
from collections import deque
import numpy as np
from PIL import Image, ImageFilter

OCTO = r"D:\BaiduNetdiskDownload\图片\Environment"
OUT = r"d:\workspace\wuqi-pixel\godot\assets\forest"
os.makedirs(OUT, exist_ok=True)


def load_rgb(rel: str) -> np.ndarray:
    return np.array(Image.open(os.path.join(OCTO, rel)).convert("RGB"), dtype=np.float32) / 255.0


def load_rgba(rel: str) -> np.ndarray:
    return np.array(Image.open(os.path.join(OCTO, rel)).convert("RGBA"), dtype=np.float32) / 255.0


def make_seamless(arr: np.ndarray) -> np.ndarray:
    # 四象限余弦交叠，彻底消除原贴图边缘跳变造成的网格纹
    h, w = arr.shape[:2]
    wy = (0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(h, dtype=np.float32) / float(h)))[:, None]
    wx = (0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(w, dtype=np.float32) / float(w)))[None, :]
    a00 = arr
    a10 = np.roll(arr, h // 2, axis=0)
    a01 = np.roll(arr, w // 2, axis=1)
    a11 = np.roll(a10, w // 2, axis=1)
    if arr.ndim == 3:
        wy = wy[:, :, None]
        wx = wx[:, :, None]
    top = a00 * wx + a01 * (1.0 - wx)
    bot = a10 * wx + a11 * (1.0 - wx)
    return top * wy + bot * (1.0 - wy)


def tile_2x2(arr: np.ndarray) -> np.ndarray:
    clean = make_seamless(arr)
    ry = max(1, 256 // clean.shape[0])
    rx = max(1, 256 // clean.shape[1])
    return np.tile(clean, (ry, rx, 1)) if clean.ndim == 3 else np.tile(clean, (ry, rx))


def lowfreq_mask(size: int = 256, seed: int = 7) -> np.ndarray:
    rng = np.random.default_rng(seed)
    # 周期性余弦波叠加，保证 256x256 四边严格无缝
    yy, xx = np.meshgrid(np.arange(size), np.arange(size), indexing="ij")
    u = xx / float(size) * 2.0 * np.pi
    v = yy / float(size) * 2.0 * np.pi
    field = np.zeros((size, size), dtype=np.float32)
    for fx in (1, 2, 3):
        for fy in (1, 2, 3):
            ph = rng.uniform(0, 2.0 * np.pi)
            amp = 1.0 / (fx + fy)
            field += amp * np.cos(fx * u + fy * v * rng.choice([-1, 1]) + ph)
    field = (field - field.min()) / (field.max() - field.min() + 1e-6)
    return field


def build_ground_tiles() -> None:
    sea = tile_2x2(load_rgb(r"Landscape\EnvLsc_Sea\Texture\EnvLndTX_Sea_Grd_Grass_cl.png"))
    cty = tile_2x2(load_rgb(r"Landscape\EnvLsc_City\Texture\EnvLndTX_Cty_Grd_Grass_cl.png"))
    cty_dark = tile_2x2(load_rgb(r"Landscape\EnvLsc_City\Texture\EnvLndTX_Cty_Grd_Grass_cl_Dark.png"))
    fst = tile_2x2(load_rgb(r"Landscape\EnvLsc_Forest\Texture\EnvLndTX_Fst_Grd_Grass_cl.png"))
    nrm_raw = tile_2x2(load_rgb(r"Landscape\EnvLsc_City\Texture\EnvLndTX_Cty_Grd_Grass_no.png"))
    ht = tile_2x2(np.array(Image.open(os.path.join(OCTO, r"Landscape\EnvLsc_City\Texture\EnvLndTX_Cty_Grd_Grass_ht.png")).convert("L"), dtype=np.float32) / 255.0)

    # 法线打光（左上偏暖天光），温和提体积感，避免高频噪点刺眼
    nx = nrm_raw[:, :, 0] * 2.0 - 1.0
    ny = nrm_raw[:, :, 1] * 2.0 - 1.0
    nz = np.sqrt(np.clip(1.0 - nx * nx - ny * ny, 0.05, 1.0))
    lx, ly, lz = -0.45, -0.55, 0.70
    ndotl = np.clip(nx * lx + ny * ly + nz * lz, 0.0, 1.0)
    shade = 0.86 + 0.28 * ndotl

    # 林外深草地：Sea 草地与暗草高度混合，sRGB 还原并校准到森林青苔绿
    m_woods = np.clip(lowfreq_mask(256, 11) * 0.75 + ht * 0.25, 0.0, 1.0)[:, :, None]
    lin_woods = sea * (1.0 - m_woods * 0.45) + cty_dark * (m_woods * 0.45)
    srgb_woods = (np.clip(lin_woods, 0.0, 1.0) ** (1.0 / 2.2)) * shade[:, :, None]
    # 校准色相：森林阴翳下的浓郁草绿，压住偏黄红通道
    woods_rgb = np.zeros_like(srgb_woods)
    woods_rgb[:, :, 0] = srgb_woods[:, :, 0] * 0.62 + 0.04
    woods_rgb[:, :, 1] = srgb_woods[:, :, 1] * 0.98 + 0.08
    woods_rgb[:, :, 2] = srgb_woods[:, :, 2] * 0.72 + 0.05
    woods_img = Image.fromarray(np.clip(woods_rgb * 255.0, 0, 255).astype(np.uint8), "RGB")
    woods_img.save(os.path.join(OUT, "ground-grass.png"))

    # 路内草地与林外同源同调，仅略微透光提亮一点点，避免切出硬边方块感
    m_path = np.clip(lowfreq_mask(256, 23) * 0.72 + ht * 0.28, 0.0, 1.0)[:, :, None]
    lin_path = sea * (1.0 - m_path * 0.42) + cty * (m_path * 0.42)
    srgb_path = (np.clip(lin_path, 0.0, 1.0) ** (1.0 / 2.2)) * (0.88 + 0.26 * ndotl)[:, :, None]
    path_rgb = np.zeros_like(srgb_path)
    path_rgb[:, :, 0] = srgb_path[:, :, 0] * 0.64 + 0.05
    path_rgb[:, :, 1] = srgb_path[:, :, 1] * 0.99 + 0.095
    path_rgb[:, :, 2] = srgb_path[:, :, 2] * 0.71 + 0.05
    path_img = Image.fromarray(np.clip(path_rgb * 255.0, 0, 255).astype(np.uint8), "RGB")
    path_img.save(os.path.join(OUT, "ground-path.png"))


def srgb_foliage(rgba: np.ndarray, r_mul: float = 0.82, g_mul: float = 1.08, b_mul: float = 0.82, lift: float = 0.04) -> np.ndarray:
    rgb = np.clip(rgba[:, :, :3], 0.0, 1.0) ** (1.0 / 2.2)
    out = np.zeros_like(rgba)
    out[:, :, 0] = np.clip(rgb[:, :, 0] * r_mul + lift * 0.6, 0.0, 1.0)
    out[:, :, 1] = np.clip(rgb[:, :, 1] * g_mul + lift, 0.0, 1.0)
    out[:, :, 2] = np.clip(rgb[:, :, 2] * b_mul + lift * 0.5, 0.0, 1.0)
    out[:, :, 3] = rgba[:, :, 3]
    return (out * 255.0).astype(np.uint8)


def extract_islands(rgba_u8: np.ndarray, min_px: int = 24, a_thr: int = 32):
    h, w = rgba_u8.shape[:2]
    vis = np.zeros((h, w), dtype=bool)
    islands = []
    for y in range(h):
        for x in range(w):
            if not vis[y, x] and rgba_u8[y, x, 3] >= a_thr:
                q = deque([(x, y)])
                vis[y, x] = True
                pts = []
                while q:
                    cx, cy = q.popleft()
                    pts.append((cx, cy))
                    for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                        if 0 <= nx < w and 0 <= ny < h and not vis[ny, nx] and rgba_u8[ny, nx, 3] >= a_thr:
                            vis[ny, nx] = True
                            q.append((nx, ny))
                if len(pts) >= min_px:
                    xs = [p[0] for p in pts]
                    ys = [p[1] for p in pts]
                    x0, y0, x1, y1 = min(xs), min(ys), max(xs) + 1, max(ys) + 1
                    crop = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
                    for px, py in pts:
                        crop[py - y0, px - x0] = rgba_u8[py, px]
                    islands.append((len(pts), crop))
    islands.sort(key=lambda t: -t[0])
    return [c for _, c in islands]


def build_props() -> None:
    # 1. 草丛与绿叶簇
    tufts = []
    b_green = srgb_foliage(load_rgba(r"Field\EnvFld_FoliageGrass\Texture\EnvFldTX_FoliageGrass_B_Green_cl.png"), 0.80, 1.12, 0.80, 0.05)
    for c in extract_islands(b_green, min_px=24):
        im = Image.fromarray(c, "RGBA")
        if im.height > 24:
            sc = 22.0 / im.height
            im = im.resize((max(4, int(round(im.width * sc))), 22), Image.NEAREST)
        tufts.append(im)

    c_green = srgb_foliage(load_rgba(r"Field\EnvFld_FoliageGrass\Texture\EnvFldTX_FoliageGrass_C_Green_cl.png"), 0.76, 1.15, 0.78, 0.05)
    for c in extract_islands(c_green, min_px=24):
        im = Image.fromarray(c, "RGBA")
        if im.width > 24:
            sc = 22.0 / im.width
            im = im.resize((22, max(4, int(round(im.height * sc)))), Image.NEAREST)
        tufts.append(im)

    # 短草叶整簇切片（合为几小丛，避免单根细丝）
    short_moss = srgb_foliage(load_rgba(r"Field\EnvFld_FoliageGrass\Texture\EnvFldTX_FoliageGrass_A_MA_Short_LOD_Moss_cl.png"), 0.74, 1.14, 0.75, 0.04)
    for x0, x1 in ((14, 46), (46, 82), (82, 118)):
        sub = short_moss[26:62, x0:x1]
        im = Image.fromarray(sub, "RGBA")
        bb = im.getbbox()
        if bb:
            im = im.crop(bb)
            sc = 0.65
            im = im.resize((max(6, int(round(im.width * sc))), max(6, int(round(im.height * sc)))), Image.NEAREST)
            tufts.append(im)

    for idx, im in enumerate(tufts[:10]):
        im.save(os.path.join(OUT, f"octo-tuft-{idx}.png"))

    # 2. 灌木、蕨叶与浆果丛
    bushes = []
    berry = srgb_foliage(load_rgba(r"Field\EnvFld_Grass_M\Textute\EnvFldTX_Grass_M_Berry_Leaf_cl.png"), 0.88, 1.08, 0.82, 0.04)
    for c in extract_islands(berry, min_px=120)[:2]:
        im = Image.fromarray(c, "RGBA")
        sc = 26.0 / max(im.width, im.height)
        im = im.resize((max(8, int(round(im.width * sc))), max(8, int(round(im.height * sc)))), Image.NEAREST)
        bushes.append(im)

    fern = srgb_foliage(load_rgba(r"Field\EnvFld_Grass_G\Texture\EnvFldTX_Grass_G_Leaf_cl.png"), 0.78, 1.18, 0.80, 0.06)
    for c in extract_islands(fern, min_px=120)[:2]:
        im = Image.fromarray(c, "RGBA")
        sc = 24.0 / max(im.width, im.height)
        im = im.resize((max(8, int(round(im.width * sc))), max(8, int(round(im.height * sc)))), Image.NEAREST)
        bushes.append(im)

    for idx, im in enumerate(bushes):
        im.save(os.path.join(OUT, f"octo-bush-{idx}.png"))

    # 3. 地面青苔贴花
    moss_raw = load_rgba(r"Modular\EnvMdr_Ruins_A\Texture\DecTX_RuinsWallMoss_A_Green_cl.png")
    moss_u8 = np.zeros((128, 128, 4), dtype=np.uint8)
    moss_u8[:, :, 0] = np.clip(moss_raw[:, :, 0] * 0.48 * 255.0, 0, 255).astype(np.uint8)
    moss_u8[:, :, 1] = np.clip(moss_raw[:, :, 1] * 0.74 * 255.0, 0, 255).astype(np.uint8)
    moss_u8[:, :, 2] = np.clip(moss_raw[:, :, 2] * 0.56 * 255.0, 0, 255).astype(np.uint8)
    moss_u8[:, :, 3] = np.clip(moss_raw[:, :, 3] * 175.0, 0, 255).astype(np.uint8)
    for idx, c in enumerate(extract_islands(moss_u8, min_px=80, a_thr=24)[:3]):
        im = Image.fromarray(c, "RGBA")
        sc = 28.0 / max(im.width, im.height)
        im = im.resize((max(8, int(round(im.width * sc))), max(8, int(round(im.height * sc)))), Image.NEAREST)
        im.save(os.path.join(OUT, f"octo-moss-{idx}.png"))

    # 4. 八方石头（带原版透明通道与光影）
    stone_files = [
        r"Field\EnvFld_FoliageStone\Texture\EnvFldTX_FoliageStone_A_LOD_cl.png",
        r"Field\EnvFld_FoliageStone\Texture\EnvFldTX_FoliageStone_B_LOD_cl.png",
        r"Field\EnvFld_FoliageStone\Texture\EnvFldTX_FoliageStone_E_LOD_cl.png",
        r"Field\EnvFld_FoliageStone\Texture\EnvFldTX_FoliageStone_F_LOD_cl.png",
    ]
    for idx, rel in enumerate(stone_files):
        st = load_rgba(rel)
        rgb = np.clip(st[:, :, :3], 0.0, 1.0) ** (1.0 / 2.2)
        out = np.zeros_like(st)
        out[:, :, 0] = np.clip(rgb[:, :, 0] * 0.92 + 0.03, 0.0, 1.0)
        out[:, :, 1] = np.clip(rgb[:, :, 1] * 0.96 + 0.04, 0.0, 1.0)
        out[:, :, 2] = np.clip(rgb[:, :, 2] * 0.92 + 0.03, 0.0, 1.0)
        out[:, :, 3] = st[:, :, 3]
        im = Image.fromarray((out * 255.0).astype(np.uint8), "RGBA")
        bb = im.getbbox()
        if bb:
            im = im.crop(bb)
        # 放大一档方便路面辨识，保持像素锐利
        im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
        im.save(os.path.join(OUT, f"rock-{idx}.png"))

    # 5. 八方斜向树影贴花（白色为透光，深色转为半透明森林树影，边缘渐隐防方框）
    sh_raw = load_rgb(r"Field\EnvFld_Tree_C\Texture\EnvTX_LightDecal_Tree_C_LA_cl.png")
    darkness = np.clip((0.96 - sh_raw.mean(axis=2)) / 0.96, 0.0, 1.0)
    sh_h, sh_w = darkness.shape
    ey = np.minimum(np.arange(sh_h), np.arange(sh_h)[::-1]) / 8.0
    ex = np.minimum(np.arange(sh_w), np.arange(sh_w)[::-1]) / 8.0
    fade = np.clip(ey[:, None], 0.0, 1.0) * np.clip(ex[None, :], 0.0, 1.0)
    darkness = darkness * fade
    sh_u8 = np.zeros((sh_h, sh_w, 4), dtype=np.uint8)
    sh_u8[:, :, 0] = 10
    sh_u8[:, :, 1] = 22
    sh_u8[:, :, 2] = 12
    sh_u8[:, :, 3] = np.clip((darkness ** 1.2) * 120.0, 0, 120).astype(np.uint8)
    sh_im = Image.fromarray(sh_u8, "RGBA")
    bb = sh_im.getbbox()
    if bb:
        sh_im = sh_im.crop(bb)
    sh_im.save(os.path.join(OUT, "octo-tree-shadow.png"))


if __name__ == "__main__":
    build_ground_tiles()
    build_props()
    print("built octo forest 2d assets")
