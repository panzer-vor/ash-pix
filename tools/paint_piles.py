# 抽牌堆是整齐的牌背，弃牌堆是散开的牌面。意图是小图标，不写字。
from PIL import Image

PAL = {
    "k": (28, 18, 14, 255),
    "back": (58, 78, 112, 255),
    "back_l": (118, 150, 188, 255),
    "back_d": (32, 42, 64, 255),
    "face": (236, 214, 176, 255),
    "face_d": (168, 132, 88, 255),
    "edge": (92, 64, 40, 255),
    "steel": (214, 214, 206, 255),
    "steel_d": (96, 96, 92, 255),
    "red": (168, 36, 32, 255),
    "blue": (48, 108, 186, 255),
    "blue_l": (156, 206, 244, 255),
}


def blank(w, h):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, im.load()


def rect(px, w, h, x0, y0, x1, y1, fill, edge="k"):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if 0 <= x < w and 0 <= y < h:
                px[x, y] = PAL[edge if x in (x0, x1) or y in (y0, y1) else fill]


def card(px, w, h, x, y, cw, ch, fill):
    rect(px, w, h, x, y, x + cw, y + ch, fill, "edge")
    rect(px, w, h, x + 2, y + 2, x + cw - 2, y + 3, "back_l" if fill.startswith("back") else "face")


W, H = 64, 48


def shadow(px, x0, y0, x1, y1):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if 0 <= x < W and 0 <= y < H and px[x, y][3] == 0:
                px[x, y] = (20, 16, 12, 90)


def card_back(px, x, y, w, h, tone):
    hi, mid, lo = tone
    rect(px, W, H, x, y, x + w, y + h, "k", "k")
    for yy in range(y + 1, y + h):
        t = (yy - y) / float(h)
        col = tuple(int(hi[i] + (lo[i] - hi[i]) * t) for i in range(3)) + (255,)
        for xx in range(x + 1, x + w):
            px[xx, yy] = col
    rect(px, W, H, x + 3, y + 3, x + w - 3, y + h - 3, "k", "k")
    for yy in range(y + 4, y + h - 3):
        for xx in range(x + 4, x + w - 3):
            px[xx, yy] = mid + (255,)
    cx, cy = x + w // 2, y + h // 2
    for dy, row in enumerate(("  #  ", " ### ", "#####", " ### ", "  #  ")):
        for dx, ch in enumerate(row):
            if ch == "#":
                px[cx - 2 + dx, cy - 2 + dy] = (236, 206, 120, 255)


def card_face(px, x, y, w, h):
    rect(px, W, H, x, y, x + w, y + h, "k", "k")
    for yy in range(y + 1, y + h):
        t = (yy - y) / float(h)
        col = tuple(int(236 + (176 - 236) * t) for _ in range(1))
        paper = (int(240 - 40 * t), int(220 - 48 * t), int(186 - 50 * t), 255)
        for xx in range(x + 1, x + w):
            px[xx, yy] = paper
    rect(px, W, H, x + 4, y + 4, x + w - 4, y + 6, "edge", "edge")
    rect(px, W, H, x + 4, y + 8, x + w - 8, y + 9, "edge", "edge")
    # 右下角一把小红剑，表示打出去的牌
    sx, sy = x + w - 9, y + h - 10
    for i in range(6):
        px[sx + 2, sy + i] = PAL["red"]
    px[sx, sy + 4] = PAL["red"]
    px[sx + 1, sy + 4] = PAL["red"]
    px[sx + 3, sy + 4] = PAL["red"]
    px[sx + 4, sy + 4] = PAL["red"]


deck, dpx = blank(W, H)
shadow(dpx, 14, 40, 50, 45)
card_back(dpx, 10, 20, 34, 22, ((46, 62, 96), (28, 40, 68), (22, 30, 52)))
card_back(dpx, 14, 14, 34, 22, ((70, 98, 140), (40, 62, 102), (28, 42, 74)))
card_back(dpx, 18, 6, 34, 22, ((150, 186, 220), (72, 112, 168), (36, 64, 110)))
deck.save(r"d:\workspace\wuqi-pixel\godot\assets\cards\deck.png")

discard, cpx = blank(W, H)
shadow(cpx, 12, 40, 54, 46)
card_back(cpx, 6, 18, 30, 22, ((40, 52, 78), (26, 34, 54), (18, 24, 40)))
card_face(cpx, 16, 12, 30, 22)
card_face(cpx, 26, 5, 30, 22)
discard.save(r"d:\workspace\wuqi-pixel\godot\assets\cards\discard.png")


def sword():
    # 纯红的剑，深色描边，草地上也能看清。
    im, px = blank(20, 20)
    red = (228, 28, 24, 255)
    edge = (28, 6, 6, 255)
    for y in range(2, 13):
        for x in range(8, 12):
            px[x, y] = red
    px[9, 1] = red
    px[10, 1] = red
    for x in range(4, 16):
        px[x, 13] = red
        px[x, 14] = red
    for y in range(15, 18):
        px[9, y] = red
        px[10, y] = red
    src = [row[:] for row in [[px[x, y] for x in range(20)] for y in range(20)]]
    for y in range(20):
        for x in range(20):
            if src[y][x][3] != 0:
                continue
            hit = False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < 20 and 0 <= ny < 20 and src[ny][nx][3] != 0:
                        hit = True
            if hit:
                px[x, y] = edge
    im.save(r"d:\workspace\wuqi-pixel\godot\assets\fx\intent-attack.png")


def shield():
    im, px = blank(16, 16)
    for y in range(3, 13):
        half = 5 if y < 9 else 5 - (y - 8)
        for x in range(8 - half, 8 + half):
            edge = x in (8 - half, 8 + half - 1) or y in (3, 12)
            px[x, y] = PAL["k"] if edge else (PAL["blue_l"] if y < 6 else PAL["blue"])
    px[8, 6] = PAL["steel"]
    px[8, 7] = PAL["steel"]
    px[7, 7] = PAL["steel"]
    px[8, 8] = PAL["steel"]
    im.save(r"d:\workspace\wuqi-pixel\godot\assets\fx\intent-guard.png")


sword()
shield()
print("saved")
