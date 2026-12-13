"""Public CLI tests with synthetic images confined to a fresh temporary directory."""
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[1]


def png(width=1920):
    def chunk(tag, payload):
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload))

    header = struct.pack(">IIBBBBB", width, 1080, 8, 2, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"sRGB", b"\x00")
            + chunk(b"IDAT", zlib.compress(bytes((1 + width * 3) * 1080))) + chunk(b"IEND", b""))


def jpeg(width=1920):
    # Flat gray, one 8x8 block per MCU, one bit each for zero DC and end of block.
    def segment(marker, data):
        return struct.pack(">HH", marker, len(data) + 2) + data

    table = b"\x01" + bytes(16)
    return (b"\xff\xd8" + segment(0xffdb, bytes(1) + bytes([1]) * 64)
            + segment(0xffc0, struct.pack(">BHH", 8, 1080, width) + bytes([1, 1, 17, 0]))
            + segment(0xffc4, bytes(1) + table + bytes([16]) + table)
            + segment(0xffda, bytes([1, 1, 0, 0, 63, 0]))
            + bytes(width * 1080 // 256) + b"\xff\xd9")


class ReviewPacket(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.cards = root / "private cards"
        self.cards.mkdir()
        self.out = root / "review packet"
        self.report = root / "encounter.json"
        self.metadata = dict(host="linux", godot="4.7.2", linux="a"*64, windows="a"*64,
                             native_binary="b"*64, standalone_title=True,
                             sources={"lab/encounter/main.gd": "c"*64}, extra="/private/operator")
        self.report.write_text(json.dumps(self.metadata))
        self.names = [f"stop-{n:04}.png" for n in (
            0, 20, 82, 150, 65, 205, 289, 291, 808, 820, 930, 1008, 1020, 1130, 1208, 1220, 1330, 1600, 1700, 1701, 1702, 1710, 1711, 1712)]
        self.names += [f"motion-{n:04}.jpg" for n in range(3, 121, 3)]
        self.names += [f"district-0-{n:02}.jpg" for n in range(8)]
        self.names += [f"{prefix}-{n:02}.jpg" for prefix in ("cover", "cover-high") for n in range(12)]
        still, frame = png(), jpeg()
        for name in self.names:
            (self.cards / name).write_bytes(frame if name.endswith("jpg") else still)
        (self.cards / "private.exe").write_bytes(b"private")

    def build(self):
        return subprocess.run([sys.executable, "-B", ROOT / "scripts/review_packet.py",
                               "--cards", self.cards, "--encounter", self.report, "--out", self.out],
                              capture_output=True, text=True)

    def test_only_selected_bytes_and_blind_names_reach_reviewer(self):
        result = self.build()
        self.assertEqual(result.returncode, 0, result.stderr)
        review = self.out / "review"
        operator = json.loads((self.out / "operator.json").read_text())
        self.assertEqual(operator["pack_sha256"], "a"*64)
        media = operator["media"]
        self.assertCountEqual((record["source"] for record in media.values()), self.names)
        self.assertEqual({p.name for p in review.iterdir()}, {"index.html", "rubric.md", *media})
        for name, record in media.items():
            data = (review / name).read_bytes()
            self.assertEqual(data, (self.cards / record["source"]).read_bytes())
            self.assertEqual(record["sha256"], hashlib.sha256(data).hexdigest())
            self.assertNotIn(name, self.names)
        for path in (self.out / "operator.json", review / "index.html", review / "rubric.md"):
            content = path.read_text(encoding="utf8")
            self.assertNotIn("private", content)
            self.assertNotIn(str(self.out.parent), content)

    def test_offline_gallery_live_tasks_and_blank_protocol(self):
        result = self.build()
        self.assertEqual(result.returncode, 0, result.stderr)
        review = self.out / "review"
        html = (review / "index.html").read_text(encoding="utf8")
        for token in ("Play", "Previous", "Next", "B40.jpg", "C08.jpg", "A18.png", "A24.png", "D12.jpg", "E12.jpg",
                      "WASD", "muted", "headphones", "rubric.md"):
            self.assertIn(token, html)
        for token in ("stop-", "motion-", "https:", "http:", "sha256", "encounter.json"):
            self.assertNotIn(token, html)
        rubric = (review / "rubric.md").read_text(encoding="utf8")
        protocol = (ROOT / "docs/benchmark-protocol.md").read_text(encoding="utf8")
        rows = [row for row in protocol.splitlines() if row.endswith("| Yes |")]
        self.assertEqual(len(rows), 7)
        for row in rows:
            self.assertIn(row + "   |   |", rubric)

    def test_rejects_invalid_or_missing_frames_without_partial_packet(self):
        for name, data in (("stop-0000.png", png(1280)), ("stop-0291.png", png()[:-4]),
                           ("motion-0003.jpg", jpeg(1280)), ("district-0-07.jpg", jpeg()[:-10]),
                           ("cover-high-11.jpg", None), ("cover-11.jpg", None), ("motion-0120.jpg", None)):
            with self.subTest(name=name):
                path = self.cards / name
                original = path.read_bytes()
                path.unlink()
                if data is not None:
                    path.write_bytes(data)
                self.assertNotEqual(self.build().returncode, 0)
                self.assertFalse(self.out.exists())
                path.write_bytes(original)

    def test_requires_consistent_build_identity(self):
        for update in (dict(linux="0"*64), dict(host="unknown"), dict(native_binary="/private"),
                       dict(standalone_title=False), dict(sources={})):
            with self.subTest(update=update):
                self.report.write_text(json.dumps(self.metadata | update))
                self.assertNotEqual(self.build().returncode, 0)
                self.assertFalse(self.out.exists())

    def test_preserves_existing_directory(self):
        self.out.mkdir()
        note = self.out / "notes"
        note.write_text("retain")
        self.assertNotEqual(self.build().returncode, 0)
        self.assertEqual(note.read_text(), "retain")
        self.assertEqual(list(self.out.iterdir()), [note])
