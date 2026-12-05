import numpy as np
from PIL import Image

im = Image.open('tools/portraits/source.jpg').convert('RGB')
a = np.asarray(im).astype(np.float32)
R, G, B = a[..., 0], a[..., 1], a[..., 2]

# 绿幕键: G 相对 R/B 的超出量
key = G - np.maximum(R, B)
t0, t1 = 20.0, 90.0
bg = np.clip((key - t0) / (t1 - t0), 0, 1)
alpha = 1.0 - bg

# 去绿边: 半透明及含绿区域压掉溢出绿
spill = (bg > 0.02) | (key > 8)
a[..., 1] = np.where(spill, np.minimum(G, np.maximum(R, B) + 12), G)

rgba = np.dstack([a.astype(np.uint8), (alpha * 255).astype(np.uint8)])
out = Image.fromarray(rgba, 'RGBA')

# 裁到内容 bbox + 12px 边距
mask = alpha > 0.5
ys, xs = np.where(mask)
x0, x1 = max(0, xs.min() - 12), min(im.width, xs.max() + 13)
y0, y1 = max(0, ys.min() - 12), min(im.height, ys.max() + 13)
crop = out.crop((x0, y0, x1, y1))
crop.save('tools/portraits/portrait.png')
print('原图:', im.size, '抠出:', crop.size)

# 白底合成自检
check = Image.new('RGBA', crop.size, (255, 255, 255, 255))
check.alpha_composite(crop)
check.convert('RGB').save('tools/portraits/portrait_white.png')
print('done')
