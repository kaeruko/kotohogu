"""Offline checks for reproducible and fail-fast AWS content publishing."""
from __future__ import annotations

import json
import copy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import publish_content as publisher


class PublishContentTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.webp = self.base / "frame.webp"
        self.webp.write_bytes(
            (publisher.ROOT / "assets/characters/001_shiba/idle_front_01.webp").read_bytes()
        )
        self.catalog = {
            "version": 1,
            "characters": [{"id": "038_owl", "artFolder": "038_owl"}],
            "dialogues": [{"id": "038_owl_001", "text": "こんにちは"}],
        }

    def test_snapshot_is_deterministic_and_contains_only_runtime_assets(self):
        actual_catalog = publisher.runtime_catalog()
        people = {row["id"] for row in actual_catalog["characters"]}
        story = publisher.load_story(people)
        with (patch.object(publisher, "runtime_catalog", return_value=self.catalog),
              patch.object(publisher, "load_story", return_value=story),
              patch.object(publisher, "runtime_sprite_path",
                           return_value=self.webp)):
            first, records, current = publisher.prepare(self.base / "one")
            second, second_records, current2 = publisher.prepare(self.base / "two")
        self.assertEqual(first, second)
        self.assertEqual(records, second_records)
        self.assertEqual(current, current2)
        all_images = publisher.story_images(story)
        self.assertEqual(len(records), 24 + len(all_images))
        self.assertIn('api/runtime/timed-events', [row['path'] for row in records])
        self.assertIn('api/runtime/furniture', [row['path'] for row in records])
        self.assertEqual(
            json.loads((self.base / 'one' / 'api/runtime/furniture').read_text('utf-8')),
            publisher.runtime_furniture(),
        )
        self.assertEqual(json.loads((self.base / 'one' / 'api/runtime/timed-events').read_text('utf-8')),
                         publisher.load_timed_events())
        self.assertIn("api/runtime/oyasumi", [row["path"] for row in records])
        self.assertIn("api/runtime/story", [row["path"] for row in records])
        self.assertEqual(json.loads((self.base / "one" / "api/runtime/story").read_text("utf-8")), story)
        self.assertEqual([row["path"] for row in records if row["path"].startswith("api/runtime/story-v")], [])
        self.assertTrue(all(name.endswith((".webp", ".png")) for name in all_images))
        self.assertEqual(len(first), 64)
        self.assertEqual(
            (self.base / "one" / "api/runtime/catalog").read_bytes(),
            publisher.encode_json(self.catalog),
        )
        for row in records:
            self.assertEqual(
                publisher.digest((self.base / "one" / row["path"]).read_bytes()),
                row["sha256"],
            )
            if row["path"].startswith("api/runtime/sprites/"):
                self.assertTrue(row["path"].endswith(".webp"))
            self.assertNotIn("preview", row["path"])
            self.assertNotIn("sheet", row["path"])
        manifest = json.loads((self.base / "one" / "manifest.json").read_text("utf-8"))
        self.assertEqual(manifest["releaseId"], first)
        self.assertEqual(manifest["objects"], records)
        self.assertEqual(current["basePath"], f"/releases/{first}/")
        self.assertEqual(current["manifestSha256"],
                         publisher.digest((self.base / "one" / "manifest.json").read_bytes()))

    def test_furniture_document_and_sprites_are_staged(self):
        furniture_doc = {
            "version": 1,
            "furniture": [{
                "id": "paper_lantern", "label": "ちょうちん",
                "slot": "light", "price": 40,
                "file": "paper_lantern.webp", "tiled": False,
            }],
        }
        actual_catalog = publisher.runtime_catalog()
        people = {row["id"] for row in actual_catalog["characters"]}
        story = publisher.load_story(people)
        with (patch.object(publisher, "runtime_catalog", return_value=self.catalog),
              patch.object(publisher, "load_story", return_value=story),
              patch.object(publisher, "runtime_sprite_path",
                           return_value=self.webp),
              patch.object(publisher, "runtime_furniture",
                           return_value=furniture_doc),
              patch.object(publisher, "furniture_sprite_path",
                           return_value=self.webp)):
            first, records, current = publisher.prepare(self.base / "one")
        paths = [row["path"] for row in records]
        self.assertIn("api/runtime/furniture", paths)
        self.assertIn("api/runtime/sprites/furniture/paper_lantern.webp", paths)
        self.assertEqual(
            json.loads((self.base / "one" / "api/runtime/furniture").read_text("utf-8")),
            furniture_doc,
        )
        self.assertEqual(
            (self.base / "one" / "api/runtime/sprites/furniture/paper_lantern.webp").read_bytes(),
            self.webp.read_bytes(),
        )

    def test_missing_webp_fails_before_publishing_pointer(self):
        with (patch.object(publisher, "runtime_catalog", return_value=self.catalog),
              patch.object(publisher, "load_story", return_value={"coverImage": "unused.png", "episodes": []}),
              patch.object(publisher, "story_image_bytes", return_value=b"art"),
              patch.object(publisher, "runtime_sprite_path",
                           side_effect=FileNotFoundError("missing idle sprite"))):
            with self.assertRaisesRegex(FileNotFoundError, "missing idle sprite"):
                publisher.prepare(self.base / "broken")
        self.assertFalse((self.base / "broken" / "manifest.json").exists())

    def test_non_webp_rejected_without_substitution(self):
        self.webp.write_bytes(b"not-webp")
        with (patch.object(publisher, "runtime_catalog", return_value=self.catalog),
              patch.object(publisher, "load_story", return_value={"coverImage": "unused.png", "episodes": []}),
              patch.object(publisher, "story_image_bytes", return_value=b"art"),
              patch.object(publisher, "runtime_sprite_path", return_value=self.webp)):
            with self.assertRaisesRegex(ValueError, "Invalid WebP sprite"):
                publisher.prepare(self.base / "invalid")

    def test_sprite_rejects_truncated_and_lossy_frames(self):
        data = self.webp.read_bytes()
        for invalid in (data[:-2], data.replace(b"VP8L", b"VP8 ", 1)):
            with self.subTest(header=invalid[:20]):
                self.webp.write_bytes(invalid)
                with self.assertRaisesRegex(ValueError, "Invalid WebP sprite"):
                    publisher.sprite_bytes(self.webp)

    def test_content_publisher_accepts_a_shorter_rewritten_story(self):
        actual_catalog = publisher.runtime_catalog()
        story_doc = publisher.load_story(
            {row["id"] for row in actual_catalog["characters"]}
        )
        shorter = copy.deepcopy(story_doc)
        shorter["episodes"] = shorter["episodes"][:2]
        with (patch.object(publisher, "runtime_catalog", return_value=self.catalog),
              patch.object(publisher, "load_story", return_value=shorter),
              patch.object(publisher, "runtime_sprite_path",
                           return_value=self.webp)):
            _, records, _ = publisher.prepare(self.base / "rewritten")
        saved = json.loads((self.base / "rewritten" /
                            "api/runtime/story").read_text("utf-8"))
        self.assertEqual(len(saved["episodes"]), 2)
        self.assertEqual(saved, shorter)
        self.assertEqual([row["path"] for row in records if row["path"].startswith("api/runtime/story-v")], [])

    def test_explicit_shiba_mirror_exception_only(self):
        shiba = publisher.frames_for({"id": "001_shiba"})
        owl = publisher.frames_for({"id": "038_owl"})
        self.assertNotIn("walk_left_01.webp", shiba)
        self.assertIn("walk_left_01.webp", owl)
        self.assertIn("walk_right_01.webp", shiba)
        self.assertEqual(len(shiba), 15)
        self.assertEqual(len(owl), 19)

    def test_publish_updates_only_webp_pointer_after_verification(self):
        args = SimpleNamespace(region="ap-northeast-1", stack="test", profile=None)
        calls = []

        def record_aws(_args, *command):
            calls.append(command)
            if command[:2] == ("s3", "cp") and command[2].startswith("s3://"):
                Path(command[3]).write_bytes(publisher.encode_json(pointer))

        def prepare(stage):
            (stage / publisher.STORY_IMAGES).mkdir(parents=True)
            return pointer["releaseId"], [], pointer

        pointer = {"releaseId": "a" * 64}
        with (patch.object(publisher.shutil, "which", return_value="aws"),
              patch.object(publisher, "aws_json", return_value={"Account": "test"}),
              patch.object(publisher, "stack_outputs", return_value={
                  "ContentBucketName": "bucket", "ContentDomain": "example.org"}),
              patch.object(publisher, "prepare", side_effect=prepare),
              patch.object(publisher, "verify_release", side_effect=lambda *_: calls.append(("verify",))),
              patch.object(publisher, "aws", side_effect=record_aws)):
            publisher.publish(args)
        sync = next(call for call in calls if call[:2] == ("s3", "sync"))
        self.assertEqual(sync[sync.index("--include") + 1], "*.webp")
        self.assertEqual(sync[sync.index("--content-type") + 1], "image/webp")
        self.assertNotIn("--delete", sync)
        self.assertEqual(calls[-3], ("verify",))
        self.assertEqual(calls[-2][3], "s3://bucket/releases/webp-current.json")
        self.assertEqual(calls[-1][2], calls[-2][3])
        for call in calls:
            self.assertNotIn("s3://bucket/current.json", call)

    def test_incomplete_s3_release_rejected(self):
        args = SimpleNamespace(region="ap-northeast-1", profile=None)
        with patch.object(publisher, "aws_json", return_value={
            "Contents": [{"Key": "releases/abc/api/runtime/catalog", "Size": 1}],
            "IsTruncated": False,
        }):
            with self.assertRaisesRegex(RuntimeError, "missing="):
                publisher.verify_release(
                    args, "bucket", "releases/abc/",
                    [{"path": "api/runtime/catalog", "size": 1}],
                    self.webp,
                )

    def test_aws_failure_preserves_cause_and_stderr(self):
        error = subprocess.CalledProcessError(
            42, ["aws"], output="output details", stderr="AccessDenied",
        )
        args = SimpleNamespace(region="ap-northeast-1", profile=None)
        with patch.object(publisher.subprocess, "run", side_effect=error):
            with self.assertRaises(RuntimeError) as result:
                publisher.aws(args, "s3api", "head-bucket", "--bucket", "example")
        self.assertIs(result.exception.__cause__, error)
        self.assertIn("AccessDenied", str(result.exception))
        self.assertIn("exit=42", str(result.exception))


if __name__ == "__main__":
    unittest.main()
