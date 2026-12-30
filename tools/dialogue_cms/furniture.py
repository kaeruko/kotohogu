"""Remote furniture registry: the source of truth for furniture published
through the CDN, so new furniture reaches the shop and the room editor
without an app update.

The registry lives at ``assets/room/furniture.json`` and its sprites in
``assets/room/remote/`` (not bundled in the app). ``publish_content.py``
stages the runtime document and the sprites into a release; the app fetches
the document at startup and merges it into the room choices.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FURNITURE_JSON = ROOT / "assets" / "room" / "furniture.json"
SPRITES = ROOT / "assets" / "room" / "remote"

# Category slots a remote item may belong to. Aliases such as `lamp` are
# not categories (their category is `light`) and are rejected, so a remote
# item is always stored under the slot the room code reads.
SHARED_SLOTS = {
    "house", "floor", "wall", "bed", "light", "seat", "table", "pillow",
    "plants", "ornament", "branch", "rocks", "rug", "storage", "window",
    "wallArt", "plush", "fabric", "food", "hobby",
}

# Bundled room art, whose file stems are the shipped furniture ids. A
# remote id must not shadow one of these. Category folders hold theme
# subdirectories (furniture/night_forest and the like), so the scan below
# is recursive.
BUNDLED_FOLDERS = ("floors", "wallpapers", "furniture", "nature", "items",
                    "patterns")
FIELDS = {"id", "label", "slot", "price", "file", "tiled"}
_FILE = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]*\.webp\Z")


def load_furniture():
    return json.loads(FURNITURE_JSON.read_text(encoding="utf-8"))


def bundled_item_ids(room_root=None):
    root = room_root if room_root is not None else ROOT / "assets" / "room"
    ids = set()
    for folder in BUNDLED_FOLDERS:
        directory = root / folder
        if not directory.is_dir():
            continue
        for path in directory.rglob("*"):
            if path.is_file() and path.suffix in {".png", ".webp"}:
                ids.add(path.stem)
    return ids


def validate_furniture(document, *, room_root=None):
    if not isinstance(document, dict) or set(document) != {"version", "furniture"}:
        raise ValueError("Invalid furniture registry root")
    if type(document["version"]) is not int or document["version"] != 1:
        raise ValueError("Unsupported furniture registry version")
    rows = document["furniture"]
    if not isinstance(rows, list) or len(rows) > 64:
        raise ValueError("Furniture must contain at most 64 items")
    bundled = bundled_item_ids(room_root)
    ids, files = set(), set()
    for index, row in enumerate(rows):
        if not isinstance(row, dict) or set(row) != FIELDS:
            raise ValueError(f"Invalid furniture fields at row {index}")
        identifier, label, slot, price, filename, tiled = (
            row["id"], row["label"], row["slot"],
            row["price"], row["file"], row["tiled"],
        )
        if not isinstance(identifier, str) or not re.fullmatch(
                r"[a-z][a-z0-9_]*", identifier):
            raise ValueError(f"Invalid furniture id at row {index}")
        if not isinstance(label, str) or not 1 <= len(label.strip()) <= 40:
            raise ValueError(f"Invalid furniture label at row {index}")
        if type(slot) is not str or slot not in SHARED_SLOTS:
            raise ValueError(f"Invalid furniture slot at row {index}: {slot!r}")
        if type(price) is not int or not 1 <= price <= 10000:
            raise ValueError(f"Invalid furniture price at row {index}")
        if not isinstance(filename, str) or _FILE.fullmatch(filename) is None \
                or ".." in filename:
            raise ValueError(f"Invalid furniture sprite file at row {index}")
        if type(tiled) is not bool:
            raise ValueError(f"Invalid furniture tile flag at row {index}")
        if tiled and slot != "floor":
            raise ValueError(
                f"Only floor items can be tiles at row {index}")
        if identifier in ids or filename in files:
            raise ValueError(
                f"Duplicate furniture id or sprite file at row {index}")
        if identifier in bundled:
            raise ValueError(
                f"Remote furniture id shadows a bundled item: {identifier}")
        ids.add(identifier)
        files.add(filename)
    return document


def runtime_furniture():
    """One validated snapshot for publishing and local preview."""
    return validate_furniture(load_furniture())


def furniture_sprite_path(filename):
    """Resolve a sprite file under the remote furniture directory."""
    if not isinstance(filename, str) or _FILE.fullmatch(filename) is None \
            or ".." in filename:
        raise ValueError("Invalid furniture sprite file")
    root = SPRITES.resolve()
    image = (root / filename).resolve()
    if not image.is_relative_to(root):
        raise ValueError("Furniture sprite escaped the sprite directory")
    if not image.is_file():
        raise FileNotFoundError(
            f"Furniture sprite not found: assets/room/remote/{filename}")
    return image
