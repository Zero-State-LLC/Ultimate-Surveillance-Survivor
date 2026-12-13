"""Validate actual Linux Vulkan diagnostic windows. No performance verdict."""
import json
from pathlib import Path
import sys


def check(reports):
    starts = [44, 924, 1784, 3004, 7728, 9346, 11644]
    if [r["first_tick"] for r in reports] != starts:
        raise ValueError("Missing or reordered district windows")
    for i, row in enumerate(reports):
        if (row["card"] != 1600+i or row["headless"] or row["renderer"] != "forward_plus"
                or row["driver"] != "vulkan" or (row["width"], row["height"]) != (1920, 1080)
                or not row["release"] or row["seed"] != "20261212"):
            raise ValueError("Wrong export or display settings")
        if row["time_of_day"] != ("dusk" if i < 3 else "twilight" if i == 3 else "night"):
            raise ValueError("Wrong time of day on district route")
        frames = row["frames"]
        if len(frames) != 12:
            raise ValueError("Incomplete window")
        for j, sample in enumerate(frames):
            if (sample["tick"] != starts[i]+j or sample["frame"] != frames[0]["frame"]+j
                    or not sample["rss_bytes"] or sample["delta_us"] <= 0 or sample["active_jobs"] < 0):
                raise ValueError("Invalid sample")
        print(row["scene"], "warm or loading frames", sum(not f["stream_idle"] for f in frames))
    for i, caption in [(4, "HURT 6 UP  /  RING LEFT"), (5, "LINE RIGHT")]:
        if reports[i]["caption"] != caption:
            raise ValueError("Replay lost active tactical feedback")


if __name__ == "__main__":
    check(json.loads(Path(sys.argv[1]).read_text(encoding="utf8")))
