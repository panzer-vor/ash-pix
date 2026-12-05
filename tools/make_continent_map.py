# 大陆形势图。羊皮纸绘本风格：绶带标国名，山、林、城画出来。
# 位置仍是北宽南放的漏斗：大裂谷、诺瓦在北，瓦伦左、斯卡德右，
# 腰上是明镜湖和弥朗，银辉在左下，和之国在右下，圣洛兰在最南。
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FW, FH = 1400, 1960
SS = 2
W, H = FW * SS, FH * SS
OX, OY = 120, 210
MAP_S = 2.45
RNG = np.random.default_rng(11)

PAPER = np.array([214, 186, 142])
SEA = np.array([118, 140, 142])
SHALLOW = np.array([168, 184, 170])
LAND = np.array([132, 138, 86])
LAND_N = np.array([156, 150, 124])
SNOW = np.array([226, 228, 220])
INK = (48, 34, 24)
GOLD = (236, 220, 176)
BANNER = (58, 40, 28)
BANNER_EDGE = (186, 150, 86)

NOVA_Y = 190
LAKE = (216, 328)

KAI = r"C:\Windows\Fonts\simkai.ttf"
HEI = r"C:\Windows\Fonts\simhei.ttf"
SUN = r"C:\Windows\Fonts\simsun.ttc"

POLY = [
    (225, 15), (285, 9), (345, 24), (399, 54), (438, 93), (459, 138), (462, 177),
    (435, 213), (387, 249), (348, 285), (330, 315), (342, 348),
    (384, 390), (411, 444), (390, 498), (348, 546), (312, 588), (279, 630),
    (249, 591), (222, 633), (195, 594), (165, 618), (132, 564),
    (96, 519), (63, 465), (54, 411), (75, 369), (102, 339),
    (81, 306), (63, 270), (48, 228), (45, 183), (54, 138),
    (78, 93), (120, 57), (171, 30),
]

# 旧坐标上的地貌，画的时候再映射到纸上。
RANGES = [
    (334, 168, 8, 18, True),   # 霜脊
    (188, 214, 6, 15, False),  # 鸦栖岭
    (330, 210, 6, 15, False),  # 铁脊
    (148, 458, 5, 13, False),  # 西丘
    (368, 448, 5, 13, False),  # 东丘
    (150, 552, 5, 13, False),  # 圣丘
]
# 不标名字，只用来把空平原垫出起伏。
EXTRA_RANGES = [
    (250, 230, 4, 14, False),
    (200, 400, 3, 12, False),
    (250, 500, 3, 12, False),
]
GROVES = [
    (118, 168, 46, 22),
    (92, 256, 40, 22),
    (362, 260, 32, 18),
    (128, 352, 44, 24),
    (158, 364, 28, 16),
    (304, 362, 42, 22),
    (208, 540, 70, 26),
]
RIVERS = [
    [(360, 148), (300, 150), (230, 152), (160, 160), (110, 170)],
    [(186, 200), (155, 214), (120, 246), (90, 270)],
    [(360, 198), (300, 228), (270, 256), (250, 274)],
    [(168, 436), (130, 418), (110, 404), (68, 394)],
    [(300, 392), (340, 418), (392, 444)],
    [(216, 344), (206, 430), (198, 520), (225, 572), (232, 624)],
]
ROADS = [
    [(230, 126), (230, 152), (200, 174), (155, 214), (164, 246)],
    [(200, 174), (260, 200), (300, 228), (274, 256), (300, 340), (340, 418), (286, 458)],
    [(164, 246), (120, 320), (110, 404), (84, 408)],
    [(84, 408), (140, 372), (196, 328), (236, 328), (300, 372), (286, 458)],
    [(216, 344), (208, 450), (200, 530), (225, 572), (232, 592)],
    [(120, 500), (170, 548), (225, 572), (290, 548), (300, 480)],
]
CAPS = [
    (200, 174, "霜冕城", 1.15),
    (164, 246, "低堡城", 1.0),
    (274, 256, "炉心城", 1.0),
    (84, 408, "白港", 1.0),
    (216, 328, "弥朗", 1.2),
    (286, 458, "穗城", 1.0),
    (232, 592, "洛城", 1.2),
]
BANNERS = [
    ("诺瓦帝国", 400, 142),
    ("瓦伦公国", 108, 214),
    ("斯卡德公国", 400, 188),
    ("银辉联邦", 150, 478),
    ("和之国", 300, 470),
    ("圣洛兰", 300, 572),
]
PLACES = [
    ("大裂谷", 210, 48, 34),
    ("霜脊山脉", 300, 158, 22),
    ("寒鸦林", 78, 160, 22),
    ("霜川", 145, 138, 18),
    ("霜川桥", 242, 164, 16),
    ("鸦栖岭", 168, 198, 18),
    ("枯松林", 58, 250, 20),
    ("瓦伦河", 100, 228, 18),
    ("低堡桥", 124, 204, 16),
    ("铁脊山", 300, 196, 18),
    ("黑烟林", 360, 272, 18),
    ("炉川", 248, 242, 18),
    ("铁桥", 268, 216, 16),
    ("银叶林", 86, 330, 20),
    ("西丘", 118, 448, 18),
    ("银川", 136, 424, 18),
    ("白港桥", 72, 386, 16),
    ("明镜湖", 168, 300, 20),
    ("湖岸林", 140, 378, 18),
    ("西桥", 150, 314, 16),
    ("东桥", 256, 314, 16),
    ("青穗林", 268, 340, 20),
    ("东丘", 368, 432, 18),
    ("穗川", 304, 380, 18),
    ("穗桥", 352, 406, 16),
    ("灰松林", 150, 518, 22),
    ("圣丘", 112, 546, 18),
    ("松潭", 228, 522, 16),
    ("洛河", 158, 568, 18),
    ("洛桥", 236, 556, 16),
]


def font_at(size, kai=False):
    path = KAI if kai and Path(KAI).exists() else HEI
    if not Path(path).exists():
        path = SUN
    return ImageFont.truetype(path, size)


def fin(x, y):
    return (int(OX + x * MAP_S), int(OY + y * MAP_S))


def wk(x, y):
    fx, fy = fin(x, y)
    return (int(fx * SS), int(fy * SS))


def dilate(m):
    out = m.copy()
    out[1:] |= m[:-1]
    out[:-1] |= m[1:]
    out[:, 1:] |= m[:, :-1]
    out[:, :-1] |= m[:, 1:]
    return out


def land_mask():
    im = Image.new("L", (W, H), 0)
    ImageDraw.Draw(im).polygon([wk(x, y) for x, y in POLY], fill=255)
    return np.array(im) > 128


def paint_ground():
    ys, xs = np.mgrid[0:H, 0:W]
    paper = np.empty((H, W, 3), np.float32)
    paper[:] = PAPER
    n = (
        18 * np.sin(xs * 0.004 + 0.4) * np.sin(ys * 0.0035)
        + 10 * np.sin(xs * 0.011 + ys * 0.008)
    )
    paper += n[..., None]
    # 纸边熏暗，中间亮。
    cx, cy = W / 2, H / 2
    vig = np.sqrt(((xs - cx) / W) ** 2 + ((ys - cy) / H) ** 2)
    paper *= (1.05 - 0.38 * np.clip(vig, 0, 1))[..., None]
    paper += RNG.normal(0, 4, paper.shape)

    land = land_mask()
    sea = ~land
    # 图框里才铺海，外圈留给羊皮纸。
    frame = np.zeros((H, W), bool)
    m = 46 * SS
    frame[m:H - m, m:W - m] = True
    sea &= frame

    shallow = sea & dilate(dilate(dilate(land)))
    img = paper
    img[sea] = SEA + (n[sea, None] * 0.25)
    img[shallow] = SHALLOW

    img[land] = LAND
    north = land & (ys < wk(0, NOVA_Y)[1])
    img[north] = LAND_N
    snow = land & (ys < wk(0, 100)[1])
    img[snow] = SNOW
    spec = 12 * np.sin(xs * 0.02) * np.sin(ys * 0.017)
    img[land] = np.clip(img[land] + spec[land, None], 0, 255)
    return np.clip(img, 0, 255).astype(np.uint8), land


def peaks(draw, cx, cy, count, gap, snow):
    for i in range(count):
        ox = cx + int((i - (count - 1) / 2) * gap * SS + RNG.integers(-8, 9) * SS)
        oy = cy + int(RNG.integers(-6, 7) * SS)
        h = int(RNG.integers(56, 96) * SS)
        w = int(h * 0.78)
        rock_l = (96, 90, 78) if not snow else (150, 154, 150)
        rock_r = (132, 124, 108) if not snow else (186, 188, 182)
        draw.polygon([(ox - w, oy), (ox, oy - h), (ox + w // 4, oy)], fill=rock_l)
        draw.polygon([(ox - w // 8, oy - h), (ox + w, oy), (ox + w // 4, oy)], fill=rock_r)
        if snow or RNG.random() < 0.35:
            draw.polygon(
                [(ox, oy - h), (ox - w // 3, oy - int(h * 0.62)), (ox + w // 3, oy - int(h * 0.58))],
                fill=(240, 242, 236),
            )


def grove(draw, cx, cy, rx, ry):
    n = 28
    for _ in range(n):
        x = int(cx + RNG.normal(0, rx * 0.45))
        y = int(cy + RNG.normal(0, ry * 0.45))
        r = int(RNG.integers(16, 28) * SS)
        draw.ellipse((x - r, y - r // 2, x + r, y + int(r * 0.85)), fill=(42, 68, 38))
        draw.ellipse((x - r + 3, y - r // 2, x + r - 4, y + 2), fill=(58, 92, 50))
        draw.ellipse((x - r // 3, y - r // 3, x + r // 5, y), fill=(86, 114, 64))


def castle(draw, x, y, scale):
    s = scale
    w, h = int(16 * s), int(12 * s)
    draw.rounded_rectangle((x - w, y - h, x + w, y + h), radius=2, fill=(70, 62, 52), outline=(36, 28, 22))
    draw.polygon([(x - w - 2, y - h), (x, y - h - int(20 * s)), (x + w + 2, y - h)], fill=(54, 46, 38))
    tw = int(5 * s)
    draw.rectangle((x - tw, y - h - int(30 * s), x + tw, y - h - int(16 * s)), fill=(62, 54, 46), outline=(36, 28, 22))
    draw.line((x, y - h - int(30 * s), x, y - h - int(40 * s)), fill=(36, 28, 22), width=max(2, int(2 * s)))
    fy = y - h - int(40 * s)
    draw.polygon([(x, fy), (x + int(12 * s), fy + int(4 * s)), (x, fy + int(8 * s))], fill=(158, 52, 44))
    # 城门
    draw.rectangle((x - int(3 * s), y + int(2 * s), x + int(3 * s), y + h), fill=(36, 28, 22))


def banner(img, text, cx, cy):
    font = font_at(28, kai=False)
    d = ImageDraw.Draw(img)
    box = d.textbbox((0, 0), text, font=font)
    tw, th = box[2] - box[0], box[3] - box[1]
    w, h = tw + 44, th + 18
    x0, y0 = int(cx - w / 2), int(cy - h / 2)
    d.polygon([(x0 + 3, y0 + 5), (x0 + w + 3, y0 + 5), (x0 + w + 3, y0 + h + 5), (x0 + 3, y0 + h + 5)], fill=(40, 28, 18))
    d.rounded_rectangle((x0, y0, x0 + w, y0 + h), radius=3, fill=BANNER, outline=BANNER_EDGE, width=2)
    d.polygon([(x0 + 2, y0 + 5), (x0 - 16, y0 + h // 2), (x0 + 2, y0 + h - 5)], fill=BANNER)
    d.polygon([(x0 + w - 2, y0 + 5), (x0 + w + 16, y0 + h // 2), (x0 + w - 2, y0 + h - 5)], fill=(42, 30, 22))
    d.text((x0 + 22, y0 + 6), text, font=font, fill=GOLD)


def caption(img, text, x, y, size):
    font = font_at(size, kai=True)
    d = ImageDraw.Draw(img)
    # 浅色描边，压在林地和雪地上都认得出来。
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1)):
        d.text((x + dx, y + dy), text, font=font, fill=(236, 226, 204))
    d.text((x, y), text, font=font, fill=INK)


def compass(draw, cx, cy):
    r = 46
    draw.ellipse((cx - r - 4, cy - r - 4, cx + r + 4, cy + r + 4), fill=(92, 70, 46))
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(232, 214, 176), outline=(48, 34, 24), width=3)
    draw.polygon([(cx, cy - r + 6), (cx - 10, cy), (cx + 10, cy)], fill=(150, 48, 40))
    draw.polygon([(cx, cy + r - 6), (cx - 10, cy), (cx + 10, cy)], fill=(48, 34, 24))
    draw.line((cx - r + 8, cy, cx + r - 8, cy), fill=(48, 34, 24), width=2)
    font = font_at(16, kai=False)
    draw.text((cx - 6, cy - r - 22), "北", font=font, fill=INK)


def frame(draw):
    m = 28
    draw.rectangle((m, m, FW - m, FH - m), outline=(92, 64, 40), width=4)
    draw.rectangle((m + 10, m + 10, FW - m - 10, FH - m - 10), outline=(62, 44, 30), width=2)
    for x, y in ((m, m), (FW - m, m), (m, FH - m), (FW - m, FH - m)):
        draw.ellipse((x - 7, y - 7, x + 7, y + 7), fill=(150, 116, 64), outline=(48, 34, 24))


def title(draw):
    font = font_at(64, kai=True)
    text = "诸国形势"
    box = draw.textbbox((0, 0), text, font=font)
    tw = box[2] - box[0]
    x = (FW - tw) // 2
    y = 58
    draw.text((x + 2, y + 3), text, font=font, fill=(120, 86, 52))
    draw.text((x, y), text, font=font, fill=(48, 32, 22))
    sub = font_at(22, kai=True)
    s = "北为大裂谷，南至圣洛兰"
    sb = draw.textbbox((0, 0), s, font=sub)
    sw = sb[2] - sb[0]
    sx = (FW - sw) // 2
    draw.text((sx, y + 78), s, font=sub, fill=(72, 52, 36))
    draw.line((sx - 36, y + 92, sx - 10, y + 92), fill=(120, 86, 52), width=2)
    draw.line((sx + sw + 10, y + 92, sx + sw + 36, y + 92), fill=(120, 86, 52), width=2)


def main():
    arr, land = paint_ground()
    base = Image.fromarray(arr, "RGB")
    draw = ImageDraw.Draw(base)

    for x, y, count, gap, snow in RANGES + EXTRA_RANGES:
        peaks(draw, *wk(x, y), count, gap, snow)
    # 北境雪线上再铺一排雪峰，大裂谷才有山壁。
    for x in range(70, 440, 28):
        peaks(draw, *wk(x, 72), 3, 12, True)

    for x, y, rx, ry in GROVES:
        cx, cy = wk(x, y)
        grove(draw, cx, cy, rx * SS * MAP_S * 0.55, ry * SS * MAP_S * 0.55)

    # 河、路都画在林子上面。
    for pts in ROADS:
        draw.line([wk(x, y) for x, y in pts], fill=(168, 140, 96), width=SS + 1)
    for pts in RIVERS:
        draw.line([wk(x, y) for x, y in pts], fill=(52, 92, 112), width=SS * 3)
        draw.line([wk(x, y) for x, y in pts], fill=(92, 148, 168), width=SS + 1)

    lx, ly = wk(*LAKE)
    rw, rh = 34 * SS, 20 * SS
    draw.ellipse((lx - rw, ly - rh, lx + rw, ly + rh), fill=(48, 96, 118))
    draw.ellipse((lx - rw + 4, ly - rh + 3, lx + rw - 6, ly + rh - 4), fill=(86, 150, 172))
    draw.ellipse((lx - 10, ly - 6, lx + 10, ly + 6), fill=(150, 164, 96))
    for x, y, rx, ry in ((124, 164, 7, 5), (140, 348, 6, 4), (214, 528, 8, 5)):
        px, py = wk(x, y)
        draw.ellipse((px - rx * SS, py - ry * SS, px + rx * SS, py + ry * SS), fill=(78, 140, 164))

    # 大裂谷：先铺一层发虚的紫雾，再压黑缝。
    rift = [wk(x, 112 + 8 * np.sin(x * 0.02)) for x in range(70, 440, 8)]
    glow = Image.new("L", (W, H), 0)
    gd = ImageDraw.Draw(glow)
    gd.line(rift, fill=210, width=54 * SS)
    glow = glow.filter(ImageFilter.GaussianBlur(radius=14 * SS))
    purple = Image.new("RGB", (W, H), (132, 68, 156))
    base = Image.composite(purple, base, glow.point(lambda p: min(255, int(p * 0.7))))
    draw = ImageDraw.Draw(base)
    draw.line(rift, fill=(36, 16, 52), width=16 * SS)
    draw.line(rift, fill=(20, 8, 32), width=7 * SS)

    # 海岸收一条细墨，比山脊轻。
    edge = land & dilate(~land)
    arr = np.array(base)
    arr[edge] = (42, 36, 30)
    base = Image.fromarray(arr, "RGB")

    page = base.resize((FW, FH), Image.Resampling.LANCZOS)
    d = ImageDraw.Draw(page)
    frame(d)
    title(d)
    compass(d, 118, 168)

    for x, y, name, scale in CAPS:
        fx, fy = fin(x, y)
        castle(d, fx, fy, scale)
        caption(page, name, fx + 16, fy - 8, 22)

    for name, x, y in BANNERS:
        banner(page, name, *fin(x, y))

    for name, x, y, size in PLACES:
        caption(page, name, *fin(x, y), size)

    dest = Path(__file__).resolve().parents[1] / "godot" / "assets" / "maps" / "continent.png"
    dest.parent.mkdir(parents=True, exist_ok=True)
    page.save(dest)
    print(dest)


if __name__ == "__main__":
    main()
