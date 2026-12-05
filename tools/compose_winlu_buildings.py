# 用 Winlu 切件拼装洛城建筑：屋顶 + 墙面 + 门 + 窗，输出独立 PNG 精灵
from PIL import Image, ImageDraw
import os

BLOCKS = r"D:\workspace\wuqi-pixel\tools\winlu_blocks"
OUT = r"D:\workspace\wuqi-pixel\godot\assets\city\winlu"
os.makedirs(OUT, exist_ok=True)


def load(name):
    return Image.open(os.path.join(BLOCKS, name)).convert("RGBA")


# 窗户直接从 B 图集按格子裁，保证单扇
_B = Image.open(r"D:\workspace\wuqi-pixel\sources\Fantasy Exterior - Other Engines\Fantasy_Outside_B.png").convert("RGBA")
WIN_CELLS = {
    "wlit": (2, 0, 48, 48),
    "wdark": (3, 0, 48, 48),
    "wlattice": (5, 0, 48, 48),
    "wshut": (2, 1, 48, 48),
    "warch_lit": (2, 2, 48, 96),
    "warch_dark": (1, 2, 48, 96),
    "wsmall_lit": (3, 4, 48, 48),
    "wsmall_dark": (2, 4, 48, 48),
}


def load_win(key):
    x, y, w, h = WIN_CELLS[key]
    cell = _B.crop((x * 48, y * 48, x * 48 + w, y * 48 + h))
    import numpy as np
    a = np.asarray(cell)[:, :, 3]
    yy, xx = np.where(a > 8)
    return cell.crop((xx.min(), yy.min(), xx.max() + 1, yy.max() + 1))


def tile_horizontal(block, target_w, target_h, edge=20):
    """高度归一到 target_h，宽度平铺到 target_w，两端保留收边"""
    w = max(8, round(block.width * target_h / block.height))
    b = block.resize((w, target_h), Image.LANCZOS)
    edge = min(edge, w // 3)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    mid = b.crop((edge, 0, w - edge, target_h))
    x = edge
    while x < target_w - edge:
        canvas.paste(mid, (x, 0), mid)
        x += mid.width
    canvas.paste(b.crop((0, 0, edge, target_h)), (0, 0))
    canvas.paste(b.crop((w - edge, 0, w, target_h)), (target_w - edge, 0))
    return canvas


def compose(name, width, roof, wall, door, windows, roof_h=96, wall_h=96, lit=True):
    """width: 墙面宽（48 网格像素）。roof/wall: 块名。windows: [(窗名, 相对位置 0~1)]"""
    over = 8  # 屋顶左右挑出
    canvas = Image.new("RGBA", (width + over * 2, roof_h + wall_h), (0, 0, 0, 0))
    r = tile_horizontal(load(roof), width + over * 2, roof_h, edge=16)
    canvas.paste(r, (0, 0), r)
    w = tile_horizontal(load(wall), width, wall_h, edge=20)
    canvas.paste(w, (over, roof_h), w)
    # 门：底部对齐墙面底
    d = load(door)
    dx = over + (width - d.width) // 2
    dy = roof_h + wall_h - d.height
    canvas.paste(d, (dx, dy), d)
    # 窗：放在墙面上半
    for win, rel in windows:
        wimg = load_win(win)
        wx = over + int(rel * width) - wimg.width // 2
        wy = roof_h + max(2, (wall_h - wimg.height) // 4)
        canvas.paste(wimg, (wx, wy), wimg)
    canvas.save(os.path.join(OUT, name + ".png"))
    return canvas


SPECS = [
    # 四大功能建筑
    dict(name="guild", width=288, roof="roof_07.png", wall="wall_01.png", door="door2_01.png",
         windows=[("wlit", 0.14), ("wlit", 0.34), ("wlit", 0.66), ("wlit", 0.86)]),
    dict(name="base", width=240, roof="roof_12.png", wall="wall_24.png", door="door1_02.png",
         windows=[("wdark", 0.2), ("wdark", 0.8)]),
    dict(name="weapon", width=288, roof="roof_01.png", wall="wall_25.png", door="door2_01.png",
         windows=[("wlit", 0.2), ("wlit", 0.8)]),
    dict(name="black", width=288, roof="roof_05.png", wall="wall_18.png", door="door1_06.png",
         windows=[("wdark", 0.18), ("wdark", 0.82)]),
    # 民居 6 变体
    dict(name="house-a", width=192, roof="roof_00.png", wall="wall_00.png", door="door1_00.png",
         windows=[("wlit", 0.25), ("wlit", 0.75)]),
    dict(name="house-b", width=192, roof="roof_07.png", wall="wall_06.png", door="door1_01.png",
         windows=[("wlit", 0.25), ("wlit", 0.75)]),
    dict(name="house-c", width=192, roof="roof_12.png", wall="wall_13.png", door="door2_01.png",
         windows=[("wdark", 0.25), ("wdark", 0.75)]),
    dict(name="house-d", width=192, roof="roof_19.png", wall="wall_07.png", door="door1_03.png",
         windows=[("wsmall_dark", 0.25), ("wsmall_dark", 0.75)]),
    dict(name="house-e", width=192, roof="roof_22.png", wall="wall_32.png", door="door1_00.png",
         windows=[("wlit", 0.25), ("wlit", 0.75)]),
    dict(name="house-f", width=192, roof="roof_15.png", wall="wall_38.png", door="door2_01.png",
         windows=[("wdark", 0.25), ("wdark", 0.75)]),
]

thumbs = []
for spec in SPECS:
    im = compose(**spec)
    thumbs.append((spec["name"], im))

# 验收拼图
cw, ch, cols = 340, 250, 4
rows = (len(thumbs) + cols - 1) // cols
sheet = Image.new("RGB", (cols * cw, rows * ch), (58, 56, 52))
d = ImageDraw.Draw(sheet)
for i, (name, im) in enumerate(thumbs):
    x = (i % cols) * cw
    y = (i // cols) * ch
    sheet.paste(im, (x + (cw - im.width) // 2, y + 6), im)
    d.text((x + 8, y + ch - 24), name, fill=(230, 230, 230))
sheet.save(os.path.join(OUT, "_preview.png"))
print("done", len(thumbs))
