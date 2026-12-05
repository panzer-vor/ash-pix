# 洛城地面离线烘焙：Winlu 48px 地形素材 + 连续路缘 + 砖墙小巷。
# 道路边界与 city.gd 的 WALKABLE 保持一致，路口先合并再生成边缘。
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
CITY = ROOT / 'godot' / 'assets' / 'city'
SRC = ROOT / 'sources' / 'Winlu exterior remaster' / 'Winlu Fantasy Exterior' / 'tilesets'
W, H = 1400, 1920
TILE = 48

# 与 city.gd 保持一致。小巷在下水道正南整块，东口通主路；北横街不再穿巷。
MAIN_ST = (560, 0, 200, 1510)
NORTH_ST = (560, 400, 800, 140)
CROSS = (180, 1240, 1060, 120)
PLAZA = (360, 720, 540, 420)
WEAPON_FRONT = (800, 710, 380, 90)
BASE_FRONT = (80, 1180, 280, 180)
ALLEY = (40, 380, 520, 150)
ROAD = [MAIN_ST, NORTH_ST, CROSS, PLAZA, WEAPON_FRONT, BASE_FRONT, ALLEY]

a2 = Image.open(SRC / 'Fantasy_Outside_A2.png').convert('RGB')
a4 = Image.open(SRC / 'Fantasy_Outside_A4.png').convert('RGB')


def adjusted(im, gain=1.0, tint=(1.0, 1.0, 1.0)):
    a = np.asarray(im).astype(np.float32)
    a *= np.array(tint, dtype=np.float32) * gain
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def texture(tile):
    return np.tile(np.asarray(tile), (H // TILE + 1, W // TILE + 1, 1))[:H, :W]


def mask(rects):
    im = Image.new('L', (W, H), 0)
    draw = ImageDraw.Draw(im)
    for x, y, w, h in rects:
        draw.rectangle((x, y, x + w - 1, y + h - 1), fill=255)
    return im


def shifted(a, dx, dy):
    out = np.zeros_like(a)
    ys = slice(max(0, dy), min(H, H + dy))
    xs = slice(max(0, dx), min(W, W + dx))
    src_y = slice(max(0, -dy), min(H, H - dy))
    src_x = slice(max(0, -dx), min(W, W - dx))
    out[ys, xs] = a[src_y, src_x]
    return out


# 全部取自动地块中央的内部切片，避免把外轮廓重复成方格。
dirt_tile = adjusted(a2.crop((0, 192, 48, 240)), 0.80, (1.02, 0.98, 0.91))
street_tile = adjusted(a2.crop((240, 336, 288, 384)), 0.91, (1.02, 1.00, 0.94))
plaza_tile = adjusted(a2.crop((240, 480, 288, 528)), 0.96, (1.01, 1.00, 0.95))
# 小巷地面更暗、偏潮，和大街石砖区分开。
alley_tile = adjusted(a2.crop((48, 480, 96, 528)), 0.62, (0.90, 0.94, 0.98))
curb_tile = adjusted(a2.crop((48, 336, 96, 384)), 0.83, (1.00, 0.98, 0.93))

dirt = texture(dirt_tile)
street = texture(street_tile)
plaza = texture(plaza_tile)
alley = texture(alley_tile)
curb = texture(curb_tile)

road_im = mask(ROAD)
alley_im = mask([ALLEY])
plaza_im = mask([PLAZA, WEAPON_FRONT])
road_m = np.asarray(road_im) > 0
alley_m = np.asarray(alley_im) > 0
plaza_m = np.asarray(plaza_im) > 0

ground = dirt.copy()
ground[road_m] = street[road_m]
ground[plaza_m] = plaza[plaza_m]
ground[alley_m] = alley[alley_m]

# 路外是压实泥土，路内是石路。6px 路缘和 2px 方向性明暗明确可行走区域。
eroded = np.asarray(road_im.filter(ImageFilter.MinFilter(13))) > 0
inner_lip = road_m & ~eroded
ground[inner_lip] = (curb[inner_lip].astype(np.float32) * 0.83).astype(np.uint8)

top_left = road_m & (~shifted(road_m, 0, -2) | ~shifted(road_m, -2, 0))
bottom_right = road_m & (~shifted(road_m, 0, 2) | ~shifted(road_m, 2, 0))
ground[top_left] = np.clip(curb[top_left].astype(np.float32) * 1.10, 0, 255).astype(np.uint8)
ground[bottom_right] = np.clip(curb[bottom_right].astype(np.float32) * 0.62, 0, 255).astype(np.uint8)

outside = np.asarray(road_im.filter(ImageFilter.MaxFilter(9))) > 0
outer_gutter = outside & ~road_m
ground[outer_gutter] = np.clip(dirt[outer_gutter].astype(np.float32) * 0.64, 0, 255).astype(np.uint8)

# 小巷两侧排水边沟 + 中央更湿的脚印带，看起来像窄巷而不是广场石路。
gutter = np.zeros((H, W), dtype=bool)
gutter[386:398, 40:560] = True
gutter[518:530, 40:560] = True
gutter &= alley_m
ground[gutter] = np.clip(alley[gutter].astype(np.float32) * 0.48, 0, 255).astype(np.uint8)

center = np.zeros((H, W), dtype=bool)
center[440:470, 80:520] = True
center &= alley_m & ~gutter
ground[center] = np.clip(alley[center].astype(np.float32) * 0.70, 0, 255).astype(np.uint8)

rng = np.random.default_rng(19)
damp = Image.fromarray((rng.random((H // 48 + 1, W // 48 + 1)) * 255).astype(np.uint8)).resize((W, H), Image.Resampling.NEAREST)
damp_m = (np.asarray(damp) > 188) & alley_m & ~gutter
ground[damp_m] = np.clip(alley[damp_m].astype(np.float32) * 0.68, 0, 255).astype(np.uint8)

Image.fromarray(ground).save(CITY / 'ground.png')

# 48x28 可循环砖墙：Winlu 砖墙 + 石质墙帽 + 底部阴影，替代原纯色压边。
brick = a4.crop((432, 240, 480, 288)).crop((0, 8, 48, 36))
cap = adjusted(a2.crop((240, 336, 288, 384)), 0.78).crop((0, 0, 48, 6))
wall = brick.copy()
wall.paste(cap, (0, 0))
wa = np.asarray(wall).astype(np.float32)
wa[24:28] *= 0.58
wa[5:6] *= 0.70
Image.fromarray(np.clip(wa, 0, 255).astype(np.uint8)).save(CITY / 'alley-wall.png')
print('saved', CITY / 'ground.png')
print('saved', CITY / 'alley-wall.png')
