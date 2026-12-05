# 打击牌面：斜剑。剑柄要占得住地方：护手、缠绳的握柄、剑首都分开。
import math
from PIL import Image

W, H = 72, 56
PAL = {
    "k": (28, 18, 14, 255),
    "edge": (246, 250, 252, 255),
    "hi": (220, 228, 234, 255),
    "mid": (168, 180, 190, 255),
    "sh": (108, 120, 132, 255),
    "gold": (228, 184, 96, 255),
    "gold_d": (156, 108, 48, 255),
    "grip": (122, 74, 42, 255),
    "grip_l": (168, 112, 68, 255),
    "grip_d": (74, 44, 28, 255),
}

im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = im.load()


def put(x, y, c):
    if 0 <= x < W and 0 <= y < H:
        px[int(x), int(y)] = PAL[c]


def stroke(ax, ay, bx, by, r0, r1, paint):
    # paint(x, y, dist, t, side) -> 颜色名，空则不画
    minx = int(min(ax, bx) - r0 - r1 - 2)
    maxx = int(max(ax, bx) + r0 + r1 + 2)
    miny = int(min(ay, by) - r0 - r1 - 2)
    maxy = int(max(ay, by) + r0 + r1 + 2)
    abx, aby = bx - ax, by - ay
    length2 = abx * abx + aby * aby
    for y in range(miny, maxy + 1):
        for x in range(minx, maxx + 1):
            if length2 <= 0:
                t = 0
                dist = math.hypot(x - ax, y - ay)
                side = 1
            else:
                t = ((x - ax) * abx + (y - ay) * aby) / length2
                t = max(0.0, min(1.0, t))
                qx, qy = ax + abx * t, ay + aby * t
                dist = math.hypot(x - qx, y - qy)
                side = abx * (y - ay) - aby * (x - ax)
            radius = r0 + (r1 - r0) * t
            if dist <= radius + 0.35:
                color = paint(dist, t, side, radius)
                if color:
                    put(x, y, color)


def blade_color(dist, t, side, radius):
    if dist > radius - 0.85:
        return "k"
    # 一侧是刃口
    if side < 0 and dist > radius * 0.25:
        return "edge" if dist > radius * 0.55 else "hi"
    if t > 0.82:
        return "hi"
    if side > 0 and dist > radius * 0.35:
        return "sh"
    return "mid"


def guard_color(dist, _t, side, radius):
    if dist > radius - 0.8:
        return "k"
    return "gold" if side <= 0 else "gold_d"


def grip_color(dist, t, _side, radius):
    if dist > radius - 0.85:
        return "k"
    # 两道缠绳
    if 0.28 < t < 0.40 or 0.62 < t < 0.74:
        return "grip_l" if dist < radius * 0.45 else "gold_d"
    if dist > radius * 0.62:
        return "grip_d"
    return "grip"


def disc(cx, cy, r, color, outline="k"):
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            d = math.hypot(x - cx, y - cy)
            if d <= r:
                put(x, y, outline if d > r - 1.05 else color)


# 先剑身，再握柄，护手压在交接处，最后剑首。
stroke(32, 32, 63, 7, 4.3, 1.1, blade_color)
stroke(30, 34, 14, 46, 3.8, 3.6, grip_color)
stroke(26, 22, 42, 40, 2.6, 2.6, guard_color)
disc(10, 49, 4.4, "gold")
put(9, 48, "gold")
put(8, 48, "edge")

# 深色描边贴在暗底上会像断开。护手和剑身、剑柄相接的那一圈改成金属色。
STEEL = {PAL["edge"], PAL["hi"], PAL["mid"], PAL["sh"]}
GOLD = {PAL["gold"], PAL["gold_d"]}
GRIP = {PAL["grip"], PAL["grip_l"], PAL["grip_d"]}
for y in range(1, H - 1):
    for x in range(1, W - 1):
        if px[x, y] != PAL["k"]:
            continue
        seen = set()
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                seen.add(px[x + dx, y + dy])
        if (seen & GOLD) and (seen & (STEEL | GRIP)):
            put(x, y, "gold_d")

# 剑尖再收一点
put(64, 6, "k")
put(63, 7, "hi")
put(62, 8, "edge")

out = r"d:\workspace\wuqi-pixel\godot\assets\cards\strike-hand.png"
im.save(out)
preview = im.resize((W * 6, H * 6), Image.NEAREST)
bg = Image.new("RGBA", preview.size, (28, 24, 22, 255))
bg.alpha_composite(preview)
bg.convert("RGB").save(r"d:\workspace\wuqi-pixel\tools\strike-sword-preview.png")
print("saved")
