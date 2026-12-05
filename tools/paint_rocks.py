# 手绘像素石头，替换 build_octo_forest.py 用 LOD 贴图糊出来的 rock-*.png。
# 24×20 画布，俯视：左上受光、右下落影、1px 深色描边，部分带青苔。
from PIL import Image
import os

OUT = r"D:\workspace\wuqi-pixel\godot\assets\forest"
W, H = 24, 20

OUTLINE = (44, 40, 34, 255)
LIGHT = (172, 168, 152, 255)
MID = (124, 120, 108, 255)
DARK = (78, 74, 66, 255)
CREV = (58, 54, 48, 255)
MOSS_L = (96, 132, 64, 255)
MOSS_D = (70, 102, 48, 255)


def rows_to_mask(rows):
    """rows: {y: (x0, x1)} 每行左右端点，生成掩码集合"""
    mask = set()
    for y, (x0, x1) in rows.items():
        for x in range(x0, x1 + 1):
            mask.add((x, y))
    return mask


def shade(mask, seed_dots):
    """按法线方向上色：顶部亮、底部暗、中间过渡，手工点高光和缝隙"""
    px = {}
    ys = [y for _, y in mask]
    y_top, y_bot = min(ys), max(ys)
    span = max(1, y_bot - y_top)
    for (x, y) in mask:
        t = (y - y_top) / span
        if t < 0.38:
            c = LIGHT
        elif t < 0.72:
            c = MID
        else:
            c = DARK
        px[(x, y)] = c
    for (x, y), c in seed_dots.items():
        if (x, y) in mask:
            px[(x, y)] = c
    return px


def outline(px, mask):
    """贴透明的邻接像素压成描边色"""
    for (x, y) in list(px.keys()):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in mask:
                px[(x, y)] = OUTLINE
                break
    return px


def moss(px, spots, light_first=True):
    for i, (x, y) in enumerate(spots):
        if (x, y) in px:
            px[(x, y)] = MOSS_L if (i % 2 == 0) == light_first else MOSS_D
    return px


def bake(px):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for (x, y), c in px.items():
        im.putpixel((x, y), c)
    return im


# 石头 0：宽卵石，三块面
m0 = rows_to_mask({
    6: (9, 15),
    7: (6, 18),
    8: (4, 20),
    9: (3, 21),
    10: (3, 21),
    11: (2, 22),
    12: (3, 22),
    13: (3, 21),
    14: (4, 21),
    15: (5, 20),
    16: (7, 18),
})
p0 = shade(m0, {
    (7, 8): LIGHT, (8, 7): LIGHT, (12, 6): LIGHT,
    (16, 13): CREV, (17, 13): CREV, (9, 12): CREV,
    (13, 9): MID, (14, 9): MID, (6, 11): MID,
})
outline(p0, m0)

# 石头 1：立石带尖顶，顶上青苔
m1 = rows_to_mask({
    3: (11, 13),
    4: (10, 14),
    5: (9, 15),
    6: (8, 16),
    7: (8, 17),
    8: (7, 17),
    9: (6, 18),
    10: (6, 19),
    11: (6, 19),
    12: (7, 19),
    13: (7, 18),
    14: (8, 18),
    15: (9, 17),
})
p1 = shade(m1, {
    (11, 3): LIGHT, (10, 4): LIGHT, (11, 4): LIGHT, (10, 5): LIGHT,
    (15, 9): DARK, (16, 10): DARK, (16, 11): DARK,
    (12, 8): CREV, (13, 11): CREV, (9, 10): MID,
})
outline(p1, m1)
moss(p1, [(10, 6), (11, 6), (9, 7), (10, 7), (12, 5), (11, 7), (13, 6)])

# 石头 2：扁石板
m2 = rows_to_mask({
    9: (7, 17),
    10: (5, 19),
    11: (4, 20),
    12: (3, 21),
    13: (3, 21),
    14: (4, 20),
    15: (5, 19),
    16: (8, 17),
})
p2 = shade(m2, {
    (8, 9): LIGHT, (12, 9): LIGHT, (6, 10): LIGHT,
    (10, 11): MID, (11, 11): MID, (15, 12): MID,
    (18, 13): CREV, (7, 13): CREV,
})
outline(p2, m2)

# 石头 3：双石丛，大带小
m3 = rows_to_mask({
    6: (6, 10),
    7: (5, 11),
    8: (4, 12),
    9: (4, 12),
    10: (5, 12),
    11: (6, 11),
    9 + 3: (15, 19),
    10 + 3: (14, 20),
    11 + 3: (14, 20),
    12 + 3: (15, 19),
})
p3 = shade(m3, {
    (6, 6): LIGHT, (7, 6): LIGHT, (5, 7): LIGHT,
    (10, 9): DARK, (11, 9): DARK,
    (8, 8): CREV,
    (15, 12): LIGHT, (16, 12): LIGHT,
    (19, 14): DARK, (17, 13): MID,
})
outline(p3, m3)
moss(p3, [(5, 8), (6, 8), (6, 9), (7, 7), (15, 13), (16, 13)], light_first=False)

for i, p in enumerate([p0, p1, p2, p3]):
    bake(p).save(os.path.join(OUT, f"rock-{i}.png"))
    print(f"rock-{i}.png  {len(p)} px")
print("done")
