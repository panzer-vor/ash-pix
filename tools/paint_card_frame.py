# 整张牌的底：铜边、四角铆钉、羊皮纸颗粒、插画凹槽。尺寸就是牌的大小。
from PIL import Image

W, H = 86, 128
M = 8
K = (26, 15, 10, 255)
BRASS_D = (86, 56, 26, 255)
BRASS = (168, 124, 58, 255)
BRASS_H = (236, 206, 132, 255)
BRASS_S = (112, 76, 34, 255)
INNER = (46, 28, 16, 255)
PAPER = (164, 126, 78, 255)
PAPER_L = (198, 162, 112, 255)
PAPER_D = (124, 90, 52, 255)
WELL = (92, 64, 36, 255)
FIBER = (90, 62, 34, 255)

im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = im.load()


def grain(x, y):
    n = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return n & 255


def paper(x, y, well):
    n = grain(x, y)
    if well and 10 <= ((x + y) % 14) <= 11 and n > 180:
        return FIBER
    if n % 17 == 0:
        return FIBER
    if n % 9 == 0:
        return PAPER_L
    if n % 13 == 0:
        return PAPER_D
    return WELL if well else PAPER


def border(depth, light):
    if depth == 0:
        return K
    if depth == 1:
        return BRASS_H if light else BRASS_D
    if depth <= 4:
        return BRASS if light else BRASS_S
    if depth == 5:
        return BRASS_D
    if depth == 6:
        return INNER
    return PAPER_D


for y in range(H):
    for x in range(W):
        depth = min(x, y, W - 1 - x, H - 1 - y)
        if depth >= M:
            in_well = 10 <= x <= W - 11 and 10 <= y <= 64
            px[x, y] = paper(x, y, in_well)
            continue
        if y < M and M <= x < W - M:
            light = True
        elif y >= H - M and M <= x < W - M:
            light = False
        elif x < M:
            light = True
        else:
            light = False
        px[x, y] = border(depth, light)

for cx, cy in ((6, 6), (W - 8, 6), (6, H - 8), (W - 8, H - 8)):
    px[cx, cy] = BRASS_H
    px[cx + 1, cy] = BRASS
    px[cx, cy + 1] = BRASS_S
    px[cx + 1, cy + 1] = BRASS_D

out = r"d:\workspace\wuqi-pixel\godot\assets\cards\card-face.png"
im.save(out)
preview = im.resize((W * 4, H * 4), Image.NEAREST)
bg = Image.new("RGBA", preview.size, (22, 18, 16, 255))
bg.alpha_composite(preview)
bg.convert("RGB").save(r"d:\workspace\wuqi-pixel\tools\card-frame-preview.png")
print("saved")
