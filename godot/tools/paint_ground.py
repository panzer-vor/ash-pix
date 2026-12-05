# 画大块森林地面。半分辨率上色后再最近邻放大，像素大小和原来一致。
# 路的公式要和 scripts/forest.gd 里的 _path_point 相同。
import math
import random
from pathlib import Path

from PIL import Image

W = 1280
H = 800
SCALE = 2
SEED = 20261109

GRASS = (76, 112, 54)
GRASS_LIGHT = (88, 124, 62)
GRASS_DARK = (66, 98, 48)
TUFT = (62, 104, 42)
TUFT_TIP = (96, 132, 64)
# 踩出来的草地，不是棕色大路
PATH = (64, 96, 44)
PATH_DARK = (54, 82, 36)
PATH_LIGHT = (86, 118, 56)
ROCK = (72, 68, 62)
ROCK_LIGHT = (118, 112, 104)
FLOWERS = (
    (214, 186, 72),
    (196, 92, 118),
    (226, 220, 204),
    (168, 112, 188),
)


def path_half(t: float) -> tuple[float, float]:
    # 和 forest.gd 的 _path_point 相同：大致笔直，只轻轻歪
    x = 180.0 + 2200.0 * t
    y = 800.0
    y += math.sin(t * math.tau * 3.0) * 26.0
    y += math.sin(t * math.tau * 7.5) * 12.0
    y += math.sin(t * 23.0) * 6.0
    return x / SCALE, y / SCALE


def main() -> None:
    rng = random.Random(SEED)
    image = Image.new("RGB", (W, H), GRASS)
    px = image.load()
    dirt = bytearray(W * H)

    for y in range(H):
        for x in range(W):
            roll = rng.randrange(100)
            if roll < 14:
                px[x, y] = GRASS_LIGHT
            elif roll < 24:
                px[x, y] = GRASS_DARK

    samples = [path_half(i / 900.0) for i in range(901)]
    for cx, cy in samples:
        _stamp(px, dirt, int(cx), int(cy), 16, PATH_DARK, rng, 0.4)
    for cx, cy in samples:
        _stamp(px, dirt, int(cx), int(cy), 12, PATH, rng, 0.0)
        _speckle_dirt(px, dirt, int(cx), int(cy), 12, rng)

    _tufts(px, dirt, rng, 560)
    _flowers(px, dirt, rng, 200)
    _rocks(px, dirt, rng, 110)

    out = image.resize((W * SCALE, H * SCALE), Image.Resampling.NEAREST)
    dest = Path(r"d:\workspace\wuqi-pixel\godot\assets\ground.png")
    out.save(dest)
    print(dest, out.size)


def _stamp(px, dirt: bytearray, cx: int, cy: int, radius: int, color: tuple[int, int, int], rng: random.Random, skip: float) -> None:
    r2 = radius * radius
    for y in range(cy - radius, cy + radius + 1):
        if y < 0 or y >= H:
            continue
        for x in range(cx - radius, cx + radius + 1):
            if x < 0 or x >= W:
                continue
            if (x - cx) * (x - cx) + (y - cy) * (y - cy) > r2:
                continue
            if skip > 0.0 and rng.random() < skip:
                continue
            px[x, y] = color
            dirt[y * W + x] = 1


def _speckle_dirt(px, dirt: bytearray, cx: int, cy: int, radius: int, rng: random.Random) -> None:
    r2 = radius * radius
    for y in range(cy - radius, cy + radius + 1):
        if y < 0 or y >= H:
            continue
        for x in range(cx - radius, cx + radius + 1):
            if x < 0 or x >= W:
                continue
            if dirt[y * W + x] == 0:
                continue
            if (x - cx) * (x - cx) + (y - cy) * (y - cy) > r2:
                continue
            roll = rng.randrange(100)
            if roll < 12:
                px[x, y] = PATH_DARK
            elif roll < 22:
                px[x, y] = PATH_LIGHT


def _tufts(px, dirt: bytearray, rng: random.Random, count: int) -> None:
    placed = 0
    guard = 0
    while placed < count and guard < count * 8:
        guard += 1
        x = rng.randrange(2, W - 2)
        y = rng.randrange(3, H - 1)
        if dirt[y * W + x]:
            continue
        px[x, y] = TUFT
        px[x, y - 1] = TUFT_TIP
        if rng.random() < 0.55:
            px[x - 1, y] = TUFT
        if rng.random() < 0.55:
            px[x + 1, y] = TUFT
        placed += 1


def _flowers(px, dirt: bytearray, rng: random.Random, count: int) -> None:
    placed = 0
    guard = 0
    while placed < count and guard < count * 8:
        guard += 1
        x = rng.randrange(1, W - 1)
        y = rng.randrange(2, H - 1)
        if dirt[y * W + x]:
            continue
        color = FLOWERS[rng.randrange(len(FLOWERS))]
        px[x, y] = color
        px[x, y - 1] = TUFT
        placed += 1


def _rocks(px, dirt: bytearray, rng: random.Random, count: int) -> None:
    placed = 0
    guard = 0
    while placed < count and guard < count * 8:
        guard += 1
        x = rng.randrange(1, W - 3)
        y = rng.randrange(1, H - 3)
        if dirt[y * W + x] or dirt[y * W + x + 1]:
            continue
        px[x, y] = ROCK
        px[x + 1, y] = ROCK_LIGHT
        px[x, y + 1] = ROCK
        if rng.random() < 0.4:
            px[x + 1, y + 1] = ROCK
        placed += 1


if __name__ == "__main__":
    main()
