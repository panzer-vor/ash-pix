# 从 Pixor 页面找出 CC0 像素树的下载地址，并抽出朝南的一帧。
import re
import urllib.request
from pathlib import Path

from PIL import Image

HEADERS = {"User-Agent": "wuqi-pixel/0.1"}
PAGES = [
    "https://pixor.art/library/nature/pine-tree/",
    "https://pixor.art/library/trees/autumn-tree/",
    "https://pixor.art/library/trees/cypress-tree/",
    "https://pixor.art/library/trees/willow-tree/",
]
OUT = Path(r"d:\workspace\wuqi-pixel\godot\assets\trees")


def get(url: str) -> bytes:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def find_sheets(html: str) -> list[str]:
    found = re.findall(r"https?://[^\"'\s>]+\.png", html)
    rel = re.findall(r"href=\"([^\"]+\.png)\"", html)
    return found + rel


SHEETS = {
    "pine_a.png": "https://pixor.art/library/files/pine-tree/pine-tree-selout-112.png",
    "pine_b.png": "https://pixor.art/library/files/cypress-tree/cypress-tree-selout-120.png",
    "oak_a.png": "https://pixor.art/library/files/autumn-tree/autumn-tree-selout-112.png",
    "oak_b.png": "https://pixor.art/library/files/willow-tree/willow-tree-selout-112.png",
}


def first_frame(sheet: Image.Image) -> Image.Image:
    # 朝南是第一格。格子边长能同时整除宽和高，优先 112 / 120
    cell = 112
    for guess in (112, 120, 128, 64):
        if sheet.width % guess == 0 and sheet.height % guess == 0:
            cell = guess
            break
    frame = sheet.crop((0, 0, cell, cell))
    alpha = frame.getchannel("A")
    bbox = alpha.getbbox()
    if bbox is None:
        return frame
    return frame.crop(bbox)


for name, url in SHEETS.items():
    data = get(url)
    path = OUT / ("sheet-" + name)
    path.write_bytes(data)
    sheet = Image.open(path).convert("RGBA")
    print(name, sheet.size)
    frame = first_frame(sheet)
    frame.save(OUT / name)
    print("  saved", frame.size)
