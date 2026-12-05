from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import math

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "tools" / "continent-redesign-sketch-v9.png"
FONT = ROOT / "tools" / ".cache" / "msyh.ttc"
W = H = 1024
img = Image.new("RGB", (W, H), "#284f65")
d = ImageDraw.Draw(img)

def font(size):
    return ImageFont.truetype(str(FONT), size)

def text(draw, xy, value, size=14, fill="#fff4d7", stroke=2, anchor="mm"):
    draw.text(xy, value, font=font(size), fill=fill, anchor=anchor,
              stroke_width=stroke, stroke_fill="#17272a")

def box_label(draw, xy, value, size=17, fill="#fff7df", bg="#17272add"):
    f = font(size)
    b = draw.textbbox(xy, value, font=f, anchor="mm", stroke_width=1)
    draw.rounded_rectangle((b[0]-6,b[1]-3,b[2]+6,b[3]+4),radius=4,fill=bg)
    draw.text(xy,value,font=f,fill=fill,anchor="mm")

def dashed(draw, points, fill, width=3, dash=11, gap=7):
    for a,b in zip(points,points[1:]):
        dx,dy=b[0]-a[0],b[1]-a[1]
        length=math.hypot(dx,dy)
        if not length:
            continue
        pos=0
        while pos<length:
            end=min(pos+dash,length)
            draw.line([(a[0]+dx*pos/length,a[1]+dy*pos/length),
                       (a[0]+dx*end/length,a[1]+dy*end/length)],fill=fill,width=width)
            pos+=dash+gap

def tree(draw,x,y,s=1,color="#315f42",autumn=False,snow=False):
    if snow:
        color="#9ebbb6"
    elif autumn:
        color="#a56d3e"
    draw.rectangle((x-2*s,y+6*s,x+2*s,y+13*s),fill="#514736")
    draw.polygon([(x,y-12*s),(x-10*s,y+7*s),(x+10*s,y+7*s)],fill=color,outline="#29483a")
    draw.polygon([(x,y-4*s),(x-12*s,y+12*s),(x+12*s,y+12*s)],fill=color,outline="#29483a")
    if snow:
        draw.line([(x-7*s,y+3*s),(x,y-7*s),(x+7*s,y+3*s)],fill="#e3ece7",width=max(1,int(2*s)))

def mountain(draw,x,y,s=1,snow=False,desert=False):
    c="#a18a62" if desert else ("#7e898c" if snow else "#766f60")
    draw.polygon([(x-22*s,y+18*s),(x,y-23*s),(x+24*s,y+18*s)],fill=c,outline="#4a4d48")
    draw.polygon([(x,y-23*s),(x-8*s,y-6*s),(x-1*s,y-9*s),(x+6*s,y-3*s),(x+9*s,y-7*s)],
                 fill="#e5ece7" if snow else ("#c6ad7e" if desert else "#aaa58f"))
    draw.line([(x,y-22*s),(x+4*s,y+16*s)],fill="#5d5f55",width=max(1,int(2*s)))

def house(draw,x,y,main=False,snow=False,desert=False,port=False):
    k=1.15 if main else 0.72
    roof="#e8eee7" if snow else ("#c6a56a" if desert else ("#edcf88" if main else "#c58d55"))
    wall="#c5d5d0" if snow else ("#b69b70" if desert else "#ddd1ae")
    if port:
        draw.polygon([(x-13*k,y+7*k),(x+13*k,y+7*k),(x+8*k,y+13*k),(x-8*k,y+13*k)],fill="#b9c6c1",outline="#26343a")
        draw.line((x,y-14*k,x,y+7*k),fill="#eee6ce",width=max(2,int(3*k)))
        draw.polygon([(x+2*k,y-12*k),(x+12*k,y-3*k),(x+2*k,y-3*k)],fill=roof,outline="#26343a")
        return
    draw.polygon([(x-14*k,y-2*k),(x,y-15*k),(x+14*k,y-2*k)],fill=roof,outline="#26343a")
    draw.rectangle((x-10*k,y-2*k,x+10*k,y+11*k),fill=wall,outline="#26343a",width=max(1,int(2*k)))
    draw.rectangle((x-2*k,y+3*k,x+2*k,y+11*k),fill="#514839")
    if main:
        draw.rectangle((x-18*k,y-8*k,x-13*k,y+10*k),fill=wall,outline="#26343a")
        draw.polygon([(x-19*k,y-8*k),(x-15.5*k,y-17*k),(x-12*k,y-8*k)],fill=roof,outline="#26343a")

def cave(draw,x,y,snow=False):
    c="#859796" if snow else "#736c5c"
    draw.polygon([(x-13,y+8),(x-10,y-5),(x,y-14),(x+11,y-5),(x+14,y+8)],fill=c,outline="#343a38")
    draw.pieslice((x-7,y-7,x+7,y+12),180,360,fill="#202a2c")
    draw.rectangle((x-7,y+2,x+7,y+9),fill="#202a2c")

def landmark(draw,x,y,kind="tower"):
    if kind=="tree":
        draw.rectangle((x-3,y+2,x+3,y+15),fill="#62503b")
        for ox,oy,r in [(-7,-3,9),(5,-6,10),(0,-14,10)]:
            draw.ellipse((x+ox-r,y+oy-r,x+ox+r,y+oy+r),fill="#3d8060",outline="#254d3d")
    elif kind=="ruin":
        draw.line((x-12,y+8,x+12,y-8),fill="#a9aaa0",width=4)
        draw.line((x-11,y-7,x+11,y+7),fill="#777e7b",width=3)
        draw.rectangle((x-13,y-12,x-8,y+12),fill="#b8b9aa",outline="#4c5452")
    elif kind=="camp":
        draw.polygon([(x-13,y+9),(x-5,y-10),(x+3,y+9)],fill="#b7a27b",outline="#4a453b")
        draw.polygon([(x+1,y+9),(x+8,y-7),(x+15,y+9)],fill="#8c795e",outline="#4a453b")
    else:
        draw.rectangle((x-6,y-14,x+6,y+12),fill="#9da69f",outline="#36423f")
        draw.polygon([(x-8,y-14),(x,y-23),(x+8,y-14)],fill="#637b77",outline="#36423f")
        draw.rectangle((x-2,y+3,x+2,y+12),fill="#3d423c")

def village(draw,x,y,name,snow=False,desert=False,port=False,dy=24):
    house(draw,x,y,False,snow,desert,port)
    text(draw,(x,y+dy),name,13,"#fff0c5",2)

def cave_point(draw,x,y,name,snow=False,dy=23):
    cave(draw,x,y,snow)
    text(draw,(x,y+dy),name,13,"#e2e5d9",2)

def road(draw,points,minor=False):
    if minor:
        dashed(draw,points,"#b7a878",2,7,5)
    else:
        draw.line(points,fill="#596044",width=7,joint="curve")
        draw.line(points,fill="#c5b781",width=3,joint="curve")

def bridge(draw,a,b):
    # 桥沿道路方向跨过水面，木板纹理与道路方向垂直。
    dx,dy=b[0]-a[0],b[1]-a[1]
    length=max(1.0,math.hypot(dx,dy))
    nx,ny=-dy/length,dx/length
    draw.line([a,b],fill="#3c382e",width=15)
    draw.line([a,b],fill="#bda774",width=10)
    steps=max(2,int(length/6))
    for i in range(steps+1):
        t=i/steps
        x=a[0]+dx*t
        y=a[1]+dy*t
        draw.line([(x-nx*6,y-ny*6),(x+nx*6,y+ny*6)],fill="#66533a",width=2)

def river(draw,points,width=13):
    draw.line(points,fill="#b0b78e",width=width+7,joint="curve")
    draw.line(points,fill="#4d8396",width=width,joint="curve")

# 海陆轮廓。
land=[(87,263),(140,195),(255,157),(347,92),(445,73),(513,45),(603,71),(689,83),
      (769,132),(851,176),(900,249),(932,325),(910,390),(953,477),(924,560),(940,645),
      (897,702),(927,782),(880,833),(889,900),(806,922),(743,964),(650,937),(590,959),
      (520,927),(454,953),(386,915),(300,920),(249,865),(174,849),(142,790),(93,750),
      (110,680),(65,610),(91,534),(61,455),(96,391),(69,327)]
mask=Image.new("L",(W,H),0)
ImageDraw.Draw(mask).polygon(land,fill=255)
base=Image.new("RGB",(W,H),"#78965b")
img.paste(base,(0,0),mask)

# 北境雪原。
snow_img=Image.new("RGB",(W,H),"#cbd7d1")
sm=Image.new("L",(W,H),0)
ImageDraw.Draw(sm).polygon([(0,0),(1024,0),(1024,320),(900,356),(824,342),(744,391),(660,368),
                           (580,405),(510,370),(438,402),(360,360),(284,383),(210,338),(122,365),(0,335)],fill=255)
sm=Image.composite(sm,Image.new("L",(W,H),0),mask)
img.paste(snow_img,(0,0),sm)
d=ImageDraw.Draw(img)

# 东部高地、黑沙荒地、洛兰农田平原、和之国湿地。
d.polygon([(680,344),(794,292),(905,337),(910,432),(939,492),(905,573),(921,642),(857,681),
           (786,626),(749,549),(686,492),(663,409)],fill="#96916d")
d.polygon([(809,526),(883,512),(924,560),(915,638),(867,673),(815,641),(785,585)],fill="#615f58")
d.polygon([(315,659),(409,620),(524,650),(627,625),(742,672),(813,732),(849,900),(741,944),
           (645,917),(579,939),(504,908),(421,929),(341,881),(276,814)],fill="#8aa662")
d.polygon([(674,624),(735,601),(803,631),(843,690),(815,745),(759,770),(695,725),(660,674)],fill="#718d63")

# 中央湖、湖岛与南方小湖泊；北境只保留结冰水面。
lake=[(398,540),(434,512),(493,505),(548,518),(589,548),(600,591),(571,625),(518,648),
      (458,637),(411,608),(386,573)]
d.polygon(lake,fill="#4d8295",outline="#b1b78c")
island=[(466,559),(487,544),(516,549),(536,568),(530,594),(504,606),(476,594),(459,577)]
d.polygon(island,fill="#78965b",outline="#b1b78c")
for box in [(300,690,342,717),(709,672,750,699),(811,739,846,760)]:
    d.ellipse(box,fill="#548a96",outline="#a9b28b")
# 北境没有河流，雪水封在冰镜湖和一处小冰池中。
ice_lake=[(383,219),(407,198),(449,198),(477,216),(470,244),(445,260),(405,255),(379,239)]
d.polygon(ice_lake,fill="#a8cbd1",outline="#e3efec")
d.line([(403,211),(421,226),(414,244)],fill="#d9e8e7",width=2)
d.line([(445,207),(438,225),(455,239)],fill="#d9e8e7",width=2)
text(d,(428,231),"冰镜湖",13,"#edf7f3",2)
d.ellipse((663,260,705,282),fill="#a8cbd1",outline="#e3efec")

# 河网只保留银沙河、洛兰河、穗川，不画标注出的两条小支流。
river(d,[(407,583),(365,598),(327,625),(276,638),(230,659),(177,674),(111,688)],14)
river(d,[(529,635),(550,685),(582,735),(574,795),(599,849),(597,906),(611,947)],13)
river(d,[(797,545),(776,596),(755,647),(774,701),(790,753),(836,797),(910,824)],12)

# 山体：北境山链、斯卡德矿山、南岭和海岸断崖。
# 东北龙息谷：雪原中的裸露焦岩谷地，不产生新的水道。
d.polygon([(715,175),(760,145),(815,165),(855,195),(835,230),(775,240),(725,215)],fill="#777b78",outline="#a9b4ae")
d.line([(758,190),(778,204),(798,188),(820,207)],fill="#aa7959",width=2)
mountain(d,735,198,0.75,False)
mountain(d,835,205,0.75,False)
for x,y,s in [(292,285,1.0),(349,305,0.9),(408,286,1.05),(584,295,1.0),(640,309,0.9),(696,286,1.05),(757,270,0.9)]:
    mountain(d,x,y,s,True)
for x,y,s in [(735,438,0.9),(793,480,1.1),(850,535,0.9),(738,567,0.8),(865,610,0.75)]:
    mountain(d,x,y,s,False)
for x,y,s in [(335,850,0.9),(381,880,0.75),(871,696,0.75)]:
    mountain(d,x,y,s,False)
# 洛城南偏西的小山，山顶留给洛兰大教堂。
mountain(d,485,905,1.25,False)
# 黑沙荒地的石柱。
for x,y in [(846,568),(883,594),(827,621)]:
    d.rectangle((x-5,y-12,x+5,y+9),fill="#a28b62",outline="#514b40")
    d.rectangle((x-8,y+8,x+8,y+13),fill="#8c7758")

# 裂谷：熔岩、紫雾、暗云在正式图中使用动画素材。
for box,color in [((389,68,617,190),"#747d84"),((405,79,602,179),"#3c3b50"),((425,91,583,166),"#4c346d"),((447,105,562,153),"#8147a0")]:
    d.ellipse(box,fill=color,outline="#252733",width=2)
d.line([(505,90),(492,120),(514,131),(500,163)],fill="#e193c5",width=4)
box_label(d,(505,211),"北境大裂谷",19,"#ead5ff")

# 植被带：雪林、瓦伦秋林、银辉古林、灰松林、湿地与和之国海岸。
for x,y,s in [(318,215,.8),(348,192,.85),(625,237,.8),(687,313,.75)]:
    tree(d,x,y,s,snow=True)
for x,y,s in [(144,292,.9),(174,318,.8),(128,350,.9),(169,381,.75),(115,502,.85),(155,534,.9)]:
    tree(d,x,y,s,autumn=True)
for x,y,s in [(143,574,1),(176,552,.9),(196,599,1),(134,626,.85),(207,744,.9),(242,778,.85),(190,803,.95),(263,813,.8)]:
    tree(d,x,y,s,"#2e654b")
for x,y,s in [(371,704,.9),(404,720,1),(443,707,.85),(390,755,.9),(438,764,1),(465,733,.8)]:
    tree(d,x,y,s,"#2f6042")
for x,y,s in [(690,650,.75),(723,627,.8),(712,711,.75),(746,735,.75)]:
    tree(d,x,y,s,"#416b4c")
for x,y,s in [(811,740,.8),(858,759,.8),(866,803,.75),(790,793,.75)]:
    tree(d,x,y,s,"#39704f")
# 农田色块只用于说明青禾村与河湾镇的聚落逻辑。
for x,y in [(654,742),(675,748),(636,765),(664,875),(686,882)]:
    d.rectangle((x-13,y-7,x+13,y+7),fill="#b8ad61",outline="#7c7f4f")
    for off in (-6,0,6):
        d.line((x+off,y-5,x+off,y+5),fill="#d2c478",width=1)

# 道路全部绕湖，先到东南岸的湖畔集；弥朗只经一座短桥进出。
road(d,[(483,349),(440,410),(385,465),(365,525),(380,590),(430,640),(470,650),(510,665),(585,610)])
road(d,[(202,449),(303,485),(350,500),(365,525)])
road(d,[(835,369),(724,447),(665,485),(635,530),(620,565),(596,575),(585,610)])
# 灰松林来路在（470,650）汇入西侧主路，之后只共用一条线。
road(d,[(424,745),(470,650)])
road(d,[(479,806),(540,850),(675,866),(825,850)])
road(d,[(135,685),(273,645),(340,640),(390,625),(430,640)])
# 弥朗桥：岛上道路只到桥西，桥东接湖畔集，不再画穿湖公路。
road(d,[(500,575),(535,575)])
d.rectangle((535,568,598,582),fill="#594c39",outline="#2e3735")
for bx in range(538,598,7):
    d.line((bx,569,bx,581),fill="#c0aa7a",width=4)
d.line((535,568,598,568),fill="#302f2a",width=2)
d.line((535,582,598,582),fill="#302f2a",width=2)
road(d,[(598,575),(585,610)])
text(d,(566,553),"弥朗桥",12,"#f1dfae",2)
# 次级道路。
for pts in [[(483,349),(433,288),(355,230)],[(483,349),(552,349),(625,335),(710,360)],
            [(202,449),(151,427),(145,405)],[(202,449),(245,482),(275,510)],
            [(835,369),(805,435),(790,510)],[(790,510),(824,558),(865,610)],
            [(135,685),(190,682),(245,680)],[(245,680),(235,735),(220,790)],
            [(424,745),(453,770),(480,790)],[(540,850),(592,863),(650,860)],
            [(540,850),(600,866),(650,860),(665,815),(690,740)],[(675,866),(734,817),(780,735)],
            [(825,850),(851,824),(875,790)],[(540,850),(525,875),(510,890),(485,876)],
            [(625,335),(680,285),(735,255),(785,225)]]:
    road(d,pts,True)
# 所有道路跨河处统一补桥；青禾村支路改为共用洛兰桥。
bridge(d,(384,594),(406,616))
text(d,(405,589),"银沙桥",11,"#f1dfae",2)
bridge(d,(526,662),(552,638))
text(d,(551,677),"南汀桥",11,"#f1dfae",2)
bridge(d,(582,866),(615,866))
text(d,(598,843),"洛兰桥",11,"#f1dfae",2)
bridge(d,(798,524),(817,550))
bridge(d,(856,830),(879,801))
# 开局路线不绕到弥朗，直接从灰松林去洛城。
d.line([(424,745),(479,806),(540,850)],fill="#f0d176",width=5,joint="curve")

# 战线与营地。
front=[(154,430),(244,421),(333,434),(422,425),(511,438),(601,426),(691,439),(782,424),(872,435)]
dashed(d,front,"#9e4b48",4,13,8)
box_label(d,(530,463),"当前僵持战线",16,"#ffd6c9","#5d2929dd")

# 国家名。
text(d,(650,249),"诺瓦帝国",26,"#f1f2e9",3)
box_label(d,(650,279),"魔族占领",14,"#e1c4ed","#4b315ddd")
text(d,(249,355),"瓦伦公国",24,"#f1eddf",3)
box_label(d,(249,385),"魔族占领",14,"#e1c4ed","#4b315ddd")
text(d,(790,288),"斯卡德公国",24,"#f1eddf",3)
box_label(d,(790,317),"魔族附庸",14,"#e1c4ed","#4b315ddd")
text(d,(272,575),"银辉联邦",24)
text(d,(657,704),"圣洛兰王国",23)
text(d,(824,782),"和之国",23)
text(d,(622,585),"中央湖区",15,"#d9e7d3",2)
text(d,(836,650),"黑沙荒地",15,"#ddd2b8",2)
text(d,(702,665),"穗川湿地",14,"#d4e1c8",2)

# 主城与原有地点。
house(d,483,349,True,True)
box_label(d,(483,389),"霜冕城",17)
house(d,202,449,True)
box_label(d,(202,489),"低堡城",17)
house(d,835,369,True,False,True)
box_label(d,(835,409),"炉心城",17)
house(d,135,685,True,port=True)
box_label(d,(135,724),"白港",17)
house(d,500,568,True)
box_label(d,(500,614),"弥朗",17)
tree(d,424,742,1.15,"#244f3b")
tree(d,438,748,.8,"#386c48")
box_label(d,(424,789),"灰松林",17)
# 洛兰大教堂立在洛城南偏西的小山顶，正式图替换为 Overworld 大教堂素材。
d.rectangle((467,849,503,876),fill="#d9d9ca",outline="#36423f",width=2)
d.polygon([(466,850),(485,835),(504,850)],fill="#7c98a0",outline="#36423f")
for tx in (462,499):
    d.rectangle((tx,840,tx+9,876),fill="#c8d0c7",outline="#36423f")
    d.polygon([(tx-2,840),(tx+4,821),(tx+11,840)],fill="#6f8c94",outline="#36423f")
d.rectangle((479,832,491,854),fill="#d9d9ca",outline="#36423f")
d.polygon([(477,832),(485,814),(493,832)],fill="#86a3aa",outline="#36423f")
d.pieslice((480,860,490,876),180,360,fill="#4a5150")
for wx in (466,482,502):
    d.rectangle((wx,854,wx+3,861),fill="#e6c980")
d.line((461,828,474,840),fill="#d9d9ca",width=1)
box_label(d,(420,850),"洛兰大教堂",14,"#eef1df")
house(d,540,850,True)
box_label(d,(560,895),"洛城",17,"#fff0b0")
house(d,825,850,True)
box_label(d,(825,895),"穗城",17)

# 次级聚落：每国至少两处，中央湖区和灰松林入口各一处。
village(d,355,230,"雪松村",True)
village(d,625,335,"冻河村",True)
village(d,145,405,"西境村")
village(d,275,510,"麦坡村")
village(d,790,510,"灰矿镇")
village(d,865,610,"黑沙村",False,True)
village(d,245,680,"芦湾村")
village(d,220,790,"林语村")
village(d,585,610,"湖畔集")
village(d,480,790,"松口村",dy=22)
village(d,690,740,"青禾村")
village(d,650,860,"河湾镇")
village(d,780,735,"稻川村")
village(d,875,790,"海田村",port=True)

# 山洞：贴近对应山体、森林或海岸。
cave_point(d,680,213,"霜牙洞",True)
cave_point(d,112,461,"西风洞")
cave_point(d,755,467,"炉心矿洞")
cave_point(d,148,752,"银潮洞")
cave_point(d,370,690,"灰松洞")
cave_point(d,355,852,"南岭洞")
cave_point(d,875,688,"潮音洞")

# 特色地标和战争遗迹。
landmark(d,166,586,"tree")
text(d,(166,616),"古树圣所",13,"#d4f0cf")
landmark(d,351,583,"ruin")
text(d,(351,609),"断桥遗迹",13,"#d7e2de")
landmark(d,319,414,"camp")
text(d,(319,440),"联军残营",13,"#f0d8b7")
landmark(d,710,360,"tower")
text(d,(710,388),"东隘哨塔",13,"#d7e2de")
# 龙息谷地标：草图用剪影标位，正式图使用素材包中的龙与焦岩。
d.polygon([(785,174),(765,152),(769,172),(748,178),(770,184),(780,181),
           (785,194),(791,181),(802,184),(822,178),(801,172),(805,152)],fill="#3d3438",outline="#c0a58d")
d.ellipse((780,167,791,190),fill="#493b3b",outline="#c0a58d")
d.line([(787,187),(799,198),(812,194)],fill="#493b3b",width=4)
text(d,(785,225),"龙息谷",16,"#f0d0b0",2)

# 河流名称。
text(d,(294,619),"银沙河",13,"#c5e4e8",2)
text(d,(610,800),"洛兰河",13,"#c5e4e8",2)
text(d,(804,704),"穗川",13,"#c5e4e8",2)

# 标题、图例与方位。
d.rounded_rectangle((18,16,420,79),radius=8,fill="#142d3add")
d.text((31,24),"灰烬远征｜大陆地点与地貌草图",font=font(23),fill="#f2e7c9")
d.text((32,54),"主城＋次级聚落＋洞穴＋河网 · 非最终美术",font=font(14),fill="#aac5ca")
d.rounded_rectangle((18,93,190,201),radius=7,fill="#142d3add")
d.text((30,103),"图例",font=font(16),fill="#f2e7c9")
house(d,40,137)
d.text((58,130),"村庄／聚落",font=font(13),fill="#e8e4cf")
cave(d,40,169)
d.text((58,161),"山洞",font=font(13),fill="#e8e4cf")
landmark(d,40,197,"tower")
d.text((58,189),"地标／遗迹",font=font(13),fill="#e8e4cf")
text(d,(958,69),"北",20)
d.polygon([(958,38),(950,56),(966,56)],fill="#f2e7c9")
box_label(d,(832,972),"亮线：灰松林 → 洛城开局路线",14,"#f0d176","#142d3add")

# 输出放大版，方便审核小地名。
img=img.resize((1536,1536),Image.Resampling.LANCZOS)
img.save(OUT)
print(OUT)
