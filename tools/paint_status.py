# 怪物血条上方的状态小图标。只画战斗里会用到的几种，其余用加减号兜底。
from PIL import Image, ImageDraw

S = 16
OUT = r"d:\workspace\wuqi-pixel\godot\assets\fx"


def new():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def save(name, im):
    im.save(OUT + "\\status-%s.png" % name)


def strength():
    im = new()
    d = ImageDraw.Draw(im)
    d.polygon([(8, 1), (14, 8), (10, 8), (10, 14), (6, 14), (6, 8), (2, 8)], fill=(220, 64, 48, 255))
    save("strength", im)


def weak():
    im = new()
    d = ImageDraw.Draw(im)
    d.polygon([(8, 14), (14, 7), (10, 7), (10, 1), (6, 1), (6, 7), (2, 7)], fill=(120, 140, 170, 255))
    save("weak", im)


def vulnerable():
    im = new()
    d = ImageDraw.Draw(im)
    d.ellipse((1, 1, 14, 14), outline=(232, 140, 48, 255))
    d.line((4, 4, 11, 12), fill=(232, 90, 40, 255))
    d.line((11, 4, 5, 12), fill=(232, 90, 40, 255))
    save("vulnerable", im)


def stun():
    im = new()
    px = im.load()
    for x, y in ((8, 1), (8, 2), (8, 3), (6, 5), (10, 5), (7, 6), (8, 6), (9, 6), (5, 8), (11, 8), (8, 10), (8, 13)):
        px[x, y] = (255, 214, 64, 255)
    save("stun", im)


def poison():
    im = new()
    d = ImageDraw.Draw(im)
    d.ellipse((4, 2, 12, 10), fill=(64, 170, 48, 255))
    d.polygon([(8, 8), (5, 14), (11, 14)], fill=(48, 140, 40, 255))
    save("poison", im)


def burn():
    im = new()
    d = ImageDraw.Draw(im)
    d.polygon([(8, 1), (12, 7), (10, 7), (13, 14), (3, 14), (6, 7), (4, 7)], fill=(240, 120, 32, 255))
    d.polygon([(8, 6), (10, 10), (8, 13), (6, 10)], fill=(255, 214, 96, 255))
    save("burn", im)


def freeze():
    im = new()
    d = ImageDraw.Draw(im)
    d.line((8, 1, 8, 14), fill=(140, 220, 255, 255))
    d.line((1, 8, 14, 8), fill=(140, 220, 255, 255))
    d.line((3, 3, 12, 12), fill=(180, 236, 255, 255))
    d.line((12, 3, 3, 12), fill=(180, 236, 255, 255))
    save("freeze", im)


def mark(name, color):
    im = new()
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 14, 14), outline=color)
    if name == "buff":
        d.line((8, 4, 8, 11), fill=color)
        d.line((4, 8, 11, 8), fill=color)
    else:
        d.line((4, 8, 11, 8), fill=color)
    save(name, im)


strength()
weak()
vulnerable()
stun()
poison()
burn()
freeze()
mark("buff", (96, 200, 96, 255))
mark("debuff", (180, 96, 200, 255))
print("saved")
