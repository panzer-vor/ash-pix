from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
import numpy as np
import json

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "sources" / "Winlu Fantasy Overworld" / "tilesets"
OUT = ROOT / "tools" / "overworld-catalog"
OUT.mkdir(parents=True, exist_ok=True)


def extract_objects(image):
    rgba = np.array(image.convert("RGBA"))
    alpha = rgba[:, :, 3] > 12
    joined = ndimage.binary_dilation(alpha, iterations=2)
    labels, _ = ndimage.label(joined)
    objects = []
    for index, slices in enumerate(ndimage.find_objects(labels), start=1):
        if slices is None:
            continue
        ys, xs = slices
        component = labels[slices] == index
        local_alpha = alpha[slices] & component
        if not local_alpha.any():
            # 膨胀后相邻件可能覆盖原透明像素，退回整个包围盒的非透明区。
            local_alpha = alpha[slices]
        yy, xx = np.where(local_alpha)
        if len(xx) < 24:
            continue
        x0 = xs.start + int(xx.min())
        x1 = xs.start + int(xx.max()) + 1
        y0 = ys.start + int(yy.min())
        y1 = ys.start + int(yy.max()) + 1
        pad = 2
        x0 = max(0, x0-pad); y0 = max(0, y0-pad)
        x1 = min(image.width, x1+pad); y1 = min(image.height, y1+pad)
        w, h = x1-x0, y1-y0
        if w < 6 or h < 6 or w > 500 or h > 500:
            continue
        objects.append({"box": [x0,y0,x1,y1], "w": w, "h": h, "pixels": int(len(xx))})
    objects.sort(key=lambda o: (o["box"][1]//12, o["box"][0], o["box"][1]))
    for i, obj in enumerate(objects):
        obj["id"] = i
    return objects


def catalog(name):
    image = Image.open(SRC / name).convert("RGBA")
    objects = extract_objects(image)
    (OUT / f"{Path(name).stem}.json").write_text(json.dumps(objects, indent=2), encoding="utf-8")
    cols = 8
    cw, ch = 130, 132
    rows = (len(objects)+cols-1)//cols
    sheet = Image.new("RGB", (cols*cw, rows*ch), "#25333a")
    draw = ImageDraw.Draw(sheet)
    f = ImageFont.load_default()
    for obj in objects:
        x0,y0,x1,y1 = obj["box"]
        sprite = image.crop((x0,y0,x1,y1))
        scale = min(112/sprite.width, 98/sprite.height, 3.0)
        size = (max(1,round(sprite.width*scale)),max(1,round(sprite.height*scale)))
        sprite = sprite.resize(size, Image.Resampling.NEAREST)
        col,row = obj["id"]%cols,obj["id"]//cols
        ox,oy = col*cw,row*ch
        px = ox+(cw-sprite.width)//2
        py = oy+4+(100-sprite.height)//2
        sheet.paste(sprite,(px,py),sprite)
        draw.text((ox+5,oy+108),f'{obj["id"]}: {obj["w"]}x{obj["h"]} @{x0},{y0}',font=f,fill="#e9e4ce")
    sheet.save(OUT / f"{Path(name).stem}.png")
    print(name, len(objects), OUT / f"{Path(name).stem}.png")


for filename in ["Fantasy_World_Buildings.png","Fantasy_World_vegetation.png","Fantasy_World_Mountains.png"]:
    catalog(filename)
