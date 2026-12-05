from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "godot" / "assets"
FILES = [
    "candidates/kaz-final-south.png",
    "candidates/kaz-final-8dir/south.png",
    "candidates/kaz-final-8dir/north.png",
    "candidates/huiyu-final-south.png",
    "candidates/huiyu-final-8dir/south.png",
    "candidates/elan-final-south.png",
    "candidates/alina-final-8dir/south.png",
    "kaz-green/south.png",
    "kaz-green/walk/walk-south-0.png",
    "kaz-green/home-walk-south/0.png",
    "alina/south.png",
    "alina/home-south.png",
    "elan-maid/south.png",
    "hellhound/south.png",
    "guildmaster/south.png",
    "nightraven/south.png",
    "goldenlion/south.png",
]

print("path\tcanvas\tused_rect(x,y,w,h)\tfoot_y\tbody_height_px\tcolors")
for relative in FILES:
    path = ASSETS / relative
    if not path.exists():
        print(f"{relative}\tMISSING")
        continue
    image = Image.open(path).convert("RGBA")
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        print(f"{relative}\tEMPTY")
        continue
    left, top, right, bottom = bounds
    colors = image.getcolors(maxcolors=image.width * image.height)
    print(
        f"{relative}\t{image.width}x{image.height}\t"
        f"{left},{top},{right-left},{bottom-top}\t{bottom-1}\t{bottom-top}\t{len(colors) if colors else '>limit'}"
    )

for directory in [
    "candidates/kaz-final-8dir",
    "candidates/huiyu-final-8dir",
    "candidates/elan-final-8dir",
    "candidates/alina-final-8dir",
    "kaz-green",
]:
    base = ASSETS / directory
    count = sum(1 for path in base.rglob("*.png") if path.is_file())
    print(f"COUNT {directory}: {count} PNG")
