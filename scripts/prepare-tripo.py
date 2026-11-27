import argparse
import json
import re
from pathlib import Path

from PIL import Image


VIEWS = ("Front", "Left", "Back", "Right")


def split_sheet(source):
    with Image.open(source) as image:
        width, height = image.size
        if width % 2 or height % 2 or min(width, height) < 512:
            raise ValueError(f"{source}: expected an even 2×2 grid with at least 256 pixels per tile side")
        w, h = width // 2, height // 2
        tiles = []
        seen = set()
        for index, view in enumerate(VIEWS):
            x, y = (index % 2) * w, (index // 2) * h
            tile = image.crop((x, y, x + w, y + h)).convert("RGBA")
            pixels = tile.tobytes()
            if pixels in seen or all(low == high for low, high in tile.getextrema()):
                raise ValueError(f"{source}: {view} tile is blank or duplicates another view")
            seen.add(pixels)
            tiles.append(tile)
        return tiles


def main():
    parser = argparse.ArgumentParser(description="Crop Front/Left/Back/Right sheets and print a Tripo Studio dry-run request.")
    parser.add_argument("sheets", nargs="+", metavar="PropName=Sheet.png")
    parser.add_argument("--out-dir", type=Path, required=True)
    parser.add_argument("--faces", type=int, default=None)
    parser.add_argument("--texture", action="store_true", help="Request Tripo albedo when the source art is worth retaining.")
    options = parser.parse_args()
    jobs = []
    seen = set()
    output = options.out_dir.resolve()
    if options.faces is not None and options.faces < 1:
        parser.error("--faces must be positive")
    try:
        for entry in options.sheets:
            name, separator, source = entry.partition("=")
            if not separator or not re.fullmatch(r"[A-Z][a-zA-Z0-9]*", name) or name.casefold() in seen:
                raise ValueError(f"{entry}: expected a unique PascalCase name followed by = and a sheet path")
            seen.add(name.casefold())
            tiles = split_sheet(Path(source))
            folder = output / "Views" / name
            folder.mkdir(parents=True, exist_ok=True)
            images = []
            for view, tile in zip(VIEWS, tiles):
                path = folder / f"{view}.png"
                tile.save(path)
                images.append(path.as_posix())
            jobs.append({"name": name, "images": images})
    except (OSError, ValueError) as error:
        parser.error(str(error))

    defaults = {
        "mode": "smart",
        "model": "p2",
        "quad": True,
        "texture": "standard" if options.texture else "none",
        "pbr": False,
        "format": "glb",
        "download": True,
        "visibility": "private",
    }
    if options.faces is not None:
        defaults["faces"] = options.faces
    if options.texture:
        defaults["texture_size"] = 1024
    print(json.dumps({"defaults": defaults, "jobs": jobs, "out_dir": output.as_posix(), "dry_run": True, "wait": 0}, indent=2))


if __name__ == "__main__":
    main()
