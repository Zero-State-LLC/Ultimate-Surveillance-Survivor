"""Prepare an offline corridor review from a local encounter capture (#24, A14)."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil
import struct
import zlib


# Preserve route order. The second trace restarts before tick 65.
STILLS = (0, 20, 82, 150, 65, 205, 289, 291, 808, 820, 930, 1008, 1020, 1130, 1208, 1220, 1330, 1600,
          1700, 1701, 1702, 1710, 1711, 1712)
GROUPS = {
    "A": [f"stop-{n:04}.png" for n in STILLS],
    "B": [f"motion-{n:04}.jpg" for n in range(3, 121, 3)],
    "C": [f"district-0-{n:02}.jpg" for n in range(8)],
    "D": [f"cover-{n:02}.jpg" for n in range(12)],
    "E": [f"cover-high-{n:02}.jpg" for n in range(12)],
}


def rubric():
    protocol = Path(__file__).resolve().parents[1] / "docs/benchmark-protocol.md"
    rows = [line for line in protocol.read_text(encoding="utf8").splitlines() if line.endswith("| Yes |")]
    if len(rows) != 7:
        raise ValueError("Check benchmark protocol dimensions")
    return """# Corridor review

Anonymous session code ____

Give each dimension a score from 0 to 5 and a written rationale.
Cite a card, frame or live moment. Leave unobserved dimensions blank and explain why.

| Dimension | Weight | Critical | Score | Rationale |
|---|---:|---|---|---|
""" + "".join(row + "   |   |\n" for row in rows) + """
- What did you expect to happen at the edge of cover? What actually happened?
- When did you notice contact, loss of contact and incoming damage?
- Which cues changed or disappeared with sound muted? With captions toggled?
- What could you hear over the music on speakers and headphones?
- Did anything block play? Describe the moment and how to reproduce it.
"""


GALLERY = """<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Corridor review</title>
<style>
body {background:#101822;color:#f3f5fa;font:1rem/1.5 system-ui;margin:1rem auto;width:94%}
a {color:#93edde} p,li {max-width:78ch} button,select {font:inherit;padding:.3em}
img {width:100%;height:65vh;object-fit:contain;background:black;display:block;margin:.6em 0}
</style>
<h1>Corridor review</h1>
<h2>First, play the live build</h2>
<p>Follow the on-screen objective. Use WASD or arrows to move, Space to dodge and Tab to cycle
targets. R retries. Escape pauses and resumes after releasing movement. Q quits.</p>
<ol>
<li>Play with sound on. Listen for changes near cover, during contact and before impacts.
Try both speakers and headphones where available. Note any cues masked by music.</li>
<li>Press M to toggle sound. Retry muted and compare the same situations.
While paused, C toggles captions, T changes text size, F changes motion and H changes detail.</li>
</ol>
<h2>Then inspect the captures</h2>
<p>A01–04 and A05–08 show separate runs. Compare A09–11 with A12–14 and A15–17
at matching moments. B samples the second of those three settings. C follows A18.
Compare A19–21 with A22–24 and D with E. Watch how the foreground changes as you pass behind cover.
Playback is silent and approximate. Click the image for native size.</p>
<select aria-label="Sequence" id="group">
<option value="A">A · Stills</option><option value="B">B · 20 fps</option>
<option value="C">C · 60 fps</option>
<option value="D">D · 15 fps</option>
<option value="E">E · 15 fps</option></select>
<button id="prev">Previous</button> <button id="play" disabled>Play</button>
<button id="next">Next</button> <span id="position"></span>
<a id="full" target="_blank" rel="noopener"><img id="frame" alt="Selected gameplay capture"></a>
<p>Complete a local copy of the <a href="rubric.md" download>blank rubric</a>.
Use only your anonymous session code. No responses are collected here.</p>
<script>
const groups = MEDIA;
const el = id => document.getElementById(id);
const group = el('group'), play = el('play');
let index = 0, timer;
function show(step) {
  const files = groups[group.value];
  index = (index + step + files.length) % files.length;
  el('full').href = el('frame').src = files[index];
  el('position').textContent = files[index] + ' / ' + files.length;
}
function stop() {
  clearInterval(timer);
  timer = null;
  play.textContent = 'Play';
}
group.onchange = () => {
  stop();
  index = 0;
  play.disabled = group.value === 'A';
  show(0);
};
el('prev').onclick = () => { stop(); show(-1); };
el('next').onclick = () => { stop(); show(1); };
play.onclick = () => {
  if (timer) return stop();
  play.textContent = 'Pause';
  timer = setInterval(() => show(1), 1000 / ({B:20,C:60,D:15,E:15}[group.value]));
};
group.onchange();
</script></html>
"""


def read_input(path, limit):
    if path.is_symlink() or not path.is_file() or path.stat().st_nlink != 1:
        raise ValueError(f"Expected regular input {path.name}")
    with path.open("rb") as stream:
        data = stream.read(limit + 1)
    if not data or len(data) > limit:
        raise ValueError(f"Unexpected size for {path.name}")
    return data


def valid_png(data):
    # Accept the native 8-bit RGB(A) output, without embedded text or profiles.
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        return False
    pos = 8
    compressed = bytearray()
    stride = 0
    while pos + 12 <= len(data):
        size = int.from_bytes(data[pos:pos+4], "big")
        tag = data[pos+4:pos+8]
        end = pos + 8 + size
        if end + 4 > len(data) or zlib.crc32(data[pos+4:end]) != int.from_bytes(data[end:end+4], "big"):
            return False
        chunk = data[pos+8:end]
        if pos == 8:
            if tag != b"IHDR" or size != 13 or chunk[9] not in (2, 6):
                return False
            if chunk != struct.pack(">IIBBBBB", 1920, 1080, 8, chunk[9], 0, 0, 0):
                return False
            stride = 1 + 1920 * (3 if chunk[9] == 2 else 4)
        elif pos == 33 and tag == b"sRGB" and chunk == b"\x00":
            # Godot 4.7.2 libpng writes a one-byte perceptual rendering intent.
            pass
        elif tag == b"IDAT":
            compressed.extend(chunk)
        elif tag == b"IEND" and not size and end + 4 == len(data):
            decoder = zlib.decompressobj()
            pixels = decoder.decompress(compressed, stride * 1080 + 1)
            return (decoder.eof and not decoder.unused_data and len(pixels) == stride * 1080
                    and max(pixels[::stride]) <= 4)
        else:
            return False
        pos = end + 4
    return False


def valid_jpeg(data):
    # Native baseline JPEG envelope only. Full entropy decoding belongs to the viewer.
    if not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9"):
        return False
    pos = 2
    seen = set()
    while pos + 4 < len(data) and data[pos] == 255:
        marker = data[pos+1]
        length = int.from_bytes(data[pos+2:pos+4], "big")
        end = pos + 2 + length
        if length <= 2 or end >= len(data) - 2:
            return False
        body = data[pos+4:end]
        if marker == 0xe0:
            if len(body) != 14 or not body.startswith(b"JFIF\0"):
                return False
        elif marker == 0xc0:
            if len(body) not in (9, 15) or body[:5] != struct.pack(">BHH", 8, 1080, 1920):
                return False
        elif marker == 0xda:
            return ({0xdb, 0xc0, 0xc4} <= seen and len(body) in (6, 10)
                    and not re.search(rb"\xff[^\x00\xd0-\xd7]", data[end:-2]))
        elif marker not in (0xdb, 0xc4, 0xdd):
            return False
        seen.add(marker)
        pos = end
    return False


def build(cards, encounter, out):
    if cards.is_symlink() or not cards.is_dir() or out.resolve().is_relative_to(cards.resolve()):
        raise ValueError("Use separate capture and output directories")
    raw = read_input(encounter, 2 << 20)
    report = json.loads(raw)
    hashes = (report["linux"], report["native_binary"], report["sources"]["lab/encounter/main.gd"])
    if (report["linux"] != report["windows"] or report["host"] not in ("linux", "windows")
            or report["standalone_title"] is not True
            or not all(re.fullmatch("[a-f0-9]{64}", digest) for digest in hashes)):
        raise ValueError("Invalid encounter identity")
    operator = dict(encounter_sha256=sha256(raw).hexdigest(), pack_sha256=report["linux"],
                    native_sha256=report["native_binary"], host=report["host"], media={})
    out.mkdir(mode=0o700)
    try:
        review = out / "review"
        review.mkdir()
        groups = {key: [] for key in GROUPS}
        for group, sources in GROUPS.items():
            for index, source in enumerate(sources, 1):
                data = read_input(cards / source, 16 << 20)
                validate = valid_png if source.endswith(".png") else valid_jpeg
                if not validate(data):
                    raise ValueError(f"Expected native 1080p capture {source}")
                name = f"{group}{index:02}{Path(source).suffix}"
                groups[group].append(name)
                (review / name).write_bytes(data)
                operator["media"][name] = dict(source=source, sha256=sha256(data).hexdigest())
        (review / "index.html").write_text(GALLERY.replace("MEDIA", json.dumps(groups)), encoding="utf8")
        (review / "rubric.md").write_text(rubric(), encoding="utf8")
        (out / "operator.json").write_text(json.dumps(operator, indent=2) + "\n", encoding="utf8")
    except BaseException:
        shutil.rmtree(out)
        raise


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cards", required=True, type=Path)
    parser.add_argument("--encounter", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    try:
        build(args.cards, args.encounter, args.out)
    except (OSError, ValueError, KeyError, TypeError, zlib.error) as error:
        parser.error(str(error))
