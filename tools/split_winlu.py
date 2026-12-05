# 把 Winlu A3(屋顶)/A4(墙面) 图集按透明区分割成独立块，编目录供拼房子用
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


def split_sheet(path, prefix, min_w=40, min_h=40):
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im)[:, :, 3] > 8
    cols = a.any(axis=0)
    rows = a.any(axis=1)
    xs = segments(cols)
    ys = segments(rows)
    print(prefix, "x-blocks:", len(xs), "y-blocks:", len(ys))
    n = 0
    blocks = []
    for y0, y1 in ys:
        for x0, x1 in xs:
            if x1 - x0 < min_w or y1 - y0 < min_h:
                continue
            crop = im.crop((x0, y0, x1, y1))
            name = f"{prefix}_{n:02d}.png"
            crop.save(os.path.join(OUT, name))
            blocks.append((name, crop.size, (x0, y0, x1, y1)))
            n += 1
    return blocks


b3 = split_sheet(os.path.join(BASE, "A3 - Walls And Floors.png"), "roof")
b4 = split_sheet(os.path.join(BASE, "A4 - Walls.png"), "wall")

# 目录拼图：每块缩放到 96 高，标注编号
for tag, blocks in [("roof", b3), ("wall", b4)]:
    thumbs = []
    for name, size, _ in blocks:
        im = Image.open(os.path.join(OUT, name))
        h = 96
        w = max(1, round(im.width * h / im.height))
        im = im.resize((w, h), Image.NEAREST)
        thumbs.append((name, im))
    cols = 6
    rows = (len(thumbs) + cols - 1) // cols
    cw = 200
    ch = 130
    sheet = Image.new("RGB", (cols * cw, rows * ch), (50, 50, 56))
    d = ImageDraw.Draw(sheet)
    for i, (name, im) in enumerate(thumbs):
        x = (i % cols) * cw
        y = (i // cols) * ch
        sheet.paste(im, (x + (cw - im.width) // 2, y + 4), im)
        d.text((x + 6, y + 106), name, fill=(230, 230, 230))
    sheet.save(os.path.join(OUT, f"_catalog_{tag}.png"))
    print("catalog", tag, len(thumbs))
