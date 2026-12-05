"""把已购买的 Winlu Interior 新版 48px 图集离线拼成 Godot 房间。
只输出游戏实际使用的小图，不复制原始素材包。家具占地同时写入 rooms.json。
"""
from pathlib import Path
from PIL import Image, ImageDraw
import json

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'sources' / 'Fantasy Interior - Other Engines' / 'Fantasy Interior - Other Engines'
OUT = ROOT / 'godot' / 'assets' / 'interiors'
OUT.mkdir(parents=True, exist_ok=True)
W, H = 624, 336
SHEETS = {p.stem: Image.open(p).convert('RGBA') for p in SRC.glob('*.png')}
OBJECTS = {p.stem: Image.open(p).convert('RGBA') for p in (SRC / 'Objects').glob('*.png')}


def crop(sheet, box):
    return SHEETS[sheet].crop(box) if sheet in SHEETS else OBJECTS[sheet].crop(box)


def obj(sheet, box):
    return {'sheet': sheet, 'box': box}


# 家具 bbox 都是图集中的精确像素坐标；block 为房间内脚底不可进入的矩形。
F = {
    'bookshelf': obj('Fantasy_Inside_C', (0, 0, 48, 144)),
    'wide_books': obj('Fantasy_Inside_C', (0, 288, 96, 384)),
    'kitchen': obj('Fantasy_Inside_C', (144, 384, 240, 480)),
    'cabinet': obj('Fantasy_Inside_C', (96, 480, 192, 576)),
    'wardrobe': obj('Fantasy_Inside_C', (288, 480, 384, 576)),
    'nightstand': obj('Fantasy_Inside_C', (236, 505, 301, 600)),
    'table': obj('Fantasy_Inside_C', (432, 288, 576, 384)),
    'dining': obj('Fantasy_Inside_C', (432, 192, 576, 288)),
    'chair': obj('Fantasy_Inside_C', (384, 96, 432, 192)),
    'bench': obj('Fantasy_Inside_C', (0, 672, 96, 720)),
    'bed': obj('Fantasy_Inside_C', (528, 624, 624, 768)),
    'bed_red': obj('Fantasy_Inside_C', (624, 624, 720, 768)),
    'bunks': obj('Fantasy_Inside_C', (384, 480, 576, 624)),
    'screen': obj('Fantasy_Inside_C', (192, 624, 384, 768)),
    'plant': obj('Fantasy_Inside_D', (192, 288, 240, 384)),
    'flowers': obj('Fantasy_Inside_D', (288, 288, 336, 384)),
    'barrel': obj('Fantasy_Inside_D', (388, 16, 477, 96)),
    'sacks': obj('Fantasy_Inside_D', (384, 96, 480, 192)),
    'crate': obj('Fantasy_Inside_D', (624, 96, 672, 192)),
    'broom': obj('Fantasy_Inside_D', (336, 288, 384, 384)),
    'shield': obj('Fantasy_Inside_D', (0, 0, 48, 48)),
    'banner': obj('!Flags_banner_Inside', (0, 0, 48, 48)),
    'chest': obj('!Fantasy_chest', (0, 31, 55, 71)),
    'fireplace': obj('!$Fireplace4', (0, 0, 48, 48)),
    'kitchen_stove': obj('!$Fireplace_kitchen', (48, 48, 96, 144)),
    'teddy': obj('!Decoration_static', (220, 130, 278, 179)),
    'pink_plant': obj('!Decoration_static', (0, 0, 48, 48)),
    'fruit_bowl': obj('!Decoration_static', (0, 192, 48, 240)),
    'smith': obj('!$Smith_Inside', (0, 0, 48, 48)),
    'alchemy': obj('!Alchemy_table', (0, 0, 48, 48)),
    'counter': obj('Fantasy_Inside_Shops', (0, 0, 144, 96)),
    'cloth_counter': obj('Fantasy_Inside_Shops', (0, 96, 144, 192)),
    'potions': obj('Fantasy_Inside_Shops', (384, 0, 480, 144)),
    'weapon_rack': obj('Fantasy_Inside_Shops', (384, 240, 672, 360)),
    'swords': obj('Fantasy_Inside_Shops', (624, 384, 672, 480)),
    'armor': obj('Fantasy_Inside_Shops', (384, 576, 432, 672)),
    'anvil': obj('Fantasy_Inside_Shops', (480, 576, 528, 672)),
    'round_table': obj('Fantasy_Inside_Shops', (0, 432, 48, 528)),
    'dark_shelf': obj('Fantasy_Inside_Shops', (48, 624, 288, 768)),
    'stairs': obj('Fantasy_Inside_B', (384, 528, 576, 720)),
}


def put(room, blocks, name, x, y, block=None, scale=1):
    spec = F[name]
    im = crop(spec['sheet'], spec['box'])
    if scale != 1:
        im = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
    room.alpha_composite(im, (x, y))
    if block is not None:
        bx, by, bw, bh = block
        blocks.append([x + bx, y + by, bw * scale, bh * scale])


def shell(wall_x, floor_x, floor_y=0, south_door=True, width=None, height=None, door_x=None):
    tw = W if width is None else width
    th = H if height is None else height
    room = Image.new('RGBA', (tw, th), (19, 17, 20, 255))
    # 只取自动地块中央的 48px 内部切片，避开外轮廓暗边，重复铺设也不产生网格缝。
    floor = crop('A4 - Floors', (floor_x + 48, floor_y + 48, floor_x + 96, floor_y + 96))
    wall = crop('A3 - Walls', (wall_x + 48, 0, wall_x + 96, 120))
    baseboard = crop('A3 - Walls', (wall_x + 48, 120, wall_x + 96, 144))
    for y in range(96, th, 48):
        for x in range(0, tw, 48):
            room.alpha_composite(floor, (x, y))
    for x in range(0, tw, 48):
        room.alpha_composite(wall, (x, 0))
        room.alpha_composite(baseboard, (x, 120))
    draw = ImageDraw.Draw(room)
    draw.rectangle((0, 96, 3, th - 25), fill=(62, 47, 39, 255))
    draw.rectangle((tw - 4, 96, tw - 1, th - 25), fill=(62, 47, 39, 255))
    south_y = th - 24
    door_at = 288 if door_x is None else door_x
    for x in range(0, tw, 48):
        if south_door or abs(x - door_at) > 24:
            room.alpha_composite(baseboard, (x, south_y))
    if south_door:
        door = crop('!Fantasy_door3', (144, 0, 192, 48))
        room.alpha_composite(door, (door_at, th - 48))
    return room


def partition_wall(room, blocks, x0, y0, x1, y1, gaps=None):
    """画内隔墙；gaps 为沿墙线段上的开口区间 [(a,b), ...]，坐标与墙同轴。"""
    gaps = gaps or []
    draw = ImageDraw.Draw(room)
    vertical = abs(x1 - x0) <= 4
    thick = 10
    if vertical:
        x = min(x0, x1)
        for y in range(min(y0, y1), max(y0, y1), 4):
            if any(a <= y < b for a, b in gaps):
                continue
            draw.rectangle((x, y, x + thick, y + 4), fill=(78, 58, 46, 255))
            draw.rectangle((x + 2, y, x + thick - 2, y + 4), fill=(58, 42, 34, 255))
        blocks.append([x - 2, min(y0, y1), thick + 6, max(y0, y1) - min(y0, y1)])
    else:
        y = min(y0, y1)
        for x in range(min(x0, x1), max(x0, x1), 4):
            if any(a <= x < b for a, b in gaps):
                continue
            draw.rectangle((x, y, x + 4, y + thick), fill=(78, 58, 46, 255))
            draw.rectangle((x, y + 2, x + 4, y + thick - 2), fill=(58, 42, 34, 255))
        # 开口处不整段挡死：按间隙拆成多段碰撞。
        spans = _gap_spans(min(x0, x1), max(x0, x1), gaps)
        for a, b in spans:
            if b - a < 8:
                continue
            blocks.append([a, y - 2, b - a, thick + 6])


def _gap_spans(start, end, gaps):
    cuts = sorted(gaps, key=lambda g: g[0])
    spans = []
    cursor = start
    for a, b in cuts:
        a = max(a, start)
        b = min(b, end)
        if a > cursor:
            spans.append((cursor, a))
        cursor = max(cursor, b)
    if cursor < end:
        spans.append((cursor, end))
    return spans


def house():
    r = shell(192, 672)
    b = []
    put(r, b, 'bookshelf', 24, 24, (8, 72, 32, 60))
    put(r, b, 'kitchen', 96, 48, (4, 48, 88, 44))
    put(r, b, 'fireplace', 240, 48)
    put(r, b, 'flowers', 552, 40, (8, 48, 32, 40))
    put(r, b, 'bed', 480, 144, (4, 20, 88, 120))
    put(r, b, 'table', 216, 168, (8, 12, 128, 80))
    put(r, b, 'chair', 168, 168, (8, 36, 32, 52))
    put(r, b, 'chair', 360, 168, (8, 36, 32, 52))
    put(r, b, 'bench', 48, 236, (0, 8, 96, 36))
    put(r, b, 'plant', 552, 212, (8, 48, 32, 44))
    return r, b


def weapon():
    r = shell(192, 672)
    b = []
    put(r, b, 'weapon_rack', 168, 36, (12, 56, 264, 56))
    put(r, b, 'swords', 72, 36)
    put(r, b, 'shield', 120, 48)
    put(r, b, 'armor', 48, 148, (6, 36, 36, 56))
    put(r, b, 'counter', 192, 168, (0, 12, 144, 80))
    put(r, b, 'counter', 336, 168, (0, 12, 144, 80))
    put(r, b, 'anvil', 504, 176, (4, 40, 40, 52))
    put(r, b, 'smith', 552, 44, (4, 20, 40, 26))
    put(r, b, 'barrel', 52, 252, (8, 50, 74, 28))
    put(r, b, 'crate', 552, 236, (4, 40, 40, 52))
    return r, b


def guild():
    # 纵厅：南门进 → 大厅对峙空地 → 北柜台。中央不放大长桌。
    bw, bh = 480, 720
    r = shell(192, 672, width=bw, height=bh, door_x=216)
    b = []
    # 北墙：书橱 + 旗 + 盆栽，中间留给柜台。
    put(r, b, 'wide_books', 16, 40, (4, 40, 88, 52))
    put(r, b, 'wide_books', 368, 40, (4, 40, 88, 52))
    for x in (168, 216, 264):
        put(r, b, 'banner', x, 24)
    put(r, b, 'plant', 112, 40, (8, 48, 32, 40))
    put(r, b, 'plant', 336, 40, (8, 48, 32, 40))
    # 通长柜台（两截并排），会长站其后朝南。
    put(r, b, 'counter', 96, 140, (0, 12, 144, 80))
    put(r, b, 'counter', 240, 140, (0, 12, 144, 80))
    # 两侧靠边家具，中轴 y≈280–520 留空给对峙。
    put(r, b, 'cabinet', 16, 260, (4, 40, 88, 52))
    put(r, b, 'armor', 16, 360, (6, 36, 36, 56))
    put(r, b, 'swords', 64, 360)
    put(r, b, 'crate', 400, 280, (4, 40, 40, 52))
    put(r, b, 'barrel', 392, 360, (8, 50, 74, 28))
    # 金狮侧物资堆（演出里可抬走），靠东不挡中轴。
    put(r, b, 'crate', 360, 420, (4, 40, 40, 52))
    put(r, b, 'sacks', 392, 440, (8, 40, 80, 52))
    # 门口附近轻家具。
    put(r, b, 'round_table', 40, 560, (4, 36, 40, 56))
    put(r, b, 'bench', 32, 620, (0, 8, 96, 36))
    put(r, b, 'chest', 400, 600, (4, 19, 48, 20))
    meta = {
        'size': [bw, bh],
        'spawn': [240, 640],
        'exit': [240, 700],
        'bounds': [22, 150, bw - 22, bh - 28],
    }
    return r, b, meta


def base():
    # 卡兹家放大：左厨房 + 三间房（卡兹 / 妹妹 / 杂物）+ 南厅门口。
    bw, bh = 1008, 528
    r = shell(0, 672, width=bw, height=bh, door_x=480)
    b = []
    # 竖隔墙：厨房|卡兹|妹妹|杂物（互不通，只经南厅进出）。
    room_bottom = 336
    hall_top = 336
    partition_wall(r, b, 236, 120, 236, room_bottom)
    partition_wall(r, b, 476, 120, 476, room_bottom)
    partition_wall(r, b, 716, 120, 716, room_bottom)
    # 房间与南厅之间的横墙，四处门洞。
    partition_wall(
        r, b, 0, hall_top, bw, hall_top,
        gaps=[(90, 150), (300, 380), (540, 620), (820, 900)],
    )

    # ---- 左侧厨房 ----
    put(r, b, 'kitchen_stove', 40, 48, (4, 48, 40, 40))
    put(r, b, 'kitchen', 110, 48, (4, 48, 88, 44))
    put(r, b, 'fruit_bowl', 48, 200, (4, 8, 40, 28))
    # 小圆桌靠里，门洞在 x=90-150，桌子不挡进出。
    put(r, b, 'round_table', 156, 156, (4, 36, 40, 56))
    # 整组木桶留在隔墙左侧，右缘不到 x=236。
    put(r, b, 'barrel', 8, 254, (8, 50, 70, 28))

    # ---- 卡兹房间：床 + 武器（房间窄，兵器架缩放到墙宽）----
    put(r, b, 'bed', 280, 130, (4, 20, 88, 120))
    rack = crop(F['weapon_rack']['sheet'], F['weapon_rack']['box'])
    rack = rack.resize((200, 84), Image.Resampling.NEAREST)
    r.alpha_composite(rack, (248, 28))
    b.append([256, 68, 180, 40])
    put(r, b, 'swords', 420, 48)
    put(r, b, 'shield', 390, 56)

    # ---- 妹妹房间：床 + 娃娃/花/小家具 ----
    put(r, b, 'bed_red', 520, 130, (4, 20, 88, 120))
    put(r, b, 'flowers', 640, 40, (8, 48, 32, 40))
    put(r, b, 'pink_plant', 500, 200, (4, 8, 40, 32))
    put(r, b, 'teddy', 540, 236, (4, 24, 48, 22))
    put(r, b, 'nightstand', 628, 168, (4, 63, 56, 30))
    put(r, b, 'chest', 634, 272, (4, 19, 48, 20))

    # ---- 杂物间：只留一张床 ----
    put(r, b, 'bed', 768, 152, (4, 20, 88, 120))

    put(r, b, 'plant', 920, 380, (8, 48, 32, 44))

    meta = {
        'size': [bw, bh],
        'spawn': [504, 488],
        'exit': [504, 500],
        'bounds': [22, 150, bw - 22, bh - 28],
    }
    return r, b, meta


def black():
    r = shell(480, 864)
    b = []
    put(r, b, 'dark_shelf', 24, 24, (8, 64, 224, 72))
    put(r, b, 'potions', 360, 24, (4, 72, 88, 64))
    put(r, b, 'alchemy', 504, 48)
    put(r, b, 'cloth_counter', 192, 168, (0, 12, 144, 80))
    put(r, b, 'cloth_counter', 336, 168, (0, 12, 144, 80))
    put(r, b, 'barrel', 52, 204, (8, 50, 74, 28))
    put(r, b, 'sacks', 96, 212, (8, 40, 80, 52))
    put(r, b, 'crate', 552, 188, (4, 40, 40, 52))
    put(r, b, 'chest', 504, 255, (4, 19, 48, 20))
    return r, b


def sewer():
    # 窄井道：南门回城；北侧梯子示意深处，本轮不可继续深入。
    bw, bh = 288, 432
    r = shell(480, 864, width=bw, height=bh, door_x=120)
    damp = Image.new('RGBA', (bw, bh), (0, 0, 0, 0))
    ImageDraw.Draw(damp).rectangle((0, 96, bw, bh), fill=(16, 36, 42, 55))
    r.alpha_composite(damp)
    b = []
    # 缩小楼梯贴北墙，碰撞挡死「再往下」。
    stairs = crop(F['stairs']['sheet'], F['stairs']['box'])
    stairs = stairs.resize((144, 120), Image.Resampling.NEAREST)
    r.alpha_composite(stairs, (72, 16))
    b.append([80, 80, 128, 56])
    put(r, b, 'barrel', 8, 200, (8, 50, 70, 28))
    put(r, b, 'crate', 220, 188, (4, 40, 40, 52))
    put(r, b, 'sacks', 200, 260, (8, 40, 72, 48))
    put(r, b, 'crate', 16, 300, (4, 40, 40, 52))
    meta = {
        'size': [bw, bh],
        'spawn': [144, 360],
        'exit': [144, 408],
        'bounds': [18, 150, bw - 18, bh - 28],
    }
    return r, b, meta


def _build_all():
    builders = {
        'house': house,
        'weapon': weapon,
        'guild': guild,
        'base': base,
        'black': black,
        'sewer': sewer,
    }
    manifest = {
        'tile_size': 48,
        'room_size': [W, H],
        'spawn': [312, 276],
        'exit': [312, 330],
        'rooms': {},
    }
    for name, builder in builders.items():
        result = builder()
        if len(result) == 3:
            image, blocks, extra = result
        else:
            image, blocks = result
            extra = {}
        image.save(OUT / f'{name}.png')
        entry = {
            'image': f'res://assets/interiors/{name}.png',
            'blocks': blocks,
        }
        entry.update(extra)
        manifest['rooms'][name] = entry
    (OUT / 'rooms.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')
    # 审核用总览，不进入游戏资源目录。
    cell_w, cell_h = max(W, 1008), max(H, 720)
    preview = Image.new('RGB', (cell_w * 2, cell_h * 3), (24, 22, 25))
    for i, name in enumerate(builders):
        im = Image.open(OUT / f'{name}.png').convert('RGB')
        preview.paste(im, ((i % 2) * cell_w, (i // 2) * cell_h))
    preview.save(ROOT / 'tools' / '_interior_rooms.png')
    print('Generated:', ', '.join(builders), 'at', OUT)


if __name__ == '__main__':
    _build_all()
