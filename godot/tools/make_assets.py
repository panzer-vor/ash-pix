"""真网格素材：32×48 巫女四帧、16×16 地砖、树、火把、灯光。"""
from PIL import Image

W, H = 32, 48
PAL = {
    "h": (36, 28, 52, 255),
    "H": (78, 70, 104, 255),
    "s": (242, 198, 168, 255),
    "S": (214, 156, 124, 255),
    "w": (246, 242, 232, 255),
    "W": (186, 176, 160, 255),
    "r": (186, 42, 54, 255),
    "R": (122, 28, 42, 255),
    "b": (214, 36, 58, 255),
    "g": (236, 186, 72, 255),
    "G": (156, 108, 36, 255),
    "e": (28, 22, 40, 255),
    "n": (128, 78, 48, 255),
    "k": (32, 20, 32, 255),
}


def blank():
    return [[None for _ in range(W)] for _ in range(H)]


def px(g, x, y, c):
    if c and 0 <= x < W and 0 <= y < H:
        g[y][x] = c


def rect(g, x, y, w, h, c):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            px(g, xx, yy, c)


def outline(g):
    mark = []
    for y in range(H):
        for x in range(W):
            if g[y][x] is None:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < W and 0 <= yy < H and g[yy][xx] is None:
                    mark.append((xx, yy))
    for x, y in mark:
        if g[y][x] is None:
            g[y][x] = "k"


def head(g, ox, oy):
    bands = [(5, 4), (4, 6), (3, 8), (2, 10), (2, 11), (2, 11), (3, 10), (4, 8), (5, 6), (6, 4)]
    for i, (sx, w) in enumerate(bands):
        rect(g, ox + sx, oy + i, w, 1, "h")
    # 脸在发带右侧，头顶窄、下巴收。
    rect(g, ox + 6, oy + 3, 6, 5, "s")
    rect(g, ox + 7, oy + 7, 4, 1, "S")
    px(g, ox + 7, oy + 4, "e")
    px(g, ox + 10, oy + 4, "e")
    px(g, ox + 6, oy + 1, "H")
    px(g, ox + 7, oy + 1, "H")
    # 发带在脑后。
    rect(g, ox + 1, oy + 2, 2, 2, "b")
    px(g, ox, oy + 3, "b")
    px(g, ox + 1, oy + 4, "b")
    # 马尾从耳后垂下去。
    for i, x in enumerate((ox + 2, ox + 1, ox + 1, ox, ox, ox + 1)):
        px(g, x, oy + 8 + i, "h")
        px(g, x + 1, oy + 8 + i, "h")


def sleeve(g, x, y, reach):
    rect(g, x, y, 4, 6 + reach, "w")
    rect(g, x, y + 5 + reach, 4, 2, "b")
    px(g, x + 1, y + 6 + reach, "s")


def cloth(g, y, arm, hem):
    rect(g, 13, y, 3, 2, "s")
    rect(g, 12, y + 2, 8, 7, "w")
    rect(g, 12, y + 7, 8, 2, "W")
    px(g, 15, y + 4, "b")
    px(g, 16, y + 4, "b")
    if arm < 0:
        sleeve(g, 6, y + 3, 2)
        sleeve(g, 20, y + 2, 0)
    elif arm > 0:
        sleeve(g, 8, y + 2, 0)
        sleeve(g, 20, y + 3, 2)
    else:
        sleeve(g, 8, y + 3, 0)
        sleeve(g, 20, y + 3, 0)
    top = y + 9
    for i in range(14):
        half = 4 + i // 3
        shift = hem if i > 8 else 0
        rect(g, 16 - half + shift, top + i, half * 2, 1, "r")
        px(g, 14 + shift, top + i, "R")
        px(g, 18 + shift, top + i, "R")
    rect(g, 15, top + 1, 2, 2, "g")
    px(g, 15, top + 2, "G")
    px(g, 16, top + 3, "b")
    return top + 12


def foot(g, x, y, lifted):
    yy = y - (2 if lifted else 0)
    rect(g, x, yy, 3, 2, "w")
    rect(g, x - 1, yy + 2, 5, 2, "n")
    px(g, x, yy + 2, "b")


def draw_frame(bob, hair, arm, hem, front_right):
    g = blank()
    y0 = 2 + bob
    head(g, 8 + hair, y0)
    hem_y = cloth(g, y0 + 10, arm, hem)
    if front_right is True:
        foot(g, 20, hem_y - 1, False)
        foot(g, 8, hem_y, True)
    elif front_right is False:
        foot(g, 8, hem_y - 1, False)
        foot(g, 20, hem_y, True)
    else:
        foot(g, 11, hem_y - 1, True)
        foot(g, 17, hem_y, False)
    outline(g)
    oy = y0
    ox = 8 + hair
    px(g, ox + 7, oy + 4, "e")
    px(g, ox + 10, oy + 4, "e")
    return g


def draw_pass(bob, lift_right):
    g = blank()
    y0 = 2 + bob
    head(g, 8, y0)
    hem_y = cloth(g, y0 + 10, 0, 0)
    if lift_right:
        foot(g, 18, hem_y - 1, True)
        foot(g, 11, hem_y, False)
    else:
        foot(g, 10, hem_y - 1, True)
        foot(g, 17, hem_y, False)
    outline(g)
    px(g, 15, y0 + 4, "e")
    px(g, 18, y0 + 4, "e")
    return g


FRAMES = [
    draw_frame(0, -1, -1, -1, True),
    draw_pass(1, False),
    draw_frame(0, 1, 1, 1, False),
    draw_pass(1, True),
]


def to_image(frames):
    sheet = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
    put = sheet.load()
    for i, g in enumerate(frames):
        for y in range(H):
            for x in range(W):
                c = g[y][x]
                if c:
                    put[i * W + x, y] = PAL[c]
    return sheet


def grass():
    im = Image.new("RGBA", (16, 16))
    p = im.load()
    base, a, b = (58, 102, 52, 255), (46, 84, 42, 255), (78, 128, 64, 255)
    for y in range(16):
        for x in range(16):
            p[x, y] = base
    for x, y in ((2, 3), (9, 6), (4, 12), (13, 11), (7, 8)):
        p[x, y] = a
    for x, y in ((11, 2), (3, 9), (14, 14)):
        p[x, y] = b
    return im


def dirt():
    im = Image.new("RGBA", (16, 16))
    p = im.load()
    base, a, b = (138, 104, 64, 255), (112, 82, 48, 255), (166, 128, 78, 255)
    for y in range(16):
        for x in range(16):
            p[x, y] = base
    for x, y in ((1, 4), (8, 2), (12, 9), (5, 13), (14, 6)):
        p[x, y] = a
    for x, y in ((6, 7), (10, 12)):
        p[x, y] = b
    return im


def tree():
    im = Image.new("RGBA", (24, 40), (0, 0, 0, 0))
    p = im.load()
    leaf, dark, trunk = (22, 72, 48, 255), (14, 48, 36, 255), (96, 62, 40, 255)
    bands = [6, 10, 14, 18, 20, 20, 18, 16, 12]
    for i, w in enumerate(bands):
        x0 = 12 - w // 2
        for x in range(x0, x0 + w):
            p[x, 1 + i] = dark if (x + i) % 5 == 0 else leaf
    for y in range(16, 38):
        p[10, y] = (64, 42, 30, 255)
        p[11, y] = trunk
        p[12, y] = trunk
        p[13, y] = (72, 48, 32, 255)
    return im


def npc():
    im = Image.new("RGBA", (16, 28), (0, 0, 0, 0))
    p = im.load()
    coat, shade, skin = (64, 78, 96, 255), (40, 50, 66, 255), (232, 186, 156, 255)
    for y in range(4, 12):
        for x in range(5, 11):
            p[x, y] = coat
    for y in range(12, 24):
        for x in range(4, 12):
            p[x, y] = coat if x > 5 else shade
    p[6, 7] = skin
    p[9, 7] = skin
    p[7, 8] = (24, 18, 28, 255)
    p[8, 8] = (24, 18, 28, 255)
    return im


def torch():
    im = Image.new("RGBA", (8, 16), (0, 0, 0, 0))
    p = im.load()
    for y in range(7, 16):
        p[3, y] = (92, 64, 42, 255)
        p[4, y] = (68, 46, 32, 255)
    for x, y, c in (
        (3, 2, (255, 214, 96, 255)),
        (4, 2, (255, 160, 48, 255)),
        (2, 3, (255, 160, 48, 255)),
        (3, 3, (255, 236, 170, 255)),
        (4, 3, (255, 214, 96, 255)),
        (5, 3, (255, 120, 40, 255)),
        (3, 4, (255, 120, 40, 255)),
        (4, 5, (255, 96, 32, 255)),
    ):
        p[x, y] = c
    return im


def light():
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    p = im.load()
    cx = cy = 63.5
    for y in range(128):
        for x in range(128):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / 64
            if d < 1:
                a = int(255 * (1 - d) ** 2)
                p[x, y] = (255, 255, 255, a)
    return im


def main():
    root = r"d:\workspace\wuqi-pixel\godot\assets"
    sheet = to_image(FRAMES)
    sheet.save(root + r"\miko_walk.png")
    tiles = Image.new("RGBA", (32, 16))
    tiles.paste(grass(), (0, 0))
    tiles.paste(dirt(), (16, 0))
    tiles.save(root + r"\tiles.png")
    tree().save(root + r"\tree.png")
    npc().save(root + r"\npc.png")
    torch().save(root + r"\torch.png")
    light().save(root + r"\light.png")
    preview = sheet.resize((sheet.width * 4, sheet.height * 4), Image.Resampling.NEAREST)
    preview.save(r"d:\workspace\wuqi-pixel\godot\tools\miko-preview.png")
    print(sheet.size)


if __name__ == "__main__":
    main()
