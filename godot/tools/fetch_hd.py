# 下载 Poly Haven 的 CC0 林地贴图和小树。只取 1k，避免整棵大树几百兆。
import json
import urllib.request
from pathlib import Path

ROOT = Path(r"d:\workspace\wuqi-pixel\godot\assets\hd")
OPENER = urllib.request.build_opener()
OPENER.addheaders = [("User-Agent", "wuqi-pixel/0.1")]


def fetch(url: str) -> bytes:
    with OPENER.open(url) as response:
        return response.read()


def save(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    print(f"saved {path.name} {len(data) / 1048576:.1f}MB")


def files(asset: str) -> dict:
    with OPENER.open(f"https://api.polyhaven.com/files/{asset}") as response:
        return json.load(response)


def texture(asset: str, maps: dict[str, str]) -> None:
    data = files(asset)
    for map_name, dest in maps.items():
        info = data[map_name]["1k"]["jpg"]
        save(ROOT / dest, fetch(info["url"]))


def model(asset: str, folder_name: str) -> None:
    data = files(asset)
    info = data["gltf"]["1k"]["gltf"]
    folder = ROOT / folder_name
    folder.mkdir(parents=True, exist_ok=True)
    for _key, include in info["include"].items():
        name = include["url"].split("?")[0].split("/")[-1]
        save(folder / name, fetch(include["url"]))
    gltf = json.loads(fetch(info["url"]).decode("utf-8"))
    for image in gltf.get("images", []):
        uri = image.get("uri", "")
        image["uri"] = uri.replace("\\", "/").split("/")[-1]
    for buffer in gltf.get("buffers", []):
        uri = buffer.get("uri", "")
        buffer["uri"] = uri.replace("\\", "/").split("/")[-1]
    out = folder / f"{asset}_1k.gltf"
    out.write_text(json.dumps(gltf), encoding="utf-8")
    print("gltf", out)


texture("forest_floor", {"Diffuse": "forest_floor_diff.jpg", "nor_gl": "forest_floor_nor.jpg"})
texture("stony_dirt_path", {"Diffuse": "path_diff.jpg", "nor_gl": "path_nor.jpg"})
texture("mossy_rock", {"Diffuse": "rock_diff.jpg", "nor_gl": "rock_nor.jpg"})
model("fir_sapling", "fir")
model("pine_sapling_small", "pine")
print("ALL-DONE")
