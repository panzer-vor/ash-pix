# 切割「远古森林」素材包：
#   MainLev.png    → 石崖面 / 草唇条 / 水面块（供地形烘焙器拼接）
#   Decorative.png → 连通域抠出单件道具（树/桩/倒木/灌木/蕨/花/蘑菇）
#   anim/*.png     → 古树静帧（tree/old_tree/big_tree 各取第 0 帧）
# 输出到 godot/assets/forest/ancient/，并生成 _ancient_sheet.png 核对。
import os
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = r"D:\workspace\wuqi-pixel\sources\远古森林\_PNG"
OUT = r"D:\workspace\wuqi-pixel\godot\assets\forest\ancient"
SHEET = r"D:\workspace\wuqi-pixel\tools\_ancient_sheet.png"
os.makedirs(OUT, exist_ok=True)


def save(im, name):
    im.save(os.path.join(OUT, name))
    return name


# ---------- 1. MainLev：崖面 / 草唇 / 水 ----------
ml = Image.open(os.path.join(SRC, "MainLev.png")).convert("RGBA")
# 首块（0,0）-(155,222)：草顶 y<134，石面 y 138..214
save(ml.crop((6, 126, 150, 142)), "cliff-lip.png")       # 草→石过渡条（草垂在石上）
face = ml.crop((6, 140, 150, 214))
save(face, "cliff-face.png")                              # 石崖面主条
# 切三段变体，拼崖时随机用，减少重复感
for i, (x0, x1) in enumerate([(6, 54), (54, 102), (102, 150)]):
    save(ml.crop((x0, 140, x1, 214)), f"cliff-face-{i}.png")
# 石面下沿深色收边（崖底），取自第二块底部的黑影带
save(ml.crop((330, 330, 470, 420)), "cliff-base-shadow.png")
# 水面：右下带石岸水池（960,890)-(1130,1060)，取内部净水 + 岸圈
water_pool = ml.crop((960, 890, 1130, 1060))
save(water_pool, "water-pool.png")                        # 整块参考
save(ml.crop((1000, 965, 1090, 1035)), "water-tile.png")  # 净水面

# ---------- 2. anim 古树静帧 ----------
anim = os.path.join(SRC, "anim")
frames = {
    "tree1.png": (160, 256), "tree2.png": (160, 288), "tree3.png": (160, 224),
    "old_tree1.png": (160, 256), "old_tree2.png": (160, 288), "old_tree3.png": (160, 224),
    "big_tree.png": (352, 416),
}
for f, (w, h) in frames.items():
    im = Image.open(os.path.join(anim, f)).convert("RGBA")
    name = f.replace("_", "-").replace(".png", "") + ".png"
    save(im.crop((0, 0, w, h)), name)

# ---------- 3. Decorative 连通域抠件 ----------
dec = Image.open(os.path.join(SRC, "Decorative.png")).convert("RGBA")
a = np.array(dec)
mask = (a[:, :, 3] > 40).astype(np.int32)
# 结构闭运算，把同一棵树的碎枝连起来
mask = ndimage.binary_closing(mask, structure=np.ones((5, 5)), iterations=2)
lab, n = ndimage.label(mask, structure=np.ones((3, 3)))
print("components:", n)

items = []
for i in range(1, n + 1):
    ys, xs = np.where(lab == i)
    if len(xs) < 90:
        continue
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    w, h = x1 - x0, y1 - y0
    if w < 8 or h < 8:
        continue
    items.append((x0, y0, x1, y1))

items.sort(key=lambda b: (b[1] // 120, b[0]))  # 按行分组再按 x 排
print("kept:", len(items))

thumbs = []
for idx, (x0, y0, x1, y1) in enumerate(items):
    pad = 2
    crop = dec.crop((max(0, x0 - pad), max(0, y0 - pad), min(dec.width, x1 + pad), min(dec.height, y1 + pad)))
    name = f"prop-{idx:03d}.png"
    save(crop, name)
    thumbs.append((name, crop.copy(), (x0, y0, x1, y1)))

# ---------- 4. 核对表 ----------
from PIL import ImageDraw
cols = 10
cw, chh = 120, 120
rows = (len(thumbs) + cols - 1) // cols
sheet = Image.new("RGBA", (cols * cw, rows * (chh + 14)), (36, 36, 40, 255))
draw = ImageDraw.Draw(sheet)
for i, (name, im, box) in enumerate(thumbs):
    cx, cy = (i % cols) * cw, (i // cols) * (chh + 14)
    t = im.copy()
    t.thumbnail((cw - 8, chh - 8), Image.LANCZOS)
    sheet.paste(t, (cx + (cw - t.width) // 2, cy + (chh - t.height) // 2), t)
    draw.text((cx + 4, cy + chh), f"{i:03d} {box[2]-box[0]}x{box[3]-box[1]}", fill=(230, 230, 230, 255))
sheet.save(SHEET)
print("sheet:", SHEET, "items:", len(thumbs))
