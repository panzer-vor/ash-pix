import numpy as np
from PIL import Image

def cutout(src: str, dst: str) -> tuple:
    im = Image.open(src).convert('RGB')
    a = np.asarray(im).astype(np.float32)
    h, w = a.shape[:2]

    # 角落采样判定幕布颜色（绿幕或蓝幕）
    corners = np.concatenate([
        a[:24, :24].reshape(-1, 3), a[:24, -24:].reshape(-1, 3),
        a[-24:, :24].reshape(-1, 3), a[-24:, -24:].reshape(-1, 3),
    ]).mean(axis=0)
    R, G, B = a[..., 0], a[..., 1], a[..., 2]
    if corners[1] > max(corners[0], corners[2]) + 50:
        ch, oth, name = G, np.maximum(R, B), 'green'
    elif corners[2] > max(corners[0], corners[1]) + 50:
        ch, oth, name = B, np.maximum(R, G), 'blue'
    else:
        raise RuntimeError(f'{src}: 无法识别幕布颜色 {corners}')

    key = ch - oth
    t0, t1 = 20.0, 90.0
    bg = np.clip((key - t0) / (t1 - t0), 0, 1)
    alpha = 1.0 - bg

    # 去幕布溢色
    spill = (bg > 0.02) | (key > 8)
    idx = 1 if name == 'green' else 2
    a[..., idx] = np.where(spill, np.minimum(ch, oth + 12), ch)

    rgba = np.dstack([a.astype(np.uint8), (alpha * 255).astype(np.uint8)])
    out = Image.fromarray(rgba, 'RGBA')

    mask = alpha > 0.5
    ys, xs = np.where(mask)
    x0, x1 = max(0, xs.min() - 12), min(w, xs.max() + 13)
    y0, y1 = max(0, ys.min() - 12), min(h, ys.max() + 13)
    crop = out.crop((x0, y0, x1, y1))
    crop.save(dst)

    check = Image.new('RGBA', crop.size, (255, 255, 255, 255))
    check.alpha_composite(crop)
    check.convert('RGB').save(dst.replace('.png', '_white.png'))
    return name, crop.size

for i in range(1, 9):
    name, size = cutout(f'p{i}.jpg', f'portrait_{i:02d}.png')
    print(f'p{i}: {name} 幕 -> {size}')
