# 看看几套更圆的像素树长什么样，先下预览。
import re
import urllib.request
from pathlib import Path

HEADERS = {"User-Agent": "wuqi-pixel/0.1"}
OUT = Path(r"d:\workspace\wuqi-pixel\godot\tools\tree_peek")
OUT.mkdir(parents=True, exist_ok=True)

PAGES = [
    "https://opengameart.org/content/two-pixelish-tree-sprites",
    "https://opengameart.org/content/pixel-tree-0",
    "https://opengameart.org/content/tree-with-small-details",
    "https://silasgamedev.itch.io/hand-drawn-maple-tree-animated-firelit-variant",
]


def get(url: str) -> bytes:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=40) as resp:
        return resp.read()


for page in PAGES:
    print("PAGE", page)
    try:
        html = get(page).decode("utf-8", "replace")
    except Exception as exc:
        print("  fail", exc)
        continue
    links = re.findall(r"https?://[^\"'\s>]+\.png", html)
    for link in links:
        if any(x in link for x in ("logo", "icon", "avatar", "badge")):
            continue
        print(" ", link)
