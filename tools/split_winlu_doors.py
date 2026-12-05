# 从 Winlu B 图集提取门窗小件，从门角色表提取关门帧
from PIL import Image, ImageDraw
import numpy as np
import os

BASE = r"D:\workspace\wuqi-pixel\sources\Fantasy Exterior - Other Engines"
OUT = r"D:\workspace\wuqi-pixel\tools\winlu_blocks"
os.makedirs(OUT, exist_ok=True)


def segments(mask):
    segs = []
    start = None
    for i, v in enumerate(mask):
        if v and start is None:
            start = i
        elif not v and start is not None:
            segs.append((start, i))
            start = None
    if start is not None:
        segs.append((start, len(mask)))
    return segs


# B 图集左上 7 列 x 7 行是窗户区
im = Image.open(os.path.join(BASE, "Fantasy_Outside_B.png")).convert("RGBA")
region = im.crop((0, 0, 336, 336))
a = np.asarray(region)[:, :, 3] > 8
xs = segments(a.any(axis=0))
ys = segments(a.any(axis=1))
n = 0
thumbs = []
for y0, y1 in ys:
    for x0, x1 in xs:
        if x1 - x0 < 12 or y1 - y0 < 12:
            continue
        crop = region.crop((x0, y0, x1, y1))
        name = f"win_{n:02d}.png"
        crop.save(os.path.join(OUT, name))
        thumbs.append((name, crop))
        n += 1
cols = 8
cw, ch = 110, 130
rows = (len(thumbs) + cols - 1) // cols
sheet = Image.new("RGB", (cols * cw, rows * ch), (50, 50, 56))
d = ImageDraw.Draw(sheet)
for i, (name, crop) in enumerate(thumbs):
    t = crop.copy()
    t.thumbnail((96, 96), Image.NEAREST)
    x = (i % cols) * cw
    y = (i // cols) * ch
    sheet.paste(t, (x + (cw - t.width) // 2, y + 4), t)
    d.text((x + 4, y + 108), name, fill=(230, 230, 230))
sheet.save(os.path.join(OUT, "_catalog_win.png"))
print("windows", len(thumbs))

# 门：角色表 4x2 个门，每个门 144x192（3x4 格），关门帧 = 每门第一行中间格
for sheetname, prefix in [("Objects/!Fantasy_door1.png", "door1"), ("Objects/!Fantasy_door2.png", "door2")]:
    im = Image.open(os.path.join(BASE, sheetname)).convert("RGBA")
    thumbs = []
    n = 0
    for by in range(2):
        for bx in range(4):
            ox = bx * 144
            oy = by * 384
            # 关门帧：该门第一行（向下）中间列
            door = im.crop((ox + 48, oy, ox + 96, oy + 48))
            if np.asarray(door)[:, :, 3].max() < 8:
                continue
            name = f"{prefix}_{n:02d}.png"
            door.save(os.path.join(OUT, name))
            thumbs.append((name, door))
            n += 1
    cols = 8
    rows = (len(thumbs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw, max(rows, 1) * ch), (50, 50, 56))
    d = ImageDraw.Draw(sheet)
    for i, (name, crop) in enumerate(thumbs):
        x = (i % cols) * cw
        y = (i // cols) * ch
        sheet.paste(crop, (x + (cw - 48) // 2, y + 4), crop)
        d.text((x + 4, y + 108), name, fill=(230, 230, 230))
    sheet.save(os.path.join(OUT, f"_catalog_{prefix}.png"))
    print(prefix, len(thumbs))
