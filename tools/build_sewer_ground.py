"""烘焙下水道大地图地面：主廊 + 中段左右岔 + 尽头大厅。
瓦片来自 godot/assets/sewer/（PixelLab）与城市砖。
"""
from pathlib import Path
from PIL import Image
import json

ROOT = Path(__file__).resolve().parents[1]
SEWER = ROOT / "godot" / "assets" / "sewer"
OUT = SEWER / "ground.png"
META = SEWER / "layout.json"
TILE = 48
# 格子尺寸（与 WalkGrid CELL=16 对齐：每逻辑格 48px = 3 个 CELL）
W_TILES, H_TILES = 20, 34
W, H = W_TILES * TILE, H_TILES * TILE


def load(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def find_detail(name: str) -> Image.Image:
    p = next(SEWER.joinpath("detail").glob(f"*_{name}.png"))
    return load(p).resize((TILE, TILE), Image.Resampling.NEAREST)


def find_water(idx: int) -> Image.Image:
    p = next(SEWER.joinpath("water").glob(f"*_{idx}.png"))
    return load(p).resize((TILE, TILE), Image.Resampling.NEAREST)


def find_kit_floor() -> Image.Image:
    # kit 地板在 76x129 画布下部；裁中心偏下 48 区。
    p = next(SEWER.joinpath("kit").glob("*_0.png"))
    im = load(p)
    x0 = (im.width - TILE) // 2
    y0 = im.height - TILE - 8
    return im.crop((x0, y0, x0 + TILE, y0 + TILE))


def stamp(dst: Image.Image, tile: Image.Image, tx: int, ty: int) -> None:
    dst.alpha_composite(tile, (tx * TILE, ty * TILE))


def fill_rect(dst, tile, x0, y0, x1, y1, variants=None):
    variants = variants or [tile]
    n = 0
    for ty in range(y0, y1):
        for tx in range(x0, x1):
            stamp(dst, variants[n % len(variants)], tx, ty)
            n += 1


def main() -> None:
    floor = find_kit_floor()
    moss = find_detail("mossy_brick")
    crack = find_detail("cracked_floor")
    puddle = find_detail("puddle")
    grate = find_detail("grate_drain")
    metal = find_detail("metal_grate")
    water0 = find_water(0)   # mostly walkway
    water15 = find_water(15) # mostly water
    water5 = find_water(5)
    dark = Image.new("RGBA", (TILE, TILE), (12, 16, 18, 255))

    ground = Image.new("RGBA", (W, H), (10, 14, 16, 255))
    # 全图暗底
    fill_rect(ground, dark, 0, 0, W_TILES, H_TILES)

    # 主廊（竖直）：tx 8-11, ty 1-24
    fill_rect(ground, floor, 8, 1, 12, 25, [floor, moss, crack, floor])
    # 主廊两侧污水渠
    for ty in range(1, 25):
        stamp(ground, water5, 7, ty)
        stamp(ground, water5, 12, ty)

    # 中段交叉：左岔侧面大图 tx1-7, ty10-17
    fill_rect(ground, moss, 1, 10, 8, 18, [moss, crack, floor, puddle])
    for tx in range(1, 8):
        stamp(ground, water0, tx, 9)
        stamp(ground, water0, tx, 18)
    # 点缀
    stamp(ground, grate, 3, 12)
    stamp(ground, metal, 5, 15)
    stamp(ground, puddle, 2, 16)

    # 右岔黑烛会（仅视觉，不可走）：tx13-18, ty10-17 — 更暗、铁门感
    fill_rect(ground, dark, 13, 10, 19, 18)
    fill_rect(ground, crack, 13, 11, 18, 17, [crack, moss])
    for ty in range(11, 17):
        stamp(ground, water15, 13, ty)
    # 入口处铁栅视觉
    gate = find_detail("iron_gate")
    stamp(ground, gate, 13, 13)
    stamp(ground, gate, 13, 14)

    # 尽头大厅 tx5-14, ty25-32
    fill_rect(ground, floor, 5, 25, 15, 33, [floor, moss, crack, metal])
    for tx in range(5, 15):
        stamp(ground, water5, tx, 24)
        stamp(ground, water0, tx, 33)
    stamp(ground, find_detail("arch_marker"), 9, 28)
    stamp(ground, find_detail("rubble"), 6, 30)
    stamp(ground, find_detail("fungal_moss"), 12, 29)
    stamp(ground, find_detail("plank_bridge"), 10, 31)

    # 井口入口平台（北）
    fill_rect(ground, metal, 8, 0, 12, 1)
    stamp(ground, find_detail("manhole_open"), 9, 0)
    stamp(ground, find_detail("ladder_hole"), 10, 0)

    ground.save(OUT)
    layout = {
        "tile": TILE,
        "size": [W, H],
        "spawn": [10 * TILE + TILE // 2, 2 * TILE + TILE // 2],
        "exit": [10 * TILE + TILE // 2, 1 * TILE],
        "zones": {
            "corridor": [8 * TILE, 1 * TILE, 4 * TILE, 24 * TILE],
            "side": [1 * TILE, 10 * TILE, 7 * TILE, 8 * TILE],
            "black_candle": [13 * TILE, 10 * TILE, 6 * TILE, 8 * TILE],
            "end_hall": [5 * TILE, 25 * TILE, 10 * TILE, 8 * TILE],
            "cross": [7 * TILE, 12 * TILE, 6 * TILE, 4 * TILE],
        },
        "lock_arrow": [12 * TILE + 8, 13 * TILE + 24],
        "walkable": [
            [8 * TILE, 0, 4 * TILE, 25 * TILE],
            [1 * TILE, 10 * TILE, 7 * TILE, 8 * TILE],
            [5 * TILE, 25 * TILE, 10 * TILE, 8 * TILE],
        ],
    }
    META.write_text(json.dumps(layout, ensure_ascii=False, indent=2), encoding="utf-8")
    print("saved", OUT, ground.size)
    print("meta", META)


if __name__ == "__main__":
    main()
