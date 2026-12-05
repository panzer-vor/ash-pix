from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps
from scipy import ndimage
import numpy as np
import json
import math
import random

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "sources" / "Winlu Fantasy Overworld"
TILES = SRC / "tilesets"
CHARS = SRC / "characters"
CATALOG = ROOT / "tools" / "overworld-catalog"
OUT = ROOT / "godot" / "assets" / "maps"
MARKERS = OUT / "markers_winlu"
MARKERS.mkdir(parents=True, exist_ok=True)
W = H = 1024
random.seed(20261120)
RNG = np.random.default_rng(20261120)
FONT = ROOT / "tools" / ".cache" / "msyh.ttc"

A1 = Image.open(TILES / "Fantasy_World_A1.png").convert("RGBA")
A2 = Image.open(TILES / "Fantasy_World_A2.png").convert("RGBA")
BUILDINGS = Image.open(TILES / "Fantasy_World_Buildings.png").convert("RGBA")
VEGETATION = Image.open(TILES / "Fantasy_World_vegetation.png").convert("RGBA")
MOUNTAIN_SHEET = Image.open(TILES / "Fantasy_World_Mountains.png").convert("RGBA")
CATALOGS = {}
for sheet in ["Fantasy_World_Buildings", "Fantasy_World_vegetation", "Fantasy_World_Mountains"]:
    CATALOGS[sheet] = json.loads((CATALOG / f"{sheet}.json").read_text(encoding="utf-8"))


def font(size):
    return ImageFont.truetype(str(FONT), size)


def trim(im):
    box = im.getchannel("A").getbbox()
    return im.crop(box) if box else im


def cell(sheet, col, row):
    cw, ch = sheet.width // 3, sheet.height // 4
    return trim(sheet.crop((col * cw, row * ch, (col + 1) * cw, (row + 1) * ch)))


def obj(sheet_name, sheet, index):
    return trim(sheet.crop(tuple(CATALOGS[sheet_name][index]["box"])))


def scaled(im, width=None, height=None):
    if width is None and height is None:
        return im
    if width is None:
        width = max(1, round(im.width * height / im.height))
    if height is None:
        height = max(1, round(im.height * width / im.width))
    return im.resize((int(width), int(height)), Image.Resampling.NEAREST)


def tinted(im, color, amount):
    out = im.convert("RGBA")
    rgb = Image.blend(out.convert("RGB"), Image.new("RGB", out.size, color), amount)
    rgb.putalpha(out.getchannel("A"))
    return rgb


def tile_texture(im, box=None, tint=None, strength=0.18):
    tile = im.crop(box).convert("RGB") if box else im.convert("RGB")
    out = Image.new("RGB", (W, H))
    for y in range(0, H, tile.height):
        for x in range(0, W, tile.width):
            out.paste(tile, (x, y))
    if tint:
        out = Image.blend(out, Image.new("RGB", (W, H), tint), strength)
    return out


def organic_polygon(points, seed, blur=2.0, noise_amount=18):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon(points, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(blur))
    rng = np.random.default_rng(seed)
    noise = Image.fromarray(rng.integers(0, 256, (64, 64), dtype=np.uint8)).resize((W, H), Image.Resampling.BICUBIC)
    arr = np.asarray(m).astype(np.float32)
    n = np.asarray(noise).astype(np.float32) - 128
    return (arr + n * noise_amount / 128) > 128


def catmull(points, steps=12):
    pts = [np.array(p, dtype=float) for p in points]
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[max(0, i - 1)]
        p1 = pts[i]
        p2 = pts[i + 1]
        p3 = pts[min(len(pts) - 1, i + 2)]
        for j in range(steps):
            t = j / steps
            q = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t)
            out.append((int(q[0]), int(q[1])))
    out.append(tuple(points[-1]))
    return out


def line_mask(points, width, smooth=True):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).line(catmull(points) if smooth else points, fill=255, width=width, joint="curve")
    return np.asarray(m) > 0


def paste_texture(base, texture, mask, feather=0):
    if feather:
        alpha = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(feather))
    else:
        alpha = Image.fromarray((mask * 255).astype(np.uint8))
    base.paste(texture, (0, 0), alpha)


def label(draw, xy, value, size=10, fill="#eee8d4", box=False, anchor="mm"):
    f = font(size)
    if box:
        b = draw.textbbox(xy, value, font=f, anchor=anchor, stroke_width=1)
        draw.rounded_rectangle((b[0] - 4, b[1] - 2, b[2] + 4, b[3] + 3), radius=2, fill="#17282bdc")
    draw.text(xy, value, font=f, fill=fill, anchor=anchor, stroke_width=1, stroke_fill="#17272a")


# 角色表中的独立物件。
village = cell(Image.open(CHARS / "!$Overworld_Village1.png").convert("RGBA"), 0, 0)
village_autumn = cell(Image.open(CHARS / "!$Overworld_Village1.png").convert("RGBA"), 1, 2)
village_snow = cell(Image.open(CHARS / "!$Overworld_Village1.png").convert("RGBA"), 0, 1)
port = cell(Image.open(CHARS / "!$Overworld_village_sea.png").convert("RGBA"), 0, 0)
castle = cell(Image.open(CHARS / "!$Overworld_Castle1.png").convert("RGBA"), 0, 0)
castle_ruin = cell(Image.open(CHARS / "!$Overworld_Castle1.png").convert("RGBA"), 1, 2)
castle_dark = cell(Image.open(CHARS / "!$Overworld_Castle2.png").convert("RGBA"), 0, 0)
castle_snow = cell(Image.open(CHARS / "!$Overworld_Castle_Mountain.png").convert("RGBA"), 0, 3)
castle_magic = cell(Image.open(CHARS / "!$Overworld_Castle_magic.png").convert("RGBA"), 0, 0)
worldtree = cell(Image.open(CHARS / "!$Overworld_Worldtree.png").convert("RGBA"), 0, 0)
pink_tree = cell(Image.open(CHARS / "!$Overworld_BigTree.png").convert("RGBA"), 1, 0)
dragon = cell(Image.open(CHARS / "!$fantasy_vehicle_dragon.png").convert("RGBA"), 0, 0)
volcano = cell(Image.open(CHARS / "!$Overworld_Mountain1.png").convert("RGBA"), 1, 0)
giant_statue = cell(Image.open(CHARS / "!$Overworld_Mountain1.png").convert("RGBA"), 1, 3)
mountain_large = cell(Image.open(CHARS / "!$Overworld_Mountain2.png").convert("RGBA"), 0, 0)
mountain_snow_large = cell(Image.open(CHARS / "!$Overworld_Mountain2.png").convert("RGBA"), 0, 1)
cathedral = trim(BUILDINGS.crop((340, 118, 404, 228)))
japanese = obj("Fantasy_World_Buildings", BUILDINGS, 81)
dark_tower = trim(BUILDINGS.crop((288, 528, 336, 760)))
vehicles = Image.open(CHARS / "Fantasy_Vehicle.png").convert("RGBA")
ship = trim(vehicles.crop((144, 48, 192, 96)))

# 素材原色地表。
water_tex = tile_texture(A1, (24, 72, 72, 120), "#2c7182", 0.12)
shallow_tex = tile_texture(A1, (408, 72, 456, 120), "#55a5a7", 0.10)
grass_tex = tile_texture(A2, (24, 72, 72, 120), "#75a06a", 0.08)
red_grass_tex = tile_texture(A2, (216, 72, 264, 120), "#a56d58", 0.08)
dark_grass_tex = tile_texture(A2, (216, 216, 264, 264), "#355d4a", 0.16)
sand_tex = tile_texture(A2, (24, 216, 72, 264), "#c4ae82", 0.08)
dirt_tex = tile_texture(A2, (24, 216, 72, 264), "#9f8b66", 0.30)
highland_tex = tile_texture(A2, (120, 360, 168, 408), "#6e6d61", 0.20)
black_sand_tex = tile_texture(A2, (312, 504, 360, 552), "#45484b", 0.20)
snow_tex = tile_texture(A2, (24, 504, 72, 552))
wetland_tex = tile_texture(A2, (216, 360, 264, 408), "#426b59", 0.20)
south_tex = tile_texture(A2, (24, 72, 72, 120), "#b3a369", 0.22)
ice_tex = tile_texture(A1, (24, 360, 72, 408), "#a8c8d0", 0.10)
lava = A1.crop((408, 216, 456, 264)).convert("L")
lava_rgb = ImageOps.colorize(lava, black="#130f20", white="#9b55b5")
rift_tile = Image.new("RGB", (W, H))
for yy in range(0, H, lava_rgb.height):
    for xx in range(0, W, lava_rgb.width):
        rift_tile.paste(lava_rgb, (xx, yy))

# 更曲折的海岸：西侧港湾、东部岬角与南侧深湾。
land_points = [
    (88, 272), (123, 217), (184, 194), (240, 153), (324, 126), (365, 88),
    (443, 77), (506, 46), (568, 68), (636, 61), (692, 91), (752, 119),
    (806, 154), (866, 190), (891, 244), (931, 292), (908, 347), (935, 403),
    (916, 456), (951, 500), (922, 555), (938, 613), (905, 661), (922, 713),
    (891, 750), (922, 793), (881, 832), (893, 884), (843, 909), (785, 927),
    (738, 961), (681, 939), (625, 953), (581, 932), (535, 949), (491, 921),
    (445, 944), (395, 915), (340, 928), (292, 895), (252, 870), (201, 856),
    (165, 817), (121, 792), (103, 747), (72, 718), (101, 680), (78, 641),
    (91, 595), (66, 551), (92, 508), (69, 466), (95, 423), (74, 380),
    (98, 342), (72, 307),
]
land = organic_polygon(land_points, 10, 2.3, 24)
base = water_tex.copy()
shallow = ndimage.binary_dilation(land, iterations=8) & ~land
paste_texture(base, shallow_tex, shallow, 1.0)
paste_texture(base, grass_tex, land)
coast_inner = land & ~ndimage.binary_erosion(land, iterations=4)
paste_texture(base, sand_tex, coast_inner, 0.7)
# 一线碎浪，避免海岸只有生硬的描边。
foam = ndimage.binary_dilation(land, iterations=1) & ~land
foam_img = Image.new("RGB", (W, H), "#9fc9c4")
paste_texture(base, foam_img, foam)

# 大分区只决定底色，具体边界交给山脉、林地和河流。
snow = organic_polygon([(0, 0), (1024, 0), (1024, 317), (902, 346), (823, 330), (744, 379), (666, 358), (581, 389), (506, 365), (433, 390), (357, 354), (278, 375), (204, 339), (117, 360), (0, 330)], 11) & land
paste_texture(base, snow_tex, snow, 1.3)
east = organic_polygon([(690, 347), (785, 303), (894, 338), (913, 420), (935, 489), (903, 558), (920, 631), (858, 671), (790, 623), (752, 548), (690, 487), (669, 411)], 12) & land & ~snow
paste_texture(base, highland_tex, east, 1.5)
black_sand = organic_polygon([(824, 532), (882, 518), (920, 558), (912, 628), (869, 664), (819, 639), (797, 585)], 13) & land
paste_texture(base, black_sand_tex, black_sand, 1.2)
south = organic_polygon([(302, 674), (407, 635), (513, 657), (621, 633), (735, 672), (817, 736), (849, 895), (744, 939), (650, 918), (578, 936), (503, 907), (420, 928), (338, 880), (277, 811)], 14) & land & ~snow
paste_texture(base, south_tex, south, 1.5)
wetland = organic_polygon([(679, 641), (735, 611), (797, 634), (835, 686), (811, 738), (760, 760), (701, 727), (665, 680)], 15) & land
paste_texture(base, wetland_tex, wetland, 1.5)
valen_autumn = organic_polygon([(84, 274), (169, 249), (232, 311), (218, 411), (153, 531), (85, 522)], 16) & land & ~snow
paste_texture(base, red_grass_tex, valen_autumn, 1.2)
silver_forest = organic_polygon([(83, 526), (170, 506), (253, 570), (280, 708), (253, 833), (171, 837), (106, 731)], 17) & land
paste_texture(base, dark_grass_tex, silver_forest, 1.5)

# 曲线道路，先记录通路，供植被自动避让。
main_roads = [
    [(483, 348), (452, 397), (401, 443), (365, 499), (367, 552), (397, 605), (448, 638), (492, 649), (535, 628), (585, 610)],
    [(190, 450), (260, 467), (318, 490), (365, 499)],
    [(872, 360), (806, 390), (742, 432), (687, 473), (649, 525), (624, 573), (585, 610)],
    [(434, 746), (445, 704), (467, 663), (492, 649)],
    [(479, 806), (511, 836), (563, 852), (598, 866), (650, 876), (735, 866), (805, 854), (864, 854)],
    [(108, 655), (172, 662), (245, 680), (319, 650), (367, 623), (397, 605)],
    [(500, 575), (535, 575)], [(598, 575), (585, 610)],
]
minor_roads = [
    [(483, 348), (452, 301), (407, 269), (355, 246)],
    [(483, 348), (546, 354), (625, 351), (687, 369), (710, 380)],
    [(190, 450), (145, 421)], [(190, 450), (232, 486), (275, 526)],
    [(872, 360), (833, 421), (790, 510)], [(790, 510), (824, 558), (865, 626)],
    [(108, 655), (164, 672), (245, 680)], [(245, 680), (235, 735), (220, 806)],
    [(434, 746), (453, 770), (480, 806)],
    [(511, 836), (530, 871), (505, 899), (468, 910), (430, 915)],
    [(650, 876), (665, 815), (690, 756)], [(650, 876), (690, 842), (735, 817), (780, 751)],
    [(864, 854), (875, 806)], [(780, 751), (793, 798), (825, 825)],
    [(625, 351), (667, 303), (720, 268), (790, 225)],
    [(687, 473), (700, 535), (700, 600)],
]
road_mask = np.zeros((H, W), bool)
for pts in main_roads:
    road_mask |= line_mask(pts, 5)
for pts in minor_roads:
    road_mask |= line_mask(pts, 3)
road_mask &= land
paste_texture(base, dirt_tex, road_mask)

# 中央湖与三条既定水道。
lake = [(394, 543), (427, 514), (477, 503), (531, 513), (573, 538), (596, 568), (591, 601), (559, 628), (511, 647), (459, 636), (418, 611), (389, 578)]
lake_mask = organic_polygon(lake, 21, 1.3, 8)
water = lake_mask
river_specs = [
    ([(407, 583), (365, 598), (327, 625), (276, 638), (230, 659), (177, 674), (111, 688), (75, 700)], 13),
    ([(529, 635), (550, 685), (582, 735), (574, 795), (599, 849), (597, 906), (611, 947)], 12),
    ([(797, 545), (776, 596), (755, 647), (774, 701), (790, 753), (836, 797), (910, 824)], 11),
]
for pts, width in river_specs:
    water |= line_mask(pts, width)
for box in [(300, 690, 342, 717), (709, 672, 750, 699), (811, 739, 846, 760)]:
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).ellipse(box, fill=255)
    water |= np.asarray(m) > 0
water &= land
banks = ndimage.binary_dilation(water, iterations=3) & land & ~water
paste_texture(base, sand_tex, banks, 0.6)
paste_texture(base, water_tex, water)
# 弥朗直接使用城堡素材自带基座，不再叠加程序生成的绿色岛块。
# 湖岸浅水与河岸湿色。
lake_shallows = water & ~ndimage.binary_erosion(water, iterations=2)
paste_texture(base, shallow_tex, lake_shallows)

# 冰镜湖是封闭冰湖，不连接任何水道。
ice = organic_polygon([(383, 219), (407, 198), (449, 198), (477, 216), (470, 244), (445, 260), (405, 255), (379, 239)], 23, 1.1, 5)
m = Image.new("L", (W, H), 0)
ImageDraw.Draw(m).ellipse((663, 260, 705, 282), fill=255)
ice |= (np.asarray(m) > 0) & snow
paste_texture(base, ice_tex, ice)
ice_draw = ImageDraw.Draw(base)
ice_draw.line(catmull([(399, 210), (418, 221), (412, 242)], 5), fill="#d9eaeb", width=1)
ice_draw.line(catmull([(447, 207), (438, 225), (455, 239)], 5), fill="#d9eaeb", width=1)

# 北境裂谷：紫黑熔岩与不规则玄武岩环，不再是浅色椭圆坑。
rift_outer = organic_polygon([(392, 104), (426, 73), (479, 57), (535, 63), (588, 86), (616, 119), (590, 154), (542, 177), (482, 180), (428, 157)], 25, 1.8, 12)
paste_texture(base, tinted(highland_tex, "#292735", 0.58), rift_outer, 1.0)
rift_inner = organic_polygon([(422, 111), (452, 88), (496, 79), (543, 88), (577, 110), (566, 139), (526, 157), (477, 155), (441, 140)], 26, 1.2, 8)
paste_texture(base, rift_tile, rift_inner)
# 地热裂隙。
rd = ImageDraw.Draw(base)
rd.line([(449, 122), (475, 115), (493, 126), (516, 105), (548, 112)], fill="#b878d1", width=2)
rd.line([(493, 126), (502, 143)], fill="#8d52b1", width=1)

# 所有装饰按底边排序。
objects = []
labels = []


def place(im, x, y, width=None, height=None, anchor="bottom", order=None):
    sp = scaled(im, width, height)
    objects.append((float(y if order is None else order), sp, (int(x), int(y)), anchor))


def name(x, y, value, size=10, fill="#e8e5d4", box=False):
    labels.append((x, y, value, size, fill, box))


# 国名和主城周围保持视觉留白；植被只填地理空间，不压文字。
clear_rects = [
    (470, 270, 650, 330), (185, 397, 355, 458), (690, 305, 860, 370),
    (105, 603, 295, 670), (535, 775, 730, 840), (690, 838, 855, 900),
]
for x, y, w in [(483, 348, 90), (190, 450, 75), (872, 360, 80), (108, 655, 75), (495, 575, 80), (434, 746, 70), (511, 836, 80), (864, 854, 80)]:
    clear_rects.append((x - w // 2, y - 75, x + w // 2, y + 18))
road_avoid = ndimage.binary_dilation(road_mask, iterations=4)


def point_clear(x, y, margin=0):
    if x < 8 or x >= W - 8 or y < 8 or y >= H - 8:
        return False
    if not land[y, x] or water[y, x] or ice[y, x] or road_avoid[y, x]:
        return False
    for x0, y0, x1, y1 in clear_rects:
        if x0 - margin <= x <= x1 + margin and y0 - margin <= y <= y1 + margin:
            return False
    return True


tree_green = obj("Fantasy_World_vegetation", VEGETATION, 1)
tree_round = obj("Fantasy_World_vegetation", VEGETATION, 0)
tree_pine = obj("Fantasy_World_vegetation", VEGETATION, 6)
tree_autumn = obj("Fantasy_World_vegetation", VEGETATION, 27)
tree_autumn_pine = obj("Fantasy_World_vegetation", VEGETATION, 34)
tree_snow = obj("Fantasy_World_vegetation", VEGETATION, 123)
tree_snow_pine = obj("Fantasy_World_vegetation", VEGETATION, 129)
tree_swamp = obj("Fantasy_World_vegetation", VEGETATION, 84)
tree_dead = obj("Fantasy_World_vegetation", VEGETATION, 154)
tree_palm = obj("Fantasy_World_vegetation", VEGETATION, 164)
grass_tuft = obj("Fantasy_World_vegetation", VEGETATION, 110)
dry_tuft = obj("Fantasy_World_vegetation", VEGETATION, 107)
small_rock = obj("Fantasy_World_vegetation", VEGETATION, 50)


def grove(cx, cy, rx, ry, count, sprites, width=22):
    placed = 0
    for _ in range(count * 18):
        if placed >= count:
            break
        a = random.random() * math.tau
        r = math.sqrt(random.random())
        x = int(cx + math.cos(a) * rx * r + random.uniform(-5, 5))
        y = int(cy + math.sin(a) * ry * r + random.uniform(-4, 4))
        if not point_clear(x, y):
            continue
        sp = random.choice(sprites)
        place(sp, x, y, random.randint(max(10, width - 6), width + 5))
        placed += 1


def mountain_range(points, count, width, snowy=False, dark=False):
    curve = catmull(points, 30)
    for i in range(count):
        x, y = curve[round(i * (len(curve) - 1) / max(1, count - 1))]
        x += random.randint(-7, 7)
        y += random.randint(-5, 5)
        sp = mountain_snow_large if snowy else mountain_large
        if dark:
            sp = tinted(sp, "#34303e", 0.52)
        place(sp, x, y, random.randint(width - 10, width + 10))


# 北境山脊留出霜冕城与东西关口。
mountain_range([(235, 326), (305, 301), (382, 319), (432, 340)], 9, 54, True)
mountain_range([(565, 340), (626, 318), (696, 330), (755, 304)], 9, 54, True)
mountain_range([(300, 395), (338, 374), (383, 389)], 5, 40, True)
# 东部铁脊与黑沙荒地的连续山体。
mountain_range([(739, 420), (776, 455), (785, 493)], 6, 58)
mountain_range([(827, 508), (859, 551), (852, 602), (883, 649)], 8, 58)
mountain_range([(728, 565), (704, 596), (713, 632)], 5, 48)
# 南部圣丘与海岸山。
mountain_range([(326, 866), (365, 890), (408, 912)], 6, 52)
mountain_range([(455, 933), (494, 940), (531, 925)], 5, 54)
place(cathedral, 430, 915, 52, order=944)
name(430, 887, "洛兰大教堂", 11, "#f0ead5", True)

# 裂谷外圈用不同岩柱与尖峰组成破碎玄武岩，不围一圈相同三角山。
basalt_sprites = [
    tinted(obj("Fantasy_World_Mountains", MOUNTAIN_SHEET, 27), "#292533", 0.48),
    tinted(obj("Fantasy_World_Mountains", MOUNTAIN_SHEET, 28), "#352c3d", 0.58),
    tinted(obj("Fantasy_World_Mountains", MOUNTAIN_SHEET, 12), "#282432", 0.52),
    tinted(obj("Fantasy_World_Mountains", MOUNTAIN_SHEET, 20), "#372e40", 0.60),
]
for x, y, w, kind in [
    (405, 111, 30, 0), (426, 83, 28, 2), (454, 68, 26, 1),
    (487, 62, 25, 0), (520, 66, 28, 2), (550, 75, 30, 1),
    (581, 94, 29, 0), (602, 124, 26, 2), (389, 143, 25, 1),
    (420, 169, 23, 0), (557, 174, 25, 1), (586, 159, 22, 3),
]:
    place(basalt_sprites[kind], x, y, w, order=y - 4)
place(dark_tower, 615, 208, 28)
name(615, 218, "裂谷黑塔", 11, "#e4c4ee", True)
purple_crystal = obj("Fantasy_World_vegetation", VEGETATION, 99)
for x, y, w in [(399, 183, 17), (577, 196, 19), (637, 225, 16), (559, 222, 13)]:
    place(purple_crystal, x, y, w)

# 龙息谷。
place(volcano, 790, 225, 108)
place(dragon, 786, 176, 62)
name(790, 242, "龙息谷", 13, "#f0d0ac", True)
mountain_range([(722, 221), (746, 244)], 3, 40, False, True)
mountain_range([(835, 237), (857, 263)], 3, 40, False, True)

# 各生态区成林，而不是孤立摆几棵树。
grove(137, 338, 55, 64, 28, [tree_autumn, tree_autumn_pine], 22)
grove(120, 458, 48, 65, 24, [tree_autumn, tree_autumn_pine], 21)
grove(143, 554, 65, 55, 32, [tree_green, tree_round], 24)
grove(157, 738, 63, 93, 44, [tree_green, tree_round], 24)
grove(236, 799, 48, 54, 24, [tree_green, tree_pine], 22)
grove(394, 720, 62, 48, 30, [tree_pine, tree_green], 23)
grove(414, 787, 58, 36, 22, [tree_pine, tree_green], 22)
grove(332, 238, 58, 36, 18, [tree_snow, tree_snow_pine], 20)
grove(650, 274, 60, 38, 18, [tree_snow, tree_snow_pine], 20)
grove(705, 695, 55, 61, 23, [tree_swamp], 22)
grove(844, 765, 48, 64, 20, [tree_palm], 23)
grove(358, 583, 36, 31, 12, [tree_green, tree_pine], 18)
grove(515, 444, 70, 45, 20, [tree_green, tree_round], 19)
grove(570, 486, 48, 32, 12, [tree_green, tree_pine], 17)
grove(624, 704, 35, 54, 14, [tree_green, tree_pine], 19)
grove(388, 192, 34, 33, 9, [tree_dead], 18)
grove(628, 237, 32, 34, 9, [tree_dead], 18)

# 次级聚落，名称降级为小字。
villages = [
    (355, 246, "雪松村", "snow"), (625, 351, "冻河村", "snow"),
    (145, 421, "西境村", "autumn"), (275, 526, "麦坡村", "autumn"),
    (790, 510, "灰矿镇", "normal"), (865, 626, "黑沙村", "autumn"),
    (245, 680, "芦湾村", "normal"), (220, 806, "林语村", "normal"),
    (585, 626, "湖畔集", "normal"), (480, 806, "松口村", "normal"),
    (690, 756, "青禾村", "normal"), (650, 876, "河湾镇", "normal"),
    (780, 751, "稻川村", "normal"), (875, 806, "海田村", "port"),
]
for x, y, value, kind in villages:
    sp = village_snow if kind == "snow" else village_autumn if kind == "autumn" else port if kind == "port" else village
    place(sp, x, y, 34 if kind != "port" else 32)
    name(x, y + 10, value, 10)

# 农田、围栏与路牌形成聚落周边细节。
fields = tinted(trim(BUILDINGS.crop((194, 144, 240, 238))), "#a58c5f", 0.22)
fence = obj("Fantasy_World_Buildings", BUILDINGS, 36)
signpost = obj("Fantasy_World_Buildings", BUILDINGS, 8)
for x, y, w in [(665, 775, 18), (683, 786, 16), (673, 894, 17), (691, 895, 15), (290, 539, 15), (258, 540, 14), (764, 768, 15), (799, 773, 14)]:
    place(fields, x, y, w)
for x, y, angle in [(365, 499, 0), (448, 638, 0), (624, 573, 0), (563, 852, 0), (245, 680, 0)]:
    place(signpost, x + 7, y + 4, 9)
for x, y in [(664, 793), (700, 894), (290, 550)]:
    place(fence, x, y, 20)

# 山洞。
cave = obj("Fantasy_World_vegetation", VEGETATION, 18)
ice_cave = obj("Fantasy_World_vegetation", VEGETATION, 66)
mine = obj("Fantasy_World_vegetation", VEGETATION, 77)
for x, y, value, kind in [(680, 229, "霜牙洞", "ice"), (112, 477, "西风洞", "normal"), (755, 483, "炉心矿洞", "mine"), (148, 768, "银潮洞", "normal"), (370, 706, "灰松洞", "normal"), (355, 868, "南岭洞", "normal"), (875, 704, "潮音洞", "normal")]:
    place(ice_cave if kind == "ice" else mine if kind == "mine" else cave, x, y, 25)
    name(x, y + 8, value, 10)

# 关键地标。
place(worldtree, 166, 606, 58)
name(166, 620, "古树圣所", 11, "#d5edce", True)
ruin = obj("Fantasy_World_Buildings", BUILDINGS, 42)
place(ruin, 351, 599, 32)
name(351, 614, "断桥遗迹", 10)
tents = obj("Fantasy_World_Buildings", BUILDINGS, 39)
place(tents, 319, 430, 34)
name(319, 445, "联军残营", 10)
tower_sheet = Image.open(CHARS / "!Overworld_towers.png").convert("RGBA")
watchtower = trim(tower_sheet.crop((0, 0, 48, 96)))
place(watchtower, 710, 380, 28)
name(710, 394, "东隘哨塔", 10)
# 冰湖遗迹：冰洞、水晶与残墙组成小组。
place(ice_cave, 458, 260, 28)
place(obj("Fantasy_World_vegetation", VEGETATION, 112), 438, 254, 18)
place(obj("Fantasy_World_Buildings", BUILDINGS, 73), 474, 265, 19)
name(445, 278, "冰湖遗迹", 11, "#e4f0ee", True)
# 巨像山必须能看清巨像，而不仅是普通山。
place(giant_statue, 700, 600, 98)
name(700, 615, "巨像山遗迹", 11, "#e7dfc9", True)
# 和之国神樱与小型鸟居式神庙。
place(pink_tree, 785, 846, 52)
place(obj("Fantasy_World_Buildings", BUILDINGS, 80), 812, 823, 25)
name(785, 858, "神樱", 10, "#f2d0db")
# 穗川瀑布、顺流而下的水色。
deco = Image.open(CHARS / "!Overworld_decoration.png").convert("RGBA")
waterfall = trim(deco.crop((0, 48, 48, 144)))
place(waterfall, 790, 590, 25)

# 海岸礁石与船只。
for x, y, w in [(82, 566, 24), (931, 690, 28), (741, 953, 25)]:
    place(obj("Fantasy_World_Mountains", MOUNTAIN_SHEET, 23), x, y, w)
place(ship, 83, 718, 28, anchor="center")
place(tinted(ship, "#863f43", 0.35), 914, 870, 26, anchor="center")

# 地表小物有节制地填空，不进入道路和文字留白。
for cx, cy, rx, ry, n in [(300, 580, 90, 65, 18), (555, 720, 85, 70, 18), (746, 795, 80, 60, 14), (274, 322, 75, 50, 12)]:
    grove(cx, cy, rx, ry, n, [grass_tuft, small_rock], 10)
for cx, cy, rx, ry, n in [(840, 584, 60, 55, 16), (773, 294, 55, 50, 10)]:
    grove(cx, cy, rx, ry, n, [dry_tuft, small_rock], 10)

# 所有跨河道路保留桥。
bridge_sprite = obj("Fantasy_World_Buildings", BUILDINGS, 2)
stone_bridge = obj("Fantasy_World_Buildings", BUILDINGS, 9)


def bridge(x, y, length, width, angle=0, stone=False):
    sp = scaled(stone_bridge if stone else bridge_sprite, width, length)
    sp = sp.rotate(angle, expand=True, resample=Image.Resampling.NEAREST)
    objects.append((float(y) + 20, sp, (int(x), int(y)), "center"))


bridge(566, 575, 66, 20, 90)
bridge(395, 605, 34, 16, -43)
bridge(539, 650, 38, 16, 43)
bridge(598, 866, 36, 17, 90, True)
bridge(807, 537, 30, 14, -35)
bridge(867, 815, 32, 14, 35)

for _, sp, (x, y), anchor in sorted(objects, key=lambda o: o[0]):
    pos = (x - sp.width // 2, y - sp.height // 2) if anchor == "center" else (x - sp.width // 2, y - sp.height)
    base.paste(sp, pos, sp)

# 地名全部输出为数据，由 Godot 后期叠加，绝不烘焙进地形 PNG。
name(294, 619, "银沙河", 10, "#c8e3e4")
name(610, 800, "洛兰河", 10, "#c8e3e4")
name(804, 704, "穗川", 10, "#c8e3e4")
name(428, 231, "冰镜湖", 10, "#edf5f0")
name(836, 657, "黑沙荒地", 11, "#ddd4c0")
name(702, 665, "穗川湿地", 10, "#d2dfca")
# 大陆地名统一无底框，以描边保证可读性；深色面板只用于悬停信息卡。
label_data = [
    {"text": value, "at": [x, y], "size": size, "color": fill, "box": False}
    for x, y, value, size, fill, boxed in labels
]
(OUT / "continent_labels.json").write_text(json.dumps(label_data, ensure_ascii=False, indent=2), encoding="utf-8")
base.save(OUT / "continent_winlu.png")

marker_data = {
    "fortress_snow": castle_snow,
    "fortress_dark": castle_dark,
    "city": castle,
    "city_ruin": castle_ruin,
    "port": port,
    "academy": castle_magic,
    "japanese": japanese,
    "forest": tree_pine,
}
for filename, im in marker_data.items():
    trim(im).save(MARKERS / f"{filename}.png")

# 审核图按同一份地名数据合成；游戏运行时由 Label 节点负责。
preview = base.copy()
pd = ImageDraw.Draw(preview)
for x, y, value, size, fill, boxed in labels:
    label(pd, (x, y), value, size, fill, boxed)
preview_cities = [
    ("fortress_snow", 483, 348, 80, False),
    ("city_ruin", 190, 450, 60, False),
    ("fortress_dark", 872, 360, 62, False),
    ("port", 108, 655, 58, False),
    ("academy", 495, 575, 62, True),
    ("forest", 434, 746, 52, False),
    ("city", 511, 836, 64, False),
    ("japanese", 864, 854, 62, False),
]
for filename, x, y, w, centered in preview_cities:
    im = Image.open(MARKERS / f"{filename}.png").convert("RGBA")
    sp = scaled(im, w)
    py = y - sp.height // 2 if centered else y - sp.height
    preview.paste(sp, (x - sp.width // 2, py), sp)
for x, y, value in [(560, 300, "诺瓦帝国"), (270, 430, "瓦伦公国"), (780, 340, "斯卡德公国"), (260, 640, "银辉联邦"), (680, 800, "圣洛兰王国"), (780, 870, "和之国")]:
    label(pd, (x, y), value, 15, "#f3efdf")
preview.save(ROOT / "tools" / "continent-winlu-preview-v2.png")
print(OUT / "continent_winlu.png")
print(ROOT / "tools" / "continent-winlu-preview-v2.png")
