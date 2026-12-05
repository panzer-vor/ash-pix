# 防御牌面：一面盾。木面、铁边、中心铁钉，没有人。
from PIL import Image

W, H = 72, 56
PAL = {
    "k": (32, 20, 14, 255),
    "p": (236, 228, 210, 255),
    "h": (196, 206, 214, 255),
    "m": (132, 146, 158, 255),
    "s": (78, 90, 102, 255),
    "d": (48, 56, 64, 255),
    "wood": (176, 122, 72, 255),
    "wood_l": (214, 164, 104, 255),
    "wood_d": (120, 76, 44, 255),
}

# 上宽下尖的盾形
SPANS = []
for y, x0, x1 in (
    (4, 30, 42), (5, 26, 46), (6, 22, 50), (7, 19, 53), (8, 17, 55),
):
    SPANS.append((y, x0, x1))
for y in range(9, 24):
    SPANS.append((y, 16, 56))
for i, y in enumerate(range(24, 50)):
    inset = i
    SPANS.append((y, 16 + inset, 56 - inset))

mask = [[False] * W for _ in range(H)]
for y, x0, x1 in SPANS:
    if x0 > x1:
        continue
    for x in range(x0, x1 + 1):
        mask[y][x] = True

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
        # 上沿受光
        if y < 12 or x < 24:
            px[x, y] = PAL["wood_l"]
        elif y > 36 or x > 48:
            px[x, y] = PAL["wood_d"]
        else:
            px[x, y] = PAL["wood"]

# 内圈铁边，两像素
rim = []
for y in range(H):
    for x in range(W):
        if not on(x, y) or px[x, y] == PAL["k"]:
            continue
        near = False
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                if max(abs(dx), abs(dy)) == 0:
                    continue
                nx, ny = x + dx, y + dy
                if not on(nx, ny):
                    near = True
        if near:
            rim.append((x, y))
for x, y in rim:
    px[x, y] = PAL["h"] if y < 18 or x < 30 else PAL["m"] if y < 34 else PAL["s"]

# 中心铆钉
for y in range(16, 29):
    for x in range(30, 43):
        if ((x - 36) / 6) ** 2 + ((y - 22) / 6) ** 2 <= 1 and on(x, y):
            edge = ((x - 36) / 6) ** 2 + ((y - 22) / 6) ** 2 > 0.55
            px[x, y] = PAL["d"] if edge else PAL["p"] if x < 35 and y < 21 else PAL["h"]

out = r"d:\workspace\wuqi-pixel\godot\assets\cards\guard-shield.png"
im.save(out)
preview = im.resize((W * 6, H * 6), Image.NEAREST)
bg = Image.new("RGBA", preview.size, (28, 24, 22, 255))
bg.alpha_composite(preview)
bg.convert("RGB").save(r"d:\workspace\wuqi-pixel\tools\guard-shield-preview.png")
print("saved")
