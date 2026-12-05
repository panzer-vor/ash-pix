from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import math

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "tools" / "continent-redesign-sketch.png"
FONT = ROOT / "tools" / ".cache" / "msyh.ttc"
W = H = 1024

img = Image.new("RGB", (W, H), "#284f65")
d = ImageDraw.Draw(img)

def font(size):
    return ImageFont.truetype(str(FONT), size)

def centered(draw, xy, text, f, fill="#f4eedb", stroke=3, stroke_fill="#17272a"):
    draw.text(xy, text, font=f, fill=fill, anchor="mm", stroke_width=stroke, stroke_fill=stroke_fill)

def dashed(draw, points, fill, width=3, dash=12, gap=8):
    for a, b in zip(points, points[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy)
        if not length:
            continue
        pos = 0
        while pos < length:
            end = min(pos + dash, length)
            p1 = (a[0] + dx * pos / length, a[1] + dy * pos / length)
            p2 = (a[0] + dx * end / length, a[1] + dy * end / length)
            draw.line([p1, p2], fill=fill, width=width)
            pos += dash + gap

def label(draw, xy, text, size=18, fill="#fff7df", bg="#17272acc"):
    f = font(size)
    box = draw.textbbox(xy, text, font=f, anchor="mm", stroke_width=1)
    draw.rounded_rectangle((box[0]-7, box[1]-4, box[2]+7, box[3]+5), radius=5, fill=bg)
    draw.text(xy, text, font=f, fill=fill, anchor="mm")

def tree(draw, x, y, s=1.0, color="#315f42"):
    draw.rectangle((x-2*s, y+7*s, x+2*s, y+15*s), fill="#544936")
    draw.polygon([(x, y-14*s), (x-11*s, y+7*s), (x+11*s, y+7*s)], fill=color, outline="#233f32")
    draw.polygon([(x, y-5*s), (x-13*s, y+13*s), (x+13*s, y+13*s)], fill=color, outline="#233f32")

def mountain(draw, x, y, s=1.0, snow=False):
    c = "#778083" if snow else "#766f5e"
    draw.polygon([(x-24*s,y+20*s),(x,y-25*s),(x+27*s,y+20*s)], fill=c, outline="#444b4c")
    draw.polygon([(x,y-25*s),(x-8*s,y-6*s),(x-1*s,y-10*s),(x+6*s,y-3*s),(x+10*s,y-7*s)], fill="#e8eee9" if snow else "#aaa58f")
    draw.line([(x,y-24*s),(x+4*s,y+18*s)], fill="#555b59", width=max(1,int(2*s)))

def city(draw, x, y, name, label_y=None, kind="city", accent="#f4e6b2"):
    if kind == "fortress":
        draw.rectangle((x-13,y-12,x+13,y+10), fill="#d4d7cf", outline="#26343a", width=2)
        for ox in (-13,-3,7):
            draw.rectangle((x+ox,y-19,x+ox+6,y-10), fill="#e5e7de", outline="#26343a")
        draw.rectangle((x-3,y+1,x+3,y+10), fill="#4b4a42")
    elif kind == "forest":
        tree(draw,x,y-3,1.05,"#244f3b")
        tree(draw,x+13,y+2,0.75,"#386c48")
    elif kind == "port":
        draw.polygon([(x-16,y+8),(x+16,y+8),(x+9,y+16),(x-9,y+16)], fill="#b9c6c1", outline="#26343a")
        draw.line((x,y-18,x,y+8), fill="#ece7d5", width=3)
        draw.polygon([(x+2,y-16),(x+15,y-5),(x+2,y-5)], fill=accent, outline="#26343a")
    else:
        draw.polygon([(x-16,y-3),(x,y-18),(x+16,y-3)], fill=accent, outline="#26343a")
        draw.rectangle((x-12,y-3,x+12,y+13), fill="#d8d0b4", outline="#26343a", width=2)
        draw.rectangle((x-3,y+3,x+3,y+13), fill="#514839")
    label(draw,(x,label_y if label_y is not None else y+36),name,18)

# 海浪只作方位提示，正式图会换成素材水面。
for x,y in [(35,170),(955,210),(40,805),(936,935),(310,978),(730,35)]:
    d.arc((x,y,x+28,y+10),0,180,fill="#47768a",width=2)
    d.arc((x+12,y+8,x+40,y+18),0,180,fill="#47768a",width=2)

land = [(87,263),(140,195),(255,157),(347,92),(445,73),(513,45),(603,71),(689,83),
        (769,132),(851,176),(900,249),(932,325),(910,390),(953,477),(924,560),(940,645),
        (897,702),(927,782),(880,833),(889,900),(806,922),(743,964),(650,937),(590,959),
        (520,927),(454,953),(386,915),(300,920),(249,865),(174,849),(142,790),(93,750),
        (110,680),(65,610),(91,534),(61,455),(96,391),(69,327)]
land_mask = Image.new("L",(W,H),0)
ImageDraw.Draw(land_mask).polygon(land,fill=255)
base = Image.new("RGB",(W,H),"#78965b")
base_mask = Image.new("L",(W,H),0)
ImageDraw.Draw(base_mask).polygon(land,fill=255)
img.paste(base,(0,0),base_mask)

# 北境雪原：南缘用犬牙状山口收束，不再占据半张地图。
snow = Image.new("RGB",(W,H),"#cbd7d1")
sm = Image.new("L",(W,H),0)
ImageDraw.Draw(sm).polygon([(0,0),(1024,0),(1024,320),(900,356),(824,342),(744,391),(660,368),
                           (580,405),(510,370),(438,402),(360,360),(284,383),(210,338),(122,365),(0,335)],fill=255)
sm = Image.composite(sm,Image.new("L",(W,H),0),land_mask)
img.paste(snow,(0,0),sm)

# 东部斯卡德高地、南部洛兰平原。
d = ImageDraw.Draw(img)
east = [(704,330),(803,292),(905,337),(910,432),(939,492),(905,573),(921,642),(857,681),
        (786,626),(749,549),(686,492),(663,409)]
d.polygon(east,fill="#9a956c")
south = [(315,659),(409,620),(524,650),(627,625),(742,672),(866,715),(888,811),(849,900),
         (741,944),(645,917),(579,939),(504,908),(421,929),(341,881),(276,814)]
d.polygon(south,fill="#86a662")

# 中央湖、弥朗湖岛与通往白港的河流。
lake = [(398,540),(434,512),(493,505),(548,518),(589,548),(600,591),(571,625),(518,648),
        (458,637),(411,608),(386,573)]
d.polygon(lake,fill="#4d8295",outline="#b1b78c")
river = [(407,583),(365,598),(327,625),(276,638),(230,659),(177,674),(111,688)]
d.line(river,fill="#b1b78c",width=22,joint="curve")
d.line(river,fill="#4d8295",width=15,joint="curve")
island = [(466,559),(487,544),(516,549),(536,568),(530,594),(504,606),(476,594),(459,577)]
d.polygon(island,fill="#78965b",outline="#b1b78c")

# 北境山链与裂谷。
for x,y,s in [(300,287,1.15),(355,307,1.0),(408,289,1.15),(584,295,1.1),(640,310,1.0),(696,286,1.15),(759,272,1.0)]:
    mountain(d,x,y,s,True)
for x,y,s in [(761,455,1.0),(815,493,1.2),(858,544,0.9),(737,566,0.85)]:
    mountain(d,x,y,s,False)

# 裂谷用简单紫色椭圆表示，后续换成动态雾气和裂隙素材。
for box,color in [((389,68,617,190),"#767e87"),((405,79,602,179),"#3c3b50"),((425,91,583,166),"#4c346d"),((447,105,562,153),"#7b48a4")]:
    d.ellipse(box,fill=color,outline="#252733",width=2)
d.line([(505,90),(492,120),(514,131),(500,163)],fill="#c28bdd",width=4)
label(d,(505,211),"北境大裂谷",20,"#ead5ff")

# 西部森林、银辉林地、灰松林与和之国东侧林子。
for x,y,s in [(145,294,1.1),(177,321,0.9),(127,350,1.0),(155,501,1.1),(111,539,0.85),(179,550,1.0),
              (217,745,1.0),(251,776,0.9),(198,798,1.1),(371,704,1.0),(404,720,1.15),(443,707,0.9),
              (390,755,1.0),(438,764,1.1),(465,733,0.85),(781,737,0.9),(837,710,1.0),(858,756,0.85)]:
    tree(d,x,y,s,"#2f6042" if y<650 else "#356b45")

# 主要道路：中央湖是枢纽，开局只走灰松林—洛城。
roads = [[(500,575),(498,485),(488,405),(483,349)],[(500,575),(399,530),(303,485),(202,449)],
         [(500,575),(612,519),(724,447),(835,369)],[(500,575),(470,650),(424,745),(479,806),(540,850),(675,866),(825,850)],
         [(500,575),(388,610),(273,645),(135,685)]]
for pts in roads:
    d.line(pts,fill="#5c6145",width=7,joint="curve")
    d.line(pts,fill="#c5b781",width=3,joint="curve")
# 开局路线高亮。
d.line([(424,745),(479,806),(540,850)],fill="#f0d176",width=5,joint="curve")

# 僵持战线位于北境山口南侧，东西两端都接地形。
front = [(154,430),(244,421),(333,434),(422,425),(511,438),(601,426),(691,439),(782,424),(872,435)]
dashed(d,front,"#9e4b48",4,13,8)
label(d,(530,463),"当前僵持战线",17,"#ffd6c9","#5d2929dd")

# 国家与状态。
centered(d,(645,249),"诺瓦帝国",font(27),"#f1f2e9")
label(d,(645,281),"魔族占领",15,"#e1c4ed","#4b315ddd")
centered(d,(243,359),"瓦伦公国",font(25),"#f1eddf")
label(d,(243,391),"魔族占领",15,"#e1c4ed","#4b315ddd")
centered(d,(784,293),"斯卡德公国",font(25),"#f1eddf")
label(d,(784,324),"魔族附庸",15,"#e1c4ed","#4b315ddd")
centered(d,(232,583),"银辉联邦",font(25))
centered(d,(670,758),"圣洛兰王国",font(25))
centered(d,(808,778),"和之国",font(25))

# 城市与地点，坐标基本延续现有 prologue.gd。
city(d,483,349,"霜冕城",392,"fortress")
city(d,202,449,"低堡城",493,"city")
city(d,835,369,"炉心城",412,"fortress")
city(d,135,685,"白港",729,"port")
city(d,500,568,"弥朗",616,"city")
city(d,424,745,"灰松林",792,"forest")
city(d,540,850,"洛城",897,"city", "#f0d176")
city(d,825,850,"穗城",897,"city")

# 标题、方位与图例。
d.rounded_rectangle((20,18,385,82),radius=8,fill="#142d3add")
d.text((34,26),"灰烬远征｜大陆布局草图",font=font(25),fill="#f2e7c9")
d.text((35,57),"保留现有国家与城标关系 · 非最终美术",font=font(14),fill="#aac5ca")
centered(d,(958,72),"北",font(20))
d.polygon([(958,40),(950,58),(966,58)],fill="#f2e7c9")
d.rounded_rectangle((15,874,251,1003),radius=8,fill="#142d3add")
d.text((29,887),"布局重点",font=font(18),fill="#f2e7c9")
d.text((29,918),"· 北方雪原与裂谷",font=font(15),fill="#d6e2df")
d.text((29,943),"· 中央湖连接诸国",font=font(15),fill="#d6e2df")
d.text((29,968),"· 灰松林 → 洛城开局",font=font(15),fill="#f0d176")

img.save(OUT)
print(OUT)
