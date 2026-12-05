# 从 Winlu 图集裁出城市道具，输出到 godot/assets/city/winlu/
from PIL import Image, ImageDraw
import numpy as np
import os

BASE = r"D:\workspace\wuqi-pixel\sources\Fantasy Exterior - Other Engines"
BLOCKS = r"D:\workspace\wuqi-pixel\tools\winlu_blocks"
OUT = r"D:\workspace\wuqi-pixel\godot\assets\city\winlu"
os.makedirs(OUT, exist_ok=True)


def trim(im):
    a = np.asarray(im)[:, :, 3]
    yy, xx = np.where(a > 8)
    if len(xx) == 0:
        return im
    return im.crop((xx.min(), yy.min(), xx.max() + 1, yy.max() + 1))


def save(im, name):
    im = trim(im)
    im.save(os.path.join(OUT, name + ".png"))
    print(name, im.size)


c = Image.open(os.path.join(BASE, "Fantasy_Outside_C.png")).convert("RGBA")
b = Image.open(os.path.join(BASE, "Fantasy_Outside_D.png")).convert("RGBA")
r = Image.open(os.path.join(BASE, "Fantasy_Roofs.png")).convert("RGBA")

# 水井：C 图集带顶棚石井（区域试裁后看效果）
save(c.crop((384, 276, 446, 402)), "well")
# 道具直接用切好的单件
for src, dst in [
    ("prop_53.png", "barrel"),
    ("prop_44.png", "barrel-water"),
    ("prop_28.png", "crate"),
    ("prop_36.png", "crates"),
    ("prop_55.png", "hay"),
    ("prop_56.png", "sacks"),
    ("prop_64.png", "sign"),
    ("prop_72.png", "laundry"),
    ("prop_42.png", "weapon-rack"),
    ("prop_50.png", "target"),
    ("lamp_00.png", "lamp"),
]:
    save(Image.open(os.path.join(BLOCKS, src)).convert("RGBA"), dst)

# 树：D 图集左上阔叶树 + 屋顶图集左侧枯树
save(b.crop((0, 0, 124, 184)), "tree")
save(r.crop((0, 40, 110, 220)), "deadtree")

# 验收拼图
names = ["well", "barrel", "barrel-water", "crate", "crates", "hay", "sacks", "sign",
         "laundry", "weapon-rack", "target", "lamp", "tree", "deadtree"]
cw, ch, cols = 180, 240, 7
rows = (len(names) + cols - 1) // cols
sheet = Image.new("RGB", (cols * cw, rows * ch), (58, 56, 52))
d = ImageDraw.Draw(sheet)
for i, name in enumerate(names):
    im = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
    t = im.copy()
    t.thumbnail((cw - 12, ch - 34), Image.NEAREST)
    x = (i % cols) * cw
    y = (i // cols) * ch
    sheet.paste(t, (x + (cw - t.width) // 2, y + 4), t)
    d.text((x + 6, y + ch - 24), name, fill=(230, 230, 230))
sheet.save(os.path.join(OUT, "_props_preview.png"))
