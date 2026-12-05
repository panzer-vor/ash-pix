# 打击牌面：正对镜头的拳头，只画手。四颗指节和拇指要分开能认出来。
from PIL import Image

W, H = 72, 56
PAL = {
    "k": (32, 20, 14, 255),
    "p": (255, 236, 214, 255),
    "h": (240, 196, 156, 255),
    "m": (210, 154, 110, 255),
    "s": (164, 108, 70, 255),
    "d": (112, 68, 42, 255),
    "w": (74, 46, 30, 255),
    "i": (255, 248, 220, 255),
    "j": (255, 196, 112, 255),
}

mask = [[False] * W for _ in range(H)]


def ellipse(cx, cy, rx, ry):
    for y in range(cy - ry, cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            if 0 <= x < W and 0 <= y < H:
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    mask[y][x] = True


def rect(x0, y0, x1, y1):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if 0 <= x < W and 0 <= y < H:
                mask[y][x] = True


# 掌心在下，四指指节在上，拇指在左侧
ellipse(36, 34, 22, 14)
rect(20, 40, 50, 48)
ellipse(16, 16, 8, 9)
ellipse(30, 12, 8, 9)
ellipse(44, 12, 8, 9)
ellipse(56, 17, 7, 8)
ellipse(10, 30, 7, 9)

im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = im.load()


def on(x, y):
    return 0 <= x < W and 0 <= y < H and mask[y][x]


for y in range(H):
    for x in range(W):
        if not on(x, y):
            continue
        edge = not (on(x - 1, y) and on(x + 1, y) and on(x, y - 1) and on(x, y + 1))
        if edge:
            px[x, y] = PAL["k"]
            continue
        t = (x + y * 0.8) / 90
        px[x, y] = PAL["h"] if t < 0.42 else PAL["m"] if t < 0.62 else PAL["s"] if t < 0.82 else PAL["d"]

# 指节之间的暗沟，让四指分开
for cx, cy in ((23, 14), (37, 13), (50, 15)):
    for dy in range(-6, 5):
        x, y = cx, cy + dy
        if on(x, y) and px[x, y] != PAL["k"]:
            px[x, y] = PAL["d"]

# 每颗指节一道横折，和左上高光
for cx, cy in ((16, 15), (30, 11), (44, 11), (56, 16)):
    for dx in range(-4, 5):
        x, y = cx + dx, cy + 2
        if on(x, y) and px[x, y] != PAL["k"]:
            px[x, y] = PAL["s"]
    for dx, dy in ((-3, -3), (-2, -3), (-3, -2), (-2, -2)):
        x, y = cx + dx, cy + dy
        if on(x, y) and px[x, y] != PAL["k"]:
            px[x, y] = PAL["p"]

# 拇指指甲
for dx, dy in ((-2, -2), (-1, -2), (-2, -1), (-1, -1)):
    x, y = 10 + dx, 26 + dy
    if on(x, y) and px[x, y] != PAL["k"]:
        px[x, y] = PAL["p"]

# 指节前方的短冲击，表示这一下打出去
for x, y, c in (
    (66, 10, "j"), (67, 11, "i"), (68, 12, "j"), (67, 13, "i"), (66, 14, "j"),
    (69, 12, "i"),
):
    if 0 <= x < W and 0 <= y < H and not on(x, y):
        px[x, y] = PAL[c]

out = r"d:\workspace\wuqi-pixel\godot\assets\cards\strike-hand.png"
im.save(out)
preview = im.resize((W * 6, H * 6), Image.NEAREST)
bg = Image.new("RGBA", preview.size, (28, 24, 22, 255))
bg.alpha_composite(preview)
bg.convert("RGB").save(r"d:\workspace\wuqi-pixel\tools\strike-hand-preview.png")
print("saved")
