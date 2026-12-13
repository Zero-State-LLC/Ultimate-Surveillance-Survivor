"""U-20. Linux release executable startup with a fresh offline profile per launch.

Measure from before process creation to receipt of the title's READY line.
This includes pipe and scheduler latency. Rendering, input and shutdown are
outside the interval. OS file caches may remain warm across launches.
"""
import argparse
import json
import os
from pathlib import Path
import re
import statistics
import subprocess
import tempfile
from threading import Timer
from time import perf_counter_ns


def launch(executable):
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, HOME=home, XDG_DATA_HOME=home + "/data",
                   XDG_CONFIG_HOME=home + "/config", XDG_CACHE_HOME=home + "/cache")
        markers = []
        ready = None
        start = perf_counter_ns()
        with subprocess.Popen([executable, "--headless", "--quit-after", "3"], env=env,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as game:
            timeout = Timer(30, game.kill)
            timeout.start()
            try:
                for line in game.stdout:
                    elapsed = perf_counter_ns() - start
                    match = re.fullmatch(rb"READY Civic Pulse ([a-f0-9]{64})", line.strip())
                    if line.strip() == b"HOME Residential Wedge":
                        markers.append("home")
                    elif match:
                        ready = elapsed / 1e6, match[1].decode()
                        markers.append("ready")
                    elif b"ERROR:" in line or line.startswith(b"READY "):
                        markers.append("error")
                if game.wait():
                    raise ValueError("Launch failed or timed out")
            finally:
                timeout.cancel()
        if ready is None or markers != ["home", "ready"]:
            raise ValueError(f"Expected clean home then ready, observed {markers}")
        return ready


def measure(executable, runs):
    samples = [launch(executable) for _ in range(runs)]
    times, recipes = zip(*samples)
    if len(set(recipes)) != 1:
        raise ValueError("Launch recipe changed during measurement")
    return dict(recipe=recipes[0], ready_ms=times, median_ms=statistics.median(times))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", type=Path)
    parser.add_argument("--runs", type=int, default=10)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("need at least one launch")
    print(json.dumps(measure(args.executable.resolve(), args.runs), indent=2))
