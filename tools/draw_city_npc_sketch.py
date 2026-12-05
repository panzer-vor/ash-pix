from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(r"D:\workspace\wuqi-pixel")
OUT = ROOT / "docs" / "lower_city_npc_layout_v5.png"
W, H = 1700, 1400
S = 0.65
OX, OY = 34, 92

img = Image.new("RGB", (W, H), "#202522")
d = ImageDraw.Draw(img)

FONT_PATH = r"C:\Windows\Fonts\msyh.ttc"
FONT_BOLD = r"C:\Windows\Fonts\msyhbd.ttc"

def font(size, bold=False):
    path = FONT_BOLD if bold and Path(FONT_BOLD).exists() else FONT_PATH
    return ImageFont.truetype(path, size)

F_TITLE = font(38, True)
F_SUB = font(20)
F_MAP = font(17, True)
F_SMALL = font(15)
F_NUM = font(17, True)
F_LEGEND = font(21, True)
F_BODY = font(18)
F_COORD = font(14)


def p(x, y):
    return (OX + x * S, OY + y * S)


def box(rect):
    x, y, w, h = rect
    a = p(x, y)
    b = p(x + w, y + h)
    return (a[0], a[1], b[0], b[1])


def center_text(rect, text, color="#e8e0cc", f=F_MAP):
    a = box(rect)
    bb = d.textbbox((0, 0), text, font=f)
    x = (a[0] + a[2] - (bb[2] - bb[0])) / 2
    y = (a[1] + a[3] - (bb[3] - bb[1])) / 2 - 2
    d.text((x, y), text, font=f, fill=color)


def dashed_line(points, fill, width=2, dash=8):
    for a, b in zip(points, points[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = (dx * dx + dy * dy) ** 0.5
        if length == 0:
            continue
        ux, uy = dx / length, dy / length
        at = 0
        while at < length:
            end = min(at + dash, length)
            d.line((a[0] + ux * at, a[1] + uy * at,
                    a[0] + ux * end, a[1] + uy * end), fill=fill, width=width)
            at += dash * 1.7


# Header
d.text((34, 24), "洛城·下城区  NPC 布局草图 v5", font=F_TITLE, fill="#f1e7ce")
d.text((610, 42), "入城主路直通广场｜小巷为主路左侧分支", font=F_SUB, fill="#aeb8aa")

# Map base and north marker
map_bounds = box((0, 0, 1400, 1920))
d.rectangle(map_bounds, fill="#31352f", outline="#798071", width=2)
d.text((44, 100), "N", font=F_LEGEND, fill="#f1e7ce")
d.polygon([(57, 128), (48, 146), (66, 146)], fill="#f1e7ce")

# Central north-south spine. The weapon shop is moved out of this corridor.
regions = [
    ((480, 0, 320, 100), "#58564e"),
    ((560, 0, 200, 1510), "#58564e"),
    ((40, 400, 1320, 140), "#58564e"),
    ((180, 1240, 1060, 120), "#58564e"),
    ((360, 720, 540, 420), "#686052"),
    ((800, 710, 380, 90), "#686052"),
    ((160, 560, 300, 120), "#424b49"),
    ((40, 530, 140, 180), "#424b49"),
    ((460, 560, 100, 120), "#424b49"),
]
for rect, color in regions:
    d.rectangle(box(rect), fill=color)

# Straight main road and a single left branch into the preserved alley.
main_route = [p(660, 390), p(660, 910)]
d.line(main_route, fill="#f0c65a", width=6)
ax, ay = p(660, 670)
d.polygon([(ax - 10, ay - 8), (ax + 10, ay - 8), (ax, ay + 12)], fill="#f0c65a")
d.text(p(678, 555), "主路", font=F_MAP, fill="#f4d47e")
alley_route = [p(610, 620), p(275, 620)]
d.line(alley_route, fill="#79c1c1", width=5)
ax, ay = p(355, 620)
d.polygon([(ax + 9, ay - 9), (ax + 9, ay + 9), (ax - 11, ay)], fill="#79c1c1")
d.text(p(440, 575), "小巷分支", font=F_SMALL, fill="#9bd4d1")

# Region captions
d.text(p(52, 478), "北横街", font=F_MAP, fill="#c9c3b4")
d.text(p(190, 1304), "南横街", font=F_MAP, fill="#c9c3b4")
d.text(p(614, 870), "中央广场", font=F_MAP, fill="#e0d5bb")
d.text(p(180, 652), "小巷", font=F_MAP, fill="#bbc9c3")
d.text(p(560, 133), "入城巷", font=F_MAP, fill="#c9c3b4")

# Buildings: rect, label, fill
buildings = [
    ((40, 200, 300, 180), "下水道", "#354d49"),
    ((380, 240, 160, 140), "民居", "#706856"),
    ((860, 220, 320, 180), "黑市／旧货店", "#554e50"),
    ((1220, 240, 140, 140), "民居", "#706856"),
    ((860, 560, 300, 150), "武器店（移）", "#735746"),
    ((160, 860, 180, 160), "民居", "#706856"),
    ((920, 860, 220, 160), "民居", "#706856"),
    ((1140, 880, 140, 140), "民居", "#706856"),
    ((0, 1060, 320, 180), "灰烬团基地", "#4c6254"),
    ((900, 1060, 380, 180), "佣兵工会", "#78643f"),
    ((20, 1390, 240, 90), "南区民居", "#625e53"),
    ((300, 1390, 160, 90), "民居", "#625e53"),
    ((900, 1390, 220, 90), "民居", "#625e53"),
    ((1140, 1390, 160, 90), "民居", "#625e53"),
]
for rect, label, color in buildings:
    d.rectangle(box(rect), fill=color, outline="#a69a7d", width=2)
    center_text(rect, label)

# Locked south, intentionally muted
d.rectangle(box((0, 1500, 1400, 40)), fill="#373735")
d.rectangle(box((0, 1540, 1400, 180)), fill="#3b3d3a")
d.rectangle(box((150, 1760, 1100, 140)), fill="#39383e")
center_text((470, 1500, 460, 40), "城门（关）", f=F_SMALL)
center_text((0, 1580, 1400, 60), "上城区（后续）", color="#7f837c")
center_text((150, 1795, 1100, 60), "宫殿（后续）", color="#74737a")

# Board, stalls and campfire
d.rectangle(box((500, 730, 100, 30)), fill="#ad8652", outline="#e0bc79")
d.text(p(504, 702), "公告板", font=F_SMALL, fill="#e0c693")
d.rectangle(box((382, 770, 96, 85)), outline="#ad9169", width=2)
d.text(p(378, 858), "杂货摊", font=F_SMALL, fill="#d5c6a8")
d.rectangle(box((748, 1000, 108, 90)), outline="#ad9169", width=2)
d.text(p(770, 1094), "鱼摊", font=F_SMALL, fill="#d5c6a8")
cx, cy = p(630, 985)
d.ellipse((cx - 14, cy - 10, cx + 14, cy + 10), fill="#a85632", outline="#efbd60", width=2)
d.text((cx - 28, cy - 35), "营火", font=F_SMALL, fill="#f0c67a")

# Alley event area
alley = box((160, 560, 300, 120))
dashed_line([(alley[0], alley[1]), (alley[2], alley[1]), (alley[2], alley[3]),
             (alley[0], alley[3]), (alley[0], alley[1])], "#d47b68", width=3)

NPCS = [
    dict(n=1, name="守门老卒·赫德", role="入城指路／城北局势", at=(720, 350), kind="rumor", phase="常驻"),
    dict(n=2, name="下水道掮客·藓婆", role="下水道交易／入口暗号", at=(355, 345), kind="rumor", phase="常驻"),
    dict(n=3, name="旧货商·维德", role="夜鸦联络／黑市暗号后开放", at=(1040, 440), kind="service", phase="常驻"),
    dict(n=4, name="洗衣妇·玛尔", role="小巷目击者／下水道传闻", at=(290, 710), kind="rumor", phase="常驻"),
    dict(n=5, name="流浪儿·栗子", role="免费线索／暗尾提示", at=(120, 735), kind="rumor", phase="常驻"),
    dict(n=6, name="武器商·奥恩", role="基础装备／修理", at=(1020, 750), kind="service", phase="常驻"),
    dict(n=7, name="工会外勤·诺拉", role="公告板委托／区域悬赏", at=(560, 800), kind="rumor", phase="常驻"),
    dict(n=8, name="老佣兵·布洛", role="卡组教学／旧战争传闻", at=(720, 940), kind="rumor", phase="常驻"),
    dict(n=9, name="杂货贩·苔拉", role="消耗品／普通诱饵", at=(500, 875), kind="service", phase="常驻"),
    dict(n=10, name="鱼贩·珂儿", role="收购渔获／稀有鱼线索", at=(835, 965), kind="service", phase="常驻"),
    dict(n=11, name="金狮佣兵·奥斯", role="竞争对手／高难度狩猎委托", at=(900, 1305), kind="main", phase="森林委托后"),
    dict(n=12, name="工会接待·梅芙", role="森林交差／第一章主委托", at=(1060, 1270), kind="main", phase="常驻"),
    dict(n=13, name="伊兰", role="小巷救援后移至基地门口", at=(220, 1265), kind="phase", phase="救援后"),
    dict(n=14, name="联军伤兵·塔恩", role="诺瓦战败／联军失败传闻", at=(485, 1435), kind="rumor", phase="常驻"),
]
COLORS = {
    "rumor": "#6d9ca0",
    "service": "#70a173",
    "main": "#d5ad52",
    "phase": "#b477aa",
    "event": "#c96c5c",
}

# Event-only Elan marker in alley
for npc in NPCS:
    x, y = p(*npc["at"])
    color = COLORS[npc["kind"]]
    r = 15
    d.ellipse((x - r, y - r, x + r, y + r), fill=color, outline="#f4eddc", width=2)
    label = str(npc["n"])
    bb = d.textbbox((0, 0), label, font=F_NUM)
    d.text((x - (bb[2] - bb[0]) / 2, y - (bb[3] - bb[1]) / 2 - 2), label, font=F_NUM, fill="#17201d")

ex, ey = p(275, 620)
d.polygon([(ex, ey - 17), (ex + 17, ey), (ex, ey + 17), (ex - 17, ey)], fill=COLORS["event"], outline="#ffe1c8")
d.text((ex - 7, ey - 13), "13", font=F_SMALL, fill="#fff4df")
for tx, ty in [(205, 615), (345, 625)]:
    x, y = p(tx, ty)
    d.polygon([(x, y - 10), (x + 10, y + 9), (x - 10, y + 9)], fill="#a94f47", outline="#f0b0a0")
d.text(p(182, 548), "E 救援事件", font=F_SMALL, fill="#f0a48f")

# Right legend panel
LX = 980
d.rounded_rectangle((958, 92, 1664, 1325), radius=12, fill="#292f2b", outline="#59635a", width=2)
d.text((LX, 112), "NPC 职责与站位", font=F_TITLE, fill="#eee3ca")
d.text((LX, 164), "坐标为 Godot 世界坐标，可直接用于实现。", font=F_SUB, fill="#9eaaa0")

y = 210
for npc in NPCS:
    color = COLORS[npc["kind"]]
    d.ellipse((LX, y + 3, LX + 30, y + 33), fill=color)
    n = str(npc["n"])
    bb = d.textbbox((0, 0), n, font=F_SMALL)
    d.text((LX + 15 - (bb[2] - bb[0]) / 2, y + 7), n, font=F_SMALL, fill="#15201b")
    d.text((LX + 42, y), npc["name"], font=F_LEGEND, fill="#eee6d5")
    d.text((LX + 42, y + 30), npc["role"], font=F_BODY, fill="#b9c2b7")
    coord = "(%d, %d)" % npc["at"]
    d.text((LX + 510, y + 5), coord, font=F_COORD, fill="#86958b")
    d.text((LX + 510, y + 31), npc["phase"], font=F_COORD, fill="#c4ad7d")
    y += 67

# Event and visual legend
d.line((LX, 1156, 1625, 1156), fill="#515b53", width=2)
d.text((LX, 1174), "E｜伊兰 + 夜鸦打手 × 2", font=F_LEGEND, fill="#e9a18f")
d.text((LX, 1207), "打完灰松林 3 只魔物后开放；只在事件期出现。", font=F_BODY, fill="#b9c2b7")
d.text((LX, 1247), "青蓝=消息　绿=商店　金=主线／委托　紫=阶段 NPC", font=F_SMALL, fill="#aeb8aa")
d.text((34, 1350), "主路直通广场；经过巷口听到打斗声后，向左进入小巷分支。武器店移至广场东北角。", font=F_SUB, fill="#d8c78f")

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT, optimize=True)
print(OUT)
print(img.size)
