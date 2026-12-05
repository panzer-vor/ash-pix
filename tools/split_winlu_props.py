# C 图集用连通域切道具；路灯按 48 列切
from PIL import Image, ImageDraw
import numpy as np
import os
from collections import deque

BASE = r"D:\workspace\wuqi-pixel\sources\Fantasy Exterior - Other Engines"
OUT = r"D:\workspace\wuqi-pixel\tools\winlu_blocks"


def catalog(thumbs, name, cw=130, ch=150, cols=8):
    rows = (len(thumbs) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cw, max(rows, 1) * ch), (50, 50, 56))
    d = ImageDraw.Draw(sheet)
    for i, (label, crop) in enumerate(thumbs):
        t = crop.copy()
        t.thumbnail((cw - 8, ch - 30), Image.NEAREST)
        x = (i % cols) * cw
        y = (i // cols) * ch
        sheet.paste(t, (x + (cw - t.width) // 2, y + 4), t)
        d.text((x + 4, y + ch - 20), label, fill=(230, 230, 230))
    sheet.save(os.path.join(OUT, name))


def components(mask):
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    boxes = []
    for y in range(h):
        for x in range(w):
            if not mask[y, x] or seen[y, x]:
                continue
            q = deque([(y, x)])
            seen[y, x] = True
            minx = maxx = x
            miny = maxy = y
            count = 0
            while q:
                cy, cx = q.popleft()
                count += 1
                minx = min(minx, cx)
                maxx = max(maxx, cx)
                miny = min(miny, cy)
                maxy = max(maxy, cy)
                for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
            if count >= 12:
                boxes.append((minx, miny, maxx + 1, maxy + 1, count))
    return boxes


im = Image.open(os.path.join(BASE, "Fantasy_Outside_C.png")).convert("RGBA")
a = (np.asarray(im)[:, :, 3] > 8).astype(np.uint8)
small = a[::3, ::3]  # 1/3 尺寸做连通域，加速
boxes = components(small.astype(bool))
boxes.sort(key=lambda b: (b[1] // 8, b[0]))
thumbs = []
n = 0
for x0, y0, x1, y1, _ in boxes:
    X0, Y0, X1, Y1 = x0 * 3, y0 * 3, min(x1 * 3 + 3, 768), min(y1 * 3 + 3, 768)
    if X1 - X0 < 12 or Y1 - Y0 < 12:
        continue
    crop = im.crop((X0, Y0, X1, Y1))
    name = f"prop_{n:02d}.png"
    crop.save(os.path.join(OUT, name))
    thumbs.append((name, crop))
    n += 1
catalog(thumbs, "_catalog_prop.png")
print("props", len(thumbs))

im = Image.open(os.path.join(BASE, "Objects/!lamp.png")).convert("RGBA")
thumbs = []
for i in range(12):
    block = im.crop((i * 48, 0, (i + 1) * 48, 192))
    ba = np.asarray(block)[:, :, 3]
    yy, xx = np.where(ba > 8)
    if len(xx) < 20:
        continue
    crop = block.crop((xx.min(), yy.min(), xx.max() + 1, yy.max() + 1))
    name = f"lamp_{i:02d}.png"
    crop.save(os.path.join(OUT, name))
    thumbs.append((name, crop))
catalog(thumbs, "_catalog_lamp.png")
print("lamps", len(thumbs))
