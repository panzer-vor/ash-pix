# 长条卡牌。纸面一样，外框按种类上色。费用圆仍是蓝的。
from PIL import Image

# 圆比牌身高，上下边贴住牌的顶和底，圆心仍在右边线上。
W, H = 91, 26
BODY = 78
CX, CY, R = 77, 12, 13
K = (22, 14, 10, 255)
TONES = {
    "red": ((244, 140, 112), (168, 40, 34), (88, 16, 16), (58, 14, 14)),
    "blue": ((156, 208, 244), (40, 102, 184), (16, 40, 96), (14, 28, 62)),
    "gray": ((236, 236, 230), (176, 176, 168), (96, 96, 92), (70, 70, 66)),
    "green": ((168, 226, 136), (40, 146, 62), (16, 70, 30), (14, 46, 22)),
    "purple": ((214, 176, 232), (132, 78, 160), (72, 36, 96), (48, 24, 64)),
}


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def paper(y):
    t = y / (H - 1)
    top = (228, 204, 158)
    mid = (196, 156, 102)
    bot = (154, 114, 68)
    if t < 0.42:
        return mix(top, mid, t / 0.42)
    return mix(mid, bot, (t - 0.42) / 0.58)


def paper_gray(y):
    t = y / (H - 1)
    top = (208, 208, 202)
    mid = (158, 158, 152)
    bot = (112, 112, 106)
    if t < 0.42:
        return mix(top, mid, t / 0.42)
    return mix(mid, bot, (t - 0.42) / 0.58)


def in_circle(x, y):
    dx, dy = x - CX, y - CY
    return dx * dx + dy * dy <= R * R


def circle(x, y, gray=False):
    dx, dy = x - CX, y - CY
    dist = (dx * dx + dy * dy) ** 0.5
    if dist > R - 1.1:
        return K
    if gray:
        if dist > R - 2.6:
            return (214, 214, 208, 255) if dy < 1 else (78, 78, 74, 255)
        if dy < 0:
            return (168, 168, 162, 255)
        return (96, 96, 92, 255)
    if dist > R - 2.6:
        return (236, 210, 148, 255) if dy < 1 else (96, 64, 30, 255)
    if dy < -3 and dx < 1:
        return (168, 214, 246, 255)
    if dy < 0:
        return (72, 132, 204, 255)
    return (26, 58, 122, 255)


def paint(tone, with_gem, filename=None, width=None):
    hi, mid, lo, inner = TONES[tone]
    w = W if width is None else width
    im = Image.new("RGBA", (w, H), (0, 0, 0, 0))
    px = im.load()
    right = w if not with_gem else BODY
    for y in range(H):
        shade = paper_gray(y) if tone == "gray" else paper(y)
        for x in range(right):
            depth = min(x, y, right - 1 - x, H - 1 - y)
            if depth <= 0:
                px[x, y] = K
            elif depth == 1:
                px[x, y] = hi + (255,) if (y < 3 or x < 3) else lo + (255,)
            elif depth == 2:
                px[x, y] = mid + (255,)
            else:
                color = shade
                if y == 3:
                    color = mix(shade, (255, 236, 196), 0.45)
                elif y >= H - 4:
                    color = mix(shade, inner, 0.28)
                px[x, y] = color
    if with_gem:
        for y in range(H):
            for x in range(W):
                if in_circle(x, y):
                    px[x, y] = circle(x, y, tone == "gray")
    path = filename or (r"d:\workspace\wuqi-pixel\godot\assets\cards\card-strip-%s.png" % tone)
    im.save(path)
    return im


sheet = Image.new("RGBA", (W * 4 + 12, H), (18, 16, 14, 255))
for i, tone in enumerate(("red", "blue", "gray", "green")):
    frame = paint(tone, True)
    sheet.alpha_composite(frame, (i * (W + 4), 0))
# 被动没有费用圆，长度只到主动牌身的右边线，框用紫色。
paint("purple", False, r"d:\workspace\wuqi-pixel\godot\assets\cards\card-strip-passive.png", BODY)
sheet.convert("RGB").save(r"d:\workspace\wuqi-pixel\tools\card-strip-preview.png")
print("saved")
