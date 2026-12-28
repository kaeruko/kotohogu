"""Extract room sprites from a fixed grid or an irregular RGBA sheet. Requires Pillow."""

import argparse
import json
from pathlib import Path
import re

from PIL import Image, ImageDraw, ImageOps


ROOT = Path(__file__).resolve().parents[1]
GRIDS = {
    "xl": (1, 1), "tall": (2, 1), "wide": (1, 2),
    "l": (2, 2), "w": (2, 4), "m": (3, 2), "s": (6, 4),
}
MARGIN = 16


def split_islands(source, layout):
    """Identify irregularly spaced sprites by an interior point per item."""
    if source.format != "PNG" or source.mode != "RGBA":
        raise ValueError("パーツの判別にはRGBA PNGが必要です")
    threshold = layout["threshold"]
    if source.size != tuple(layout["size"]) or not 0 <= threshold < 255:
        raise ValueError("原画のサイズまたは透過しきい値が不正です")
    # Keep soft edges and shadows above the sheet's background noise.
    mask = source.getchannel("A").point(lambda a: 255 if a > threshold else 0)
    parts = {}
    for name, (x, y) in layout["seeds"].items():
        if not re.fullmatch(r"[a-z][a-z0-9_]*", name):
            raise ValueError(f"不正な素材名です {name}")
        if not (0 <= x < source.width and 0 <= y < source.height) or not mask.getpixel((x, y)):
            raise ValueError(f"{name} の指定点が背景または切り出し済みの絵です")
        # Restrict the search when two outlines touch. Only consume pixels of
        # this component so the adjacent sprite keeps its side of the seam.
        search = mask
        if name in layout.get("outlines", {}):
            clip = Image.new("L", source.size)
            ImageDraw.Draw(clip).polygon([tuple(p) for p in layout["outlines"][name]], fill=255)
            if not clip.getpixel((x, y)):
                raise ValueError(f"{name} の指定点が輪郭の外です")
            search = Image.new("L", source.size)
            search.paste(mask, mask=clip)
        ImageDraw.floodfill(search, (x, y), 128)
        region = search.point(lambda v: 255 if v == 128 else 0)
        bounds = region.getbbox()
        mask.paste(0, mask=region)
        if name in layout.get("swatches", []):
            # Use only the inside of each material sample, excluding rounded corners.
            left, top, right, bottom = bounds
            box = (left + 8, top + 8, right - 8, bottom - 8)
            if (right - left <= 16 or bottom - top <= 16 or
                    region.crop(box).getextrema() != (255, 255)):
                raise ValueError(f"{name} の柄に透過部分があります")
            parts[name] = source.crop(box).convert("RGB")
        else:
            sprite = Image.new("RGBA", source.size)
            sprite.paste(source, mask=region)
            parts[name] = ImageOps.expand(sprite.crop(bounds), MARGIN)
    return parts


def split_sheet(path, layout):
    if path.name not in layout:
        raise ValueError(f"{path.name} の配置がJSONにありません")
    kind, names = layout[path.name]
    if kind == "islands":
        with Image.open(path) as source:
            return split_islands(source, names)
    if kind == "tile_grid":
        if not isinstance(names, list) or len(names) != 24:
            raise ValueError("床シートには24枠分の名前が必要です")
        with Image.open(path) as source:
            if source.format != "WEBP" or source.mode != "RGB" or source.size != (1536, 1024):
                raise ValueError("床シートは1536×1024 pxのRGB WebPが必要です")
            parts = {}
            for index, name in enumerate(names):
                if name is None:
                    continue
                if not isinstance(name, str) or not re.fullmatch(r"[a-z][a-z0-9_]*", name):
                    raise ValueError(f"{index + 1}番の素材名が不正です")
                if name in parts:
                    raise ValueError(f"{name} が重複しています")
                row, column = divmod(index, 6)
                x, y = column * 256, row * 256
                parts[name] = source.crop((x, y, x + 256, y + 256))
            return parts
    if kind not in (*GRIDS, "single", "tile"):
        raise ValueError(f"未定義の枠です {kind}")
    columns, rows = GRIDS.get(kind, (1, 1))
    if len(names) != columns * rows:
        raise ValueError(f"{columns * rows} 枠分の名前が必要です。空きは null にしてください")

    with Image.open(path) as source:
        if source.format != "PNG" or source.mode != ("RGB" if kind == "tile" else "RGBA"):
            raise ValueError("床見本はRGB PNG、着せ替えパーツは背景透過のRGBA PNGが必要です")
        if kind == "tile" and source.size != (512, 512):
            raise ValueError("床見本は512×512 pxにしてください")
        if kind in GRIDS and source.size != (1536, 1024):
            raise ValueError("固定シートは1536×1024 pxにしてください")
        width, height = source.width // columns, source.height // rows
        parts = {}
        for index, name in enumerate(names):
            row, column = divmod(index, columns)
            label = f"{row + 1}行{column + 1}列"
            x, y = column * width, row * height
            part = source.crop((x, y, x + width, y + height))
            if kind != "tile":
                alpha = part.getchannel("A")
                bounds = alpha.getbbox()
                if name is None and bounds is None:
                    continue
                if name is None:
                    raise ValueError(f"{label} 空き枠に絵があります")
                if not bounds:
                    raise ValueError(f"{label} {name} が空です")
                left, top, right, bottom = bounds
                if min(left, top, width - right, height - bottom) < MARGIN:
                    raise ValueError(f"{label} {name} 四辺に透明な余白が16 px必要です")
            if not isinstance(name, str) or not re.fullmatch(r"[a-z][a-z0-9_]*", name):
                raise ValueError(f"{label} 素材名には英小文字で始まる英小文字・数字・_が使えます")
            if name in parts:
                raise ValueError(f"{name} が重複しています")
            parts[name] = part
        return parts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sheet", type=Path)
    parser.add_argument("--layout", type=Path, default=ROOT / "assets/room/night_forest.json")
    parser.add_argument("--out", type=Path, default=ROOT / "build/room")
    args = parser.parse_args()
    try:
        layout = json.loads(args.layout.read_text(encoding="utf-8"))
        parts = split_sheet(args.sheet, layout)
        args.out.mkdir(parents=True, exist_ok=True)
        for name, part in parts.items():
            if layout[args.sheet.name][0] == "tile_grid":
                part.save(args.out / f"{name}.webp", lossless=True)
            else:
                part.save(args.out / f"{name}.png")
    except (OSError, ValueError, TypeError) as error:
        parser.error(str(error))
    print(f"{len(parts)} 点を出力しました {args.out}")


if __name__ == "__main__":
    main()
