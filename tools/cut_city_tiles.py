# 从 AE 城市模块包里切出洛城用的 2D 贴图，压到 64px 像素密度并统一调色
from PIL import Image
import numpy as np
import os

SRC = r"D:\workspace\wuqi-pixel\sources\图片\Environment\Modular\EnvMdr_City_A\Texture"
OUT = r"D:\workspace\wuqi-pixel\godot\assets\city"
os.makedirs(OUT, exist_ok=True)

# (源文件, 输出, 亮度增益, 暖色 RGB 权重)
JOBS = [
    ("EnvMdrTX_City_A_Grd_A_cl.png", "stone-street.png", 1.24, (1.08, 1.00, 0.88)),
    ("EnvMdrTX_City_A_Grd_C_cl.png", "stone-plaza.png", 0.78, (1.05, 1.00, 0.92)),
    ("EnvMdrTX_City_A_Grd_A_Dirty_cl.png", "stone-yard.png", 1.14, (1.09, 1.00, 0.88)),
    ("EnvMdrTX_City_A_Grd_A_Dirty_Dark_cl.png", "stone-alley.png", 0.82, (1.02, 1.00, 0.96)),
    ("EnvMdrTX_City_A_Wall_A_cl.png", "wall-brick.png", 0.92, (1.05, 1.00, 0.92)),
]

for name, out, gain, warm in JOBS:
    im = Image.open(os.path.join(SRC, name)).convert("RGB").resize((64, 64), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    for c in range(3):
        a[:, :, c] *= gain * warm[c]
    a = np.clip(a, 0, 255).astype(np.uint8)
    Image.fromarray(a).save(os.path.join(OUT, out))
    print(out)
