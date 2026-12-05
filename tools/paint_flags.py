# 城旁边的国家标志。圆徽，没有旗杆。平滑绘制，不是像素。
# 魔族直接用已经画好的徽记。
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SS = 3
S = 160
OUT = Path(__file__).resolve().parents[1] / "godot" / "assets" / "maps" / "flags"
SEAL = Path(__file__).resolve().parents[1] / "godot" / "assets" / "maps" / "demon_seal.png"


def blank():
    return Image.new("RGBA", (S * SS, S * SS), (0, 0, 0, 0))


def disc(fill, rim):
    im = blank()
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse((30 * SS, 38 * SS, 138 * SS, 146 * SS), fill=(0, 0, 0, 88))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=4 * SS))
    im.alpha_composite(shadow)
    d = ImageDraw.Draw(im)
    d.ellipse((16 * SS, 12 * SS, 144 * SS, 140 * SS), fill=rim + (255,))
    d.ellipse((26 * SS, 22 * SS, 134 * SS, 130 * SS), fill=fill + (255,))
    gloss = Image.new("RGBA", im.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(gloss)
    gd.ellipse((36 * SS, 28 * SS, 118 * SS, 78 * SS), fill=(255, 255, 255, 28))
    gloss = gloss.filter(ImageFilter.GaussianBlur(radius=3 * SS))
    im.alpha_composite(gloss)
    return im, ImageDraw.Draw(im)


def finish(im):
    return im.resize((S, S), Image.Resampling.LANCZOS)


def save_mark(name, im):
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / name
    finish(im).save(path)
    print(path.name)


def nova():
    im, d = disc((186, 206, 214), (92, 108, 118))
    peaks = [(46, 102, 74, 52), (72, 102, 100, 44), (98, 102, 122, 58)]
    for x0, y0, x1, peak_y in peaks:
        mid = (x0 + x1) // 2
        d.polygon(
            [(x0 * SS, y0 * SS), (mid * SS, peak_y * SS), (x1 * SS, y0 * SS)],
            fill=(246, 250, 252, 255),
        )
        shade_x = (mid + x1) // 2
        shade_y = (peak_y + y0) // 2
        d.polygon(
            [(mid * SS, peak_y * SS), (shade_x * SS, shade_y * SS), (x1 * SS, y0 * SS)],
            fill=(176, 198, 208, 255),
        )
    save_mark("nova.png", im)


def valen():
    im, d = disc((92, 108, 74), (58, 64, 46))
    x, y = 52 * SS, 40 * SS
    d.rounded_rectangle((x, y + 18 * SS, x + 56 * SS, y + 62 * SS), radius=2 * SS, fill=(176, 164, 140, 255))
    d.rectangle((x, y + 18 * SS, x + 56 * SS, y + 28 * SS), fill=(96, 80, 60, 255))
    for i in range(3):
        d.rectangle((x + 6 * SS + i * 16 * SS, y + 6 * SS, x + 16 * SS + i * 16 * SS, y + 20 * SS), fill=(150, 138, 114, 255))
    d.rectangle((x + 20 * SS, y + 40 * SS, x + 36 * SS, y + 62 * SS), fill=(54, 42, 32, 255))
    save_mark("valen.png", im)


def skade():
    im, d = disc((42, 38, 36), (24, 22, 20))
    glow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for ox in (52, 74, 96):
        gd.rectangle((ox * SS, 48 * SS, (ox + 12) * SS, 108 * SS), fill=(78, 72, 66, 255))
        gd.ellipse(((ox - 2) * SS, 36 * SS, (ox + 14) * SS, 54 * SS), fill=(220, 120, 42, 235))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=SS))
    im.alpha_composite(glow)
    save_mark("skade.png", im)


def silver():
    im, d = disc((150, 172, 180), (78, 98, 108))
    d.polygon(
        [(58 * SS, 100 * SS), (108 * SS, 100 * SS), (100 * SS, 112 * SS), (66 * SS, 112 * SS)],
        fill=(236, 240, 242, 255),
    )
    d.polygon(
        [(72 * SS, 100 * SS), (86 * SS, 46 * SS), (96 * SS, 100 * SS)],
        fill=(248, 250, 252, 255),
    )
    d.line((86 * SS, 46 * SS, 86 * SS, 100 * SS), fill=(70, 86, 96, 255), width=2 * SS)
    save_mark("silver.png", im)


def wa():
    im, d = disc((232, 224, 206), (120, 96, 72))
    eaves = [(42, 96, 118, 108), (52, 76, 108, 90), (64, 58, 96, 72)]
    for x0, y0, x1, y1 in eaves:
        mid = (x0 + x1) // 2
        d.polygon(
            [(x0 * SS, y1 * SS), (mid * SS, y0 * SS), (x1 * SS, y1 * SS)],
            fill=(28, 26, 28, 255),
        )
        d.rectangle((x0 * SS, y1 * SS, x1 * SS, (y1 + 4) * SS), fill=(28, 26, 28, 255))
    d.rectangle((74 * SS, 108 * SS, 86 * SS, 116 * SS), fill=(36, 32, 32, 255))
    save_mark("wa.png", im)


def loran():
    im, d = disc((214, 186, 132), (120, 88, 48))
    cx, cy = 80 * SS, 52 * SS
    d.ellipse((cx - 16 * SS, cy - 16 * SS, cx + 16 * SS, cy + 16 * SS), fill=(214, 160, 64, 255))
    d.ellipse((cx - 8 * SS, cy - 8 * SS, cx + 8 * SS, cy + 8 * SS), fill=(248, 228, 176, 255))
    d.arc((52 * SS, 72 * SS, 108 * SS, 118 * SS), 200, 340, fill=(92, 62, 34, 255), width=4 * SS)
    d.rectangle((76 * SS, 88 * SS, 84 * SS, 112 * SS), fill=(92, 62, 34, 255))
    save_mark("loran.png", im)


def coalition():
    im, d = disc((138, 36, 32), (78, 22, 20))
    d.polygon(
        [
            (74 * SS, 36 * SS),
            (86 * SS, 36 * SS),
            (86 * SS, 58 * SS),
            (108 * SS, 58 * SS),
            (108 * SS, 70 * SS),
            (86 * SS, 70 * SS),
            (86 * SS, 108 * SS),
            (74 * SS, 108 * SS),
            (74 * SS, 70 * SS),
            (52 * SS, 70 * SS),
            (52 * SS, 58 * SS),
            (74 * SS, 58 * SS),
        ],
        fill=(228, 196, 122, 255),
    )
    save_mark("coalition.png", im)


def demon():
    im = blank()
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse((28 * SS, 36 * SS, 136 * SS, 144 * SS), fill=(0, 0, 0, 100))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=4 * SS))
    im.alpha_composite(shadow)
    seal = Image.open(SEAL).convert("RGBA").crop(Image.open(SEAL).convert("RGBA").getbbox())
    side = 118 * SS
    seal = seal.resize((side, side), Image.Resampling.LANCZOS)
    im.alpha_composite(seal, ((S * SS - side) // 2, 14 * SS))
    save_mark("demon.png", im)


if __name__ == "__main__":
    nova()
    valen()
    skade()
    silver()
    wa()
    loran()
    coalition()
    demon()
