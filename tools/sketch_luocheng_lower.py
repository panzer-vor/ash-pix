# 洛城下层区布局草图 v2（平面，提交审核用）
# 保留：下水道、小巷（含打斗声触发）。其余位置全部重新排。
from PIL import Image, ImageDraw, ImageFont

W, H = 1500, 2160
MAP_W, MAP_H = 1400, 1500          # 下城区范围；南面墙 + 上城区/宫殿为封锁区
img = Image.new("RGB", (W, H), (42, 40, 36))
d = ImageDraw.Draw(img)

FONT = r"D:\KimiData\daimon-share\daimon\runtime\python\fonts\NotoSansSC-Regular.ttf"
FONT_B = r"D:\KimiData\daimon-share\daimon\runtime\python\fonts\NotoSansSC-Bold.ttf"
f_title = ImageFont.truetype(FONT_B, 34)
f_label = ImageFont.truetype(FONT_B, 26)
f_small = ImageFont.truetype(FONT, 22)
f_tiny = ImageFont.truetype(FONT, 18)

EDGE = (240, 222, 178)
STREET = (150, 136, 112)
PLAZA = (168, 152, 124)
LOCK = (90, 86, 110)

def rect(r, fill, outline=EDGE, wdt=3):
    d.rectangle(r, fill=fill, outline=outline, width=wdt)

def label(r, text, sub=None, fill=(240, 234, 216)):
    x0, y0, x1, y1 = r
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    lines = [text] + ([sub] if sub else [])
    total = len(lines) * 30 - 6
    y = cy - total // 2
    for i, t in enumerate(lines):
        fnt = f_label if i == 0 else f_small
        bb = d.textbbox((0, 0), t, font=fnt)
        d.text((cx - (bb[2] - bb[0]) // 2, y), t, font=fnt, fill=fill)
        y += 30

# ---------- 地图外框与道路 ----------
d.rectangle((40, 40, 40 + MAP_W, 40 + MAP_H), outline=EDGE, width=4)          # 下城区边界
# 主街（北段 + 南段），一条直街保留但中段让位给广场
rect((500, 40, 860, 780), STREET, None)
rect((500, 1090, 860, 1500), STREET, None)
# 中央广场（主街中段放宽成广场）
rect((360, 740, 900, 1130), PLAZA, EDGE)
# 东西横街：基地 — 广场 — 工会 连成环线
rect((180, 1180, 1240, 1300), STREET, None)
# 北面出城口
rect((520, 40, 840, 130), (170, 154, 126), EDGE)
label((520, 40, 840, 130), "北门 · 出城")

# ---------- 广场内容物 ----------
d.ellipse((594, 894, 686, 986), fill=(120, 132, 138), outline=EDGE, width=3)   # 喷泉
d.ellipse((624, 924, 656, 956), fill=(84, 150, 170))
label((594, 894, 686, 986), "", None)
d.text((700, 910), "喷泉", font=f_tiny, fill=(240, 234, 216))
for hx0, hy0, hx1, hy1 in ((400, 780, 470, 850), (760, 1040, 830, 1110)):     # 集市摊位
    rect((hx0, hy0, hx1, hy1), (140, 96, 66), EDGE, 2)
d.text((478, 782), "集市摊位", font=f_tiny, fill=(240, 234, 216))
rect((520, 760, 620, 792), (110, 84, 52), EDGE, 2)                            # 公告板
d.text((520, 800), "公告板", font=f_tiny, fill=(240, 234, 216))
label((360, 740, 900, 1130), "", None)
d.text((390, 1080), "中央广场（以后站人/接任务）", font=f_small, fill=(240, 234, 216))

# ---------- 保留区（不动） ----------
rect((40, 160, 340, 340), (58, 84, 78));  label((40, 160, 340, 340), "下水道", "保留不动")
rect((160, 560, 460, 680), (48, 44, 62)); label((160, 560, 460, 680), "小巷", "保留·路过有打斗声")
rect((40, 500, 180, 700), (34, 30, 44))                                        # 小巷暗巷尾

# ---------- 重新排布的功能建筑 ----------
rect((940, 200, 1300, 380), (66, 58, 88)); label((940, 200, 1300, 380), "黑市", "以后再开")
rect((940, 660, 1300, 840), (104, 84, 60)); label((940, 660, 1300, 840), "武器店", "以后再开")
rect((940, 1120, 1320, 1400), (148, 96, 60)); label((940, 1120, 1320, 1400), "佣兵工会", "交任务·横街东口")
rect((40, 1120, 360, 1400), (116, 84, 66)); label((40, 1120, 360, 1400), "灰烬团基地", "横街西口")

# ---------- 填充民居（体量/朝向有变化，不再是一排方块） ----------
houses = [
    ((220, 380, 420, 520), "民居"),
    ((940, 420, 1180, 560), "民居"),
    ((1196, 440, 1320, 580), "民居"),
    ((200, 900, 340, 1060), "民居"),
    ((60, 1420, 300, 1500), "民居"),
    ((960, 900, 1180, 1060), "民居"),
    ((1180, 920, 1320, 1060), "民居"),
    ((340, 1420, 560, 1500), "民居"),
    ((560, 1420, 800, 1500), "民居"),
    ((820, 1420, 1060, 1500), "民居"),
]
for r, t in houses:
    rect(r, (94, 82, 70), (200, 186, 150), 2)
    label(r, t)

# ---------- 南面封锁区 ----------
d.rectangle((40, 1540, 1440, 1720), fill=(110, 104, 92), outline=(220, 216, 205), width=3)
label((40, 1540, 1440, 1720), "上城区", "目前进不去")
d.rectangle((190, 1760, 1290, 1900), fill=LOCK, outline=(220, 216, 205), width=3)
label((190, 1760, 1290, 1900), "宫殿", "目前进不去")
d.rectangle((40, 1500, 1440, 1540), fill=(36, 32, 30))                        # 城墙
d.rectangle((600, 1496, 760, 1544), fill=(92, 64, 40), outline=EDGE, width=2) # 城门（关）
d.text((600, 1550), "城门（关）", font=f_tiny, fill=(240, 234, 216))

# ---------- 推荐动线 ----------
route = [(680, 70), (680, 760), (712, 900), (680, 1090), (680, 1240), (1140, 1240)]
d.line(route, fill=(244, 205, 80), width=5)
d.line([(680, 1240), (200, 1240)], fill=(244, 205, 80), width=5)
for p in route + [(200, 1240)]:
    d.ellipse((p[0] - 6, p[1] - 6, p[0] + 6, p[1] + 6), fill=(244, 205, 80))
d.text((700, 1216), "推荐动线：北门→广场→工会/基地", font=f_tiny, fill=(244, 205, 80))

# ---------- 标题与说明 ----------
d.text((40, 4), "洛城 · 下层区 布局草图 v2", font=f_title, fill=(240, 234, 216))
notes = [
    "改动要点：",
    "1. 主街不变，但中段放宽成中央广场：喷泉 + 集市摊位 + 公告板，作为以后站人/发任务的枢纽",
    "2. 新增东西横街，把基地（西）和工会（东）串成环线，不用来回走长街",
    "3. 工会、基地都挪到横街两端，交任务动线最短；黑市/武器店留在东侧原顺序",
    "4. 民居换成大小不一、错缝排列的体量，街道有了转折和遮挡，不再一眼望到底",
    "5. 南面加一道关闭的城门（纯视觉），暗示以后开上城区",
    "保留不动：下水道（西北）、小巷（中西，含打斗声触发点）",
]
y = 1920
for n in notes:
    d.text((40, y), n, font=f_small if not n.endswith("：") else f_label, fill=(216, 208, 188))
    y += 34

out = r"D:\workspace\wuqi-pixel\docs\luocheng-lower-sketch-v2.png"
img.save(out)
print("saved", out)
