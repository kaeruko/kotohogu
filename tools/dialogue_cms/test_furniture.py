"""Remote furniture registry validation and publish staging checks."""
import base64
import copy
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import furniture
from server import sprite_bytes

# A 1x1 transparent lossless WebP (VP8L), the smallest valid sprite.
ONE_PIXEL_WEBP = base64.b64decode(
    "UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==")


def good_row(**overrides):
    row = {
        "id": "paper_lantern",
        "label": "ちょうちん",
        "slot": "light",
        "price": 40,
        "file": "paper_lantern.webp",
        "tiled": False,
    }
    row.update(overrides)
    return row


def good_document(rows=None):
    return {"version": 1,
            "furniture": rows if rows is not None else [good_row()]}


class FurnitureTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.room = self.base / "room"
        self.sprites = self.room / "remote"
        self.sprites.mkdir(parents=True)
        # A bundled floor tile, so a remote id colliding with it is caught.
        (self.room / "floors").mkdir()
        (self.room / "floors" / "wood_floor_01.webp").write_bytes(
            ONE_PIXEL_WEBP)
        (self.sprites / "paper_lantern.webp").write_bytes(ONE_PIXEL_WEBP)
        (self.sprites / "sakura_tile.webp").write_bytes(ONE_PIXEL_WEBP)

    def validate(self, document):
        return furniture.validate_furniture(
            document, room_root=self.room)

    def test_valid_document_passes(self):
        document = good_document([
            good_row(),
            good_row(id="sakura_tile", label="桜のタイル", slot="floor",
                     price=20, file="sakura_tile.webp", tiled=True),
        ])
        self.assertEqual(self.validate(document), document)

    def test_empty_registry_is_valid(self):
        self.assertEqual(self.validate({"version": 1, "furniture": []}),
                         {"version": 1, "furniture": []})

    def test_invalid_documents_are_rejected(self):
        cases = [
            {"version": 2, "furniture": []},
            {"version": 1},
            {"version": 1, "furniture": [good_row(id="Bad Id")]},
            # An alias slot, not a category: lamp belongs to light.
            {"version": 1, "furniture": [good_row(slot="lamp")]},
            {"version": 1, "furniture": [good_row(slot="nowhere")]},
            {"version": 1, "furniture": [good_row(price=0)]},
            {"version": 1, "furniture": [good_row(price=10001)]},
            {"version": 1, "furniture": [good_row(price="40")]},
            {"version": 1, "furniture": [good_row(file="paper_lantern.png")]},
            {"version": 1, "furniture": [good_row(file="../paper_lantern.webp")]},
            {"version": 1, "furniture": [good_row(tiled="yes")]},
            # Only floor items can be tiles.
            {"version": 1, "furniture": [good_row(tiled=True)]},
            # A duplicate id or sprite file.
            {"version": 1, "furniture": [good_row(), good_row(label="別")]},
            {"version": 1, "furniture": [
                good_row(),
                good_row(id="other", file="paper_lantern.webp")]},
            # A remote id must not shadow a bundled floor tile.
            {"version": 1, "furniture": [
                good_row(id="wood_floor_01", slot="floor", price=20,
                         file="wood_floor_01.webp", tiled=True)]},
            # Extra or missing fields.
            {"version": 1, "furniture": [dict(good_row(), extra=1)]},
            {"version": 1, "furniture": [
                {key: value for key, value in good_row().items()
                 if key != "price"}]},
        ]
        for document in cases:
            with self.subTest(document=document):
                with self.assertRaises(ValueError):
                    self.validate(document)

    def test_sprite_path_stays_inside_the_remote_folder(self):
        with patch.object(furniture, "SPRITES", self.sprites):
            self.assertEqual(
                furniture.furniture_sprite_path("paper_lantern.webp"),
                self.sprites / "paper_lantern.webp")
            self.assertEqual(
                sprite_bytes(
                    furniture.furniture_sprite_path("paper_lantern.webp")),
                ONE_PIXEL_WEBP)
            for bad in ("../paper_lantern.webp", "paper_lantern.png",
                        "sub/paper_lantern.webp"):
                with self.subTest(bad=bad):
                    with self.assertRaises(ValueError):
                        furniture.furniture_sprite_path(bad)
            with self.assertRaises(FileNotFoundError):
                furniture.furniture_sprite_path("missing.webp")

    def test_runtime_document_reads_the_registry(self):
        registry = self.base / "furniture.json"
        registry.write_text(json.dumps(good_document()), encoding="utf-8")
        with patch.object(furniture, "FURNITURE_JSON", registry):
            self.assertEqual(furniture.runtime_furniture(),
                             good_document())


if __name__ == "__main__":
    unittest.main()
