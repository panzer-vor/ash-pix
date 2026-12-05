from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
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
FONT = ROOT / "tools" / ".cache" / "msyh.ttc"

A1 = Image.open(TILES / "Fantasy_World_A1.png").convert("RGBA")
A2 = Image.open(TILES / "Fantasy_World_A2.png").convert("RGBA")
BUILDINGS = Image.open(TILES / "Fantasy_World_Buildings.png").convert("RGBA")
VEGETATION = Image.open(TILES / "Fantasy_World_vegetation.png").convert("RGBA")
MOUNTAINS = Image.open(TILES / "Fantasy_World_Mountains.png").convert("RGBA")
CATALOGS = {}
for sheet in ["Fantasy_World_Buildings", "Fantasy_World_vegetation", "Fantasy_World_Mountains"]:
    CATALOGS[sheet] = json.loads((CATALOG / f"{sheet}.json").read_text(encoding="utf-8"))


def font(size):
    return ImageFont.truetype(str(FONT), size)


def trim(im):
    box = im.getchannel("A").getbbox()
    return im.crop(box) if box else im


def cell(sheet, col, row):
    cw, ch = sheet.width//3, sheet.height//4
    return trim(sheet.crop((col*cw,row*ch,(col+1)*cw,(row+1)*ch)))


def obj(sheet_name, sheet, index):
    box = CATALOGS[sheet_name][index]["box"]
    return trim(sheet.crop(tuple(box)))


def scaled(im, width=None, height=None):
    if width is None and height is None:
        return im
    if width is None:
        width = max(1, round(im.width * height/im.height))
    if height is None:
        height = max(1, round(im.height * width/im.width))
    return im.resize((int(width),int(height)), Image.Resampling.NEAREST)


def tile_texture(im, box=None, tint=None, strength=0.22):
    tile = im.crop(box).convert("RGB") if box else im.convert("RGB")
    out = Image.new("RGB", (W,H))
    for y in range(0,H,tile.height):
        for x in range(0,W,tile.width):
            out.paste(tile,(x,y))
    if tint:
        out = Image.blend(out, Image.new("RGB",(W,H),tint), strength)
    return out


def organic_polygon(points, seed, blur=2.2, noise_amount=24):
    m = Image.new("L",(W,H),0)
    ImageDraw.Draw(m).polygon(points,fill=255)
    m = m.filter(ImageFilter.GaussianBlur(blur))
    rng = np.random.default_rng(seed)
    noise = Image.fromarray(rng.integers(0,256,(48,48),dtype=np.uint8)).resize((W,H),Image.Resampling.BICUBIC)
    arr = np.asarray(m).astype(np.float32)
    n = np.asarray(noise).astype(np.float32)-128
    return (arr+n*noise_amount/128)>128


def line_mask(points, width):
    m = Image.new("L",(W,H),0)
    ImageDraw.Draw(m).line(points,fill=255,width=width,joint="curve")
    return np.asarray(m)>0


def paste_texture(base, texture, mask):
    base.paste(texture,(0,0),Image.fromarray((mask*255).astype(np.uint8)))


def text(draw, xy, value, size=13, fill="#f5efd9", anchor="mm", box=False):
    f = font(size)
    if box:
        b = draw.textbbox(xy,value,font=f,anchor=anchor,stroke_width=1)
        draw.rounded_rectangle((b[0]-5,b[1]-3,b[2]+5,b[3]+4),radius=3,fill="#14262bdc")
    draw.text(xy,value,font=f,fill=fill,anchor=anchor,stroke_width=2,stroke_fill="#17272a")


# 独立素材帧。
village = cell(Image.open(CHARS / "!$Overworld_Village1.png").convert("RGBA"),0,0)
village_autumn = cell(Image.open(CHARS / "!$Overworld_Village1.png").convert("RGBA"),1,2)
village_snow = cell(Image.open(CHARS / "!$Overworld_Village1.png").convert("RGBA"),0,1)
port = cell(Image.open(CHARS / "!$Overworld_village_sea.png").convert("RGBA"),0,0)
castle = cell(Image.open(CHARS / "!$Overworld_Castle1.png").convert("RGBA"),0,0)
castle_ruin = cell(Image.open(CHARS / "!$Overworld_Castle1.png").convert("RGBA"),1,2)
castle_dark = cell(Image.open(CHARS / "!$Overworld_Castle2.png").convert("RGBA"),0,0)
castle_snow = cell(Image.open(CHARS / "!$Overworld_Castle_Mountain.png").convert("RGBA"),0,3)
castle_magic = cell(Image.open(CHARS / "!$Overworld_Castle_magic.png").convert("RGBA"),0,0)
worldtree = cell(Image.open(CHARS / "!$Overworld_Worldtree.png").convert("RGBA"),0,0)
pink_tree = cell(Image.open(CHARS / "!$Overworld_BigTree.png").convert("RGBA"),1,0)
dragon = cell(Image.open(CHARS / "!$fantasy_vehicle_dragon.png").convert("RGBA"),0,0)
volcano = cell(Image.open(CHARS / "!$Overworld_Mountain1.png").convert("RGBA"),1,0)
giant_statue = cell(Image.open(CHARS / "!$Overworld_Mountain1.png").convert("RGBA"),1,3)
mountain_large = cell(Image.open(CHARS / "!$Overworld_Mountain2.png").convert("RGBA"),0,0)
mountain_snow_large = cell(Image.open(CHARS / "!$Overworld_Mountain2.png").convert("RGBA"),0,1)
cathedral = trim(BUILDINGS.crop((340,118,404,228)))
japanese = obj("Fantasy_World_Buildings",BUILDINGS,81)
dark_tower = trim(BUILDINGS.crop((288,528,336,760)))

# 地表纹理全部来自 Overworld 素材。
water_tex = tile_texture(A1,(24,72,72,120))
shallow_tex = tile_texture(A1,(408,72,456,120))
grass_tex = tile_texture(A2,(24,72,72,120))
red_grass_tex = tile_texture(A2,(216,72,264,120))
dark_grass_tex = tile_texture(A2,(216,216,264,264),"#44664c")
sand_tex = tile_texture(A2,(24,216,72,264))
highland_tex = tile_texture(A2,(120,360,168,408))
black_sand_tex = tile_texture(A2,(312,504,360,552))
snow_tex = tile_texture(A2,(24,504,72,552))
wetland_tex = tile_texture(A2,(216,360,264,408),"#58775d")
ice_tex = tile_texture(A1,(24,360,72,408))
rift_tex = tile_texture(A1,(408,216,456,264),"#4b2a67",0.72)

land_points = [(87,263),(140,195),(255,157),(347,92),(445,73),(513,45),(603,71),(689,83),
      (769,132),(851,176),(900,249),(932,325),(910,390),(953,477),(924,560),(940,645),
      (897,702),(927,782),(880,833),(889,900),(806,922),(743,964),(650,937),(590,959),
      (520,927),(454,953),(386,915),(300,920),(249,865),(174,849),(142,790),(93,750),
      (110,680),(65,610),(91,534),(61,455),(96,391),(69,327)]
land = organic_polygon(land_points,10,3.0,32)
base = water_tex.copy()
shallow = ndimage.binary_dilation(land,iterations=6) & ~land
paste_texture(base,shallow_tex,shallow)
paste_texture(base,grass_tex,land)
# 海岸沙滩/岩岸使用真实沙地纹理。
coast_inner = land & ~ndimage.binary_erosion(land,iterations=3)
paste_texture(base,sand_tex,coast_inner)

# 地貌分区。
snow = organic_polygon([(0,0),(1024,0),(1024,320),(900,356),(824,342),(744,391),(660,368),
                       (580,405),(510,370),(438,402),(360,360),(284,383),(210,338),(122,365),(0,335)],11)&land
paste_texture(base,snow_tex,snow)
east = organic_polygon([(680,344),(794,292),(905,337),(910,432),(939,492),(905,573),(921,642),(857,681),
                       (786,626),(749,549),(686,492),(663,409)],12)&land&~snow
paste_texture(base,highland_tex,east)
black_sand = organic_polygon([(809,526),(883,512),(924,560),(915,638),(867,673),(815,641),(785,585)],13)&land
paste_texture(base,black_sand_tex,black_sand)
south = organic_polygon([(315,659),(409,620),(524,650),(627,625),(742,672),(813,732),(849,900),(741,944),
                        (645,917),(579,939),(504,908),(421,929),(341,881),(276,814)],14)&land&~snow
paste_texture(base,tile_texture(A2,(120,72,168,120),"#9aa66a"),south)
wetland = organic_polygon([(674,624),(735,601),(803,631),(843,690),(815,745),(759,770),(695,725),(660,674)],15)&land
paste_texture(base,wetland_tex,wetland)
valen_autumn = organic_polygon([(85,250),(180,240),(245,310),(222,430),(131,552),(82,520)],16)&land&~snow
paste_texture(base,red_grass_tex,valen_autumn)
silver_forest = organic_polygon([(85,520),(180,500),(263,568),(290,720),(260,838),(170,830),(110,720)],17)&land
paste_texture(base,dark_grass_tex,silver_forest)

# 道路在水面之前绘制，河水会自然切断道路，再由桥梁接上。
main_roads = [
    [(483,349),(440,410),(385,465),(365,525),(380,590),(430,640),(470,650),(510,665),(585,610)],
    [(202,449),(303,485),(350,500),(365,525)],
    [(835,369),(724,447),(665,485),(635,530),(620,565),(596,575),(585,610)],
    [(424,745),(470,650)],
    [(479,806),(540,850),(675,866),(825,850)],
    [(135,685),(273,645),(340,640),(390,625),(430,640)],
    [(500,575),(535,575)],[(598,575),(585,610)],
]
minor_roads = [
    [(483,349),(433,288),(355,230)],[(483,349),(552,349),(625,335),(710,360)],
    [(202,449),(151,427),(145,405)],[(202,449),(245,482),(275,510)],
    [(835,369),(805,435),(790,510)],[(790,510),(824,558),(865,610)],
    [(135,685),(190,682),(245,680)],[(245,680),(235,735),(220,790)],
    [(424,745),(453,770),(480,790)],[(540,850),(592,863),(650,860)],
    [(540,850),(600,866),(650,860),(665,815),(690,740)],[(675,866),(734,817),(780,735)],
    [(825,850),(851,824),(875,790)],[(540,850),(525,875),(510,890),(485,876)],
    [(625,335),(680,285),(735,255),(785,225)],[(665,485),(690,525),(700,565)],
    [(760,860),(770,842),(785,825)],
]
road_mask = np.zeros((H,W),bool)
for pts in main_roads:
    road_mask |= line_mask(pts,5)
for pts in minor_roads:
    road_mask |= line_mask(pts,3)
road_mask &= land
paste_texture(base,sand_tex,road_mask)

# 中央湖、河流与小湖。
lake = [(398,540),(434,512),(493,505),(548,518),(589,548),(600,591),(571,625),(518,648),
        (458,637),(411,608),(386,573)]
lake_mask = organic_polygon(lake,21,1.5,10)
island = organic_polygon([(466,559),(487,544),(516,549),(536,568),(530,594),(504,606),(476,594),(459,577)],22,1.2,5)
water = lake_mask & ~island
for pts,width in [
    ([(407,583),(365,598),(327,625),(276,638),(230,659),(177,674),(111,688)],14),
    ([(529,635),(550,685),(582,735),(574,795),(599,849),(597,906),(611,947)],13),
    ([(797,545),(776,596),(755,647),(774,701),(790,753),(836,797),(910,824)],12),
]:
    water |= line_mask(pts,width)
for box in [(300,690,342,717),(709,672,750,699),(811,739,846,760)]:
    m=Image.new("L",(W,H),0); ImageDraw.Draw(m).ellipse(box,fill=255)
    water |= np.asarray(m)>0
water &= land
banks = ndimage.binary_dilation(water,iterations=3) & land & ~water
paste_texture(base,sand_tex,banks)
paste_texture(base,water_tex,water)
paste_texture(base,grass_tex,island)
# 冰镜湖与北方小冰池，不连接任何河流。
ice = organic_polygon([(383,219),(407,198),(449,198),(477,216),(470,244),(445,260),(405,255),(379,239)],23,1.4,7)
m=Image.new("L",(W,H),0); ImageDraw.Draw(m).ellipse((663,260,705,282),fill=255)
ice |= (np.asarray(m)>0)&snow
paste_texture(base,ice_tex,ice)
ice_draw = ImageDraw.Draw(base)
ice_draw.line([(403,211),(421,226),(414,244)],fill="#d7e8e8",width=2)
ice_draw.line([(445,207),(438,225),(455,239)],fill="#d7e8e8",width=2)

# 北境裂谷。
rift_outer = organic_polygon([(389,92),(427,62),(497,48),(566,67),(617,104),(602,155),(554,187),(472,191),(411,158)],25,2.0,14)
paste_texture(base,highland_tex,rift_outer)
rift_inner = organic_polygon([(420,105),(453,80),(510,74),(562,91),(586,119),(563,153),(508,169),(453,151)],26,1.8,10)
paste_texture(base,rift_tex,rift_inner)

# 物体按底边排序，避免山体和树木相互盖住时层次混乱。
objects = []
labels = []

def place(im,x,y,width=None,height=None,anchor="bottom",order=None):
    sp = scaled(im,width,height)
    objects.append((float(y if order is None else order),sp,(int(x),int(y)),anchor))

def name(x,y,value,size=13,fill="#f5efd9",box=False):
    labels.append((x,y,value,size,fill,box))

# 普通山链。
for x,y,w in [(292,305,68),(349,325,62),(408,307,72),(584,315,68),(640,329,62),(696,306,70),(757,290,62)]:
    place(mountain_snow_large,x,y,w)
for x,y,w in [(735,460,72),(793,503,82),(850,557,72),(738,589,62),(865,632,58),(335,872,68),(381,902,56),(871,718,58)]:
    place(mountain_large,x,y,w)
# 龙息谷大火山、盘旋龙与焦岩。
place(volcano,790,225,108)
place(dragon,786,178,66)
name(785,246,"龙息谷",16,"#f1d1ad",True)
# 洛城南侧小山和大教堂。
place(mountain_large,485,930,100)
place(cathedral,485,883,48,order=931)
name(420,850,"洛兰大教堂",14,"#eef1df",True)

# 植被群。
tree_green = obj("Fantasy_World_vegetation",VEGETATION,1)
tree_pine = obj("Fantasy_World_vegetation",VEGETATION,6)
tree_autumn = obj("Fantasy_World_vegetation",VEGETATION,27)
tree_snow = obj("Fantasy_World_vegetation",VEGETATION,123)
tree_snow_pine = obj("Fantasy_World_vegetation",VEGETATION,129)
tree_swamp = obj("Fantasy_World_vegetation",VEGETATION,84)
tree_dead = obj("Fantasy_World_vegetation",VEGETATION,154)
tree_palm = obj("Fantasy_World_vegetation",VEGETATION,164)
for x,y,w in [(144,320,32),(174,345,28),(128,377,32),(169,405,26),(115,529,28),(155,558,30)]:
    place(tree_autumn,x,y,w)
for x,y,w in [(143,602,34),(176,578,30),(196,625,34),(134,651,28),(207,773,30),(242,805,28),(190,831,32),(263,839,26)]:
    place(tree_green,x,y,w)
for x,y,w in [(371,733,30),(404,750,34),(443,735,28),(390,783,30),(438,794,34),(465,760,26)]:
    place(tree_pine,x,y,w)
for x,y,w in [(690,680,28),(723,657,30),(712,739,26),(746,762,26)]:
    place(tree_swamp,x,y,w)
for x,y,w in [(811,770,28),(858,789,28),(866,831,26),(790,820,26)]:
    place(tree_palm,x,y,w)
for x,y,w in [(318,241,25),(348,218,27),(625,262,25),(687,338,24)]:
    place(tree_snow_pine if x%2 else tree_snow,x,y,w)
# 裂谷附近枯树。
for x,y,w in [(390,190,25),(628,242,24),(573,214,22)]:
    place(tree_dead,x,y,w)
# 灰松林少量蘑菇，不做突兀的整片蘑菇森林。
mushroom = obj("Fantasy_World_vegetation",VEGETATION,142)
place(mushroom,390,768,18)
place(mushroom,450,775,16)

# 次级聚落。
villages = [
    (355,246,"雪松村","snow"),(625,351,"冻河村","snow"),
    (145,421,"西境村","autumn"),(275,526,"麦坡村","autumn"),
    (790,526,"灰矿镇","normal"),(865,626,"黑沙村","autumn"),
    (245,696,"芦湾村","normal"),(220,806,"林语村","normal"),
    (585,626,"湖畔集","normal"),(480,806,"松口村","normal"),
    (690,756,"青禾村","normal"),(650,876,"河湾镇","normal"),
    (780,751,"稻川村","normal"),(875,806,"海田村","port"),
]
for x,y,value,kind in villages:
    sp = village_snow if kind=="snow" else village_autumn if kind=="autumn" else port if kind=="port" else village
    place(sp,x,y,38 if kind!="port" else 36)
    name(x,y+5,value,12,"#fff0c5")
# 青禾村农田。
fields = obj("Fantasy_World_Buildings",BUILDINGS,23)
place(fields,668,774,34)
place(fields,681,891,28)

# 山洞。
cave = obj("Fantasy_World_vegetation",VEGETATION,18)
ice_cave = obj("Fantasy_World_vegetation",VEGETATION,66)
mine = obj("Fantasy_World_vegetation",VEGETATION,77)
for x,y,value,kind in [(680,229,"霜牙洞","ice"),(112,477,"西风洞","normal"),(755,483,"炉心矿洞","mine"),
                       (148,768,"银潮洞","normal"),(370,706,"灰松洞","normal"),(355,868,"南岭洞","normal"),(875,704,"潮音洞","normal")]:
    place(ice_cave if kind=="ice" else mine if kind=="mine" else cave,x,y,25)
    name(x,y+4,value,12,"#e2e5d9")

# 特色地标。
place(worldtree,166,606,54)
name(166,614,"古树圣所",12,"#d4f0cf")
ruin = obj("Fantasy_World_Buildings",BUILDINGS,42)
place(ruin,351,599,34)
name(351,613,"断桥遗迹",12,"#d7e2de")
tents = obj("Fantasy_World_Buildings",BUILDINGS,39)
place(tents,319,430,34)
name(319,443,"联军残营",12,"#f0d8b7")
tower_sheet = Image.open(CHARS / "!Overworld_towers.png").convert("RGBA")
watchtower = trim(tower_sheet.crop((0,0,48,96)))
place(watchtower,710,380,28)
name(710,391,"东隘哨塔",12,"#d7e2de")
# 裂谷黑塔、紫水晶与黑云位置（黑云由序言雾气继续表现）。
place(dark_tower,610,210,24)
name(615,207,"裂谷黑塔",12,"#e1c4ed",True)
purple_crystal = obj("Fantasy_World_vegetation",VEGETATION,99)
place(purple_crystal,580,202,19)
place(purple_crystal,630,224,16)
# 冰湖遗迹。
place(ice_cave,458,260,28)
place(obj("Fantasy_World_vegetation",VEGETATION,112),438,254,18)
name(455,275,"冰湖遗迹",12,"#e4f2ef",True)
# 巨像山遗迹与支路。
place(giant_statue,700,600,82)
name(700,608,"巨像山遗迹",12,"#e3ddc9",True)
# 和之国神樱。
place(pink_tree,785,846,49)
name(785,850,"神樱",12,"#f2cfda",True)
# 穗川上游瀑布，使用装饰表中的真实瀑布帧。
deco = Image.open(CHARS / "!Overworld_decoration.png").convert("RGBA")
waterfall = trim(deco.crop((0,48,48,144)))
place(waterfall,790,590,22)

# 桥梁全部使用素材木桥/石桥。
bridge_sprite = obj("Fantasy_World_Buildings",BUILDINGS,2)
stone_bridge = obj("Fantasy_World_Buildings",BUILDINGS,9)

def bridge(x,y,length,width,angle=0,stone=False):
    sp = scaled(stone_bridge if stone else bridge_sprite,width,length)
    sp = sp.rotate(angle,expand=True,resample=Image.Resampling.NEAREST)
    objects.append((float(y)+20,sp,(int(x),int(y)),"center"))

bridge(566,575,66,20,90)
bridge(395,605,34,16,-43)
bridge(539,650,38,16,43)
bridge(598,866,36,17,90,True)
bridge(807,537,30,14,-35)
bridge(867,815,32,14,35)

# 先放低矮道路设施，再放建筑山体。
for _,sp,(x,y),anchor in sorted(objects,key=lambda o:o[0]):
    if anchor=="center":
        pos=(x-sp.width//2,y-sp.height//2)
    else:
        pos=(x-sp.width//2,y-sp.height)
    base.paste(sp,pos,sp)

# 地名只烘焙新增地点；国名、主城名与交互仍由 prologue.gd 负责。
draw = ImageDraw.Draw(base)
for x,y,value,size,fill,boxed in labels:
    text(draw,(x,y),value,size,fill,box=boxed)
text(draw,(294,619),"银沙河",12,"#c5e4e8")
text(draw,(610,800),"洛兰河",12,"#c5e4e8")
text(draw,(804,704),"穗川",12,"#c5e4e8")
text(draw,(428,231),"冰镜湖",12,"#edf7f3")
text(draw,(836,650),"黑沙荒地",13,"#ddd2b8")
text(draw,(702,665),"穗川湿地",12,"#d4e1c8")

# 保存无主城标记的游戏底图。
base.save(OUT / "continent_winlu.png")

# 独立主城标记供 Godot 交互层使用。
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
for filename,im in marker_data.items():
    trim(im).save(MARKERS / f"{filename}.png")

# 审核预览：坐标与 prologue.gd 的 CITIES / PLACES 保持一致。
preview = base.copy()
preview_cities = [
    ("fortress_snow",483,348,80,"霜冕城",False),
    ("city_ruin",190,450,60,"低堡城",False),
    ("fortress_dark",872,360,62,"炉心城",False),
    ("port",108,655,58,"白港",False),
    ("academy",487,598,62,"弥朗",True),
    ("forest",434,746,52,"灰松林",False),
    ("city",511,836,64,"洛城",False),
    ("japanese",864,854,62,"穗城",False),
]
for filename,x,y,w,value,centered in preview_cities:
    im = Image.open(MARKERS / f"{filename}.png").convert("RGBA")
    sp = scaled(im,w)
    py = y-sp.height//2 if centered else y-sp.height
    preview.paste(sp,(x-sp.width//2,py),sp)
pd = ImageDraw.Draw(preview)
for x,y,value in [(560,300,"诺瓦帝国"),(270,430,"瓦伦公国"),(780,340,"斯卡德公国"),
                  (200,640,"银辉联邦"),(630,810,"圣洛兰王国"),(780,870,"和之国")]:
    text(pd,(x,y),value,25,"#f3efdf")
for _,x,y,w,value,centered in preview_cities:
    text(pd,(x,y+22),value,16,"#fff2c2",box=True)
preview.save(ROOT / "tools" / "continent-winlu-preview.png")
print(OUT / "continent_winlu.png")
print(ROOT / "tools" / "continent-winlu-preview.png")
