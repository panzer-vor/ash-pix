# 斩击。细弧，白刃只有一像素，后面拖一条淡的残影。不要画成粗杠。
from PIL import Image

W, H = 96, 64
P0 = (8, 8)
P1 = (46, 16)
P2 = (88, 54)


def curve(t):
    u = 1.0 - t
    x = u * u * P0[0] + 2 * u * t * P1[0] + t * t * P2[0]
    y = u * u * P0[1] + 2 * u * t * P1[1] + t * t * P2[1]
    return x, y


def tangent(t):
    u = 1.0 - t
    dx = 2 * u * (P1[0] - P0[0]) + 2 * t * (P2[0] - P1[0])
    dy = 2 * u * (P1[1] - P0[1]) + 2 * t * (P2[1] - P1[1])
    length = (dx * dx + dy * dy) ** 0.5 or 1.0
    return -dy / length, dx / length


def put(px, x, y, color):
    sx, sy = int(x), int(y)
    if 0 <= sx < W and 0 <= sy < H:
        px[sx, sy] = color


def paint(step):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    t_end = (0.38, 0.7, 1.0, 1.0)[step]
    fade = 0.4 if step == 3 else 1.0
    steps = 160
    for i in range(steps):
        t = i / (steps - 1)
        if t > t_end:
            break
        # 起手淡，刀尖亮，看起来在走而不是涂上去
        life = 0.25 + 0.75 * (t / t_end)
        if step == 3:
            life *= 0.45
        x, y = curve(t)
        nx, ny = tangent(t)
        core = (255, 248, 230, int(255 * life * fade))
        edge = (196, 46, 42, int(180 * life * fade))
        ghost = (255, 220, 190, int(70 * life * fade))
        put(px, x, y, core)
        put(px, x + nx, y + ny, edge)
        if step >= 1 and t < t_end - 0.12:
            put(px, x - nx * 2, y - ny * 2, ghost)
    if step >= 2:
        # 刀尖几颗分开的火星，不糊成一块
        tip = curve(t_end)
        nx, ny = tangent(min(t_end, 0.98))
        sparks = ((0, 0), (3, -2), (-2, 3), (5, 1), (-4, -1))
        if step == 3:
            sparks = ((2, -3), (-1, 4), (6, 0))
        for ox, oy in sparks:
            put(px, tip[0] + ox, tip[1] + oy, (255, 236, 186, int(230 * fade)))
        put(px, tip[0] + nx * 2, tip[1] + ny * 2, (255, 252, 240, int(255 * fade)))
    return im


folder = r"d:\workspace\wuqi-pixel\godot\assets\fx"
sheet = Image.new("RGBA", (W * 4, H), (18, 16, 14, 255))
for i in range(4):
    frame = paint(i)
    frame.save(folder + r"\slash-%d.png" % i)
    sheet.alpha_composite(frame, (i * W, 0))
sheet.convert("RGB").save(r"d:\workspace\wuqi-pixel\tools\slash-preview.png")
print("saved")
