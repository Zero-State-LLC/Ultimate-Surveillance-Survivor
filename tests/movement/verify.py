"""Cross-check U-04 reports with independently worked route vectors."""
import csv
import hashlib
import json
import re
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent


def sha(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def check_tuning():
    source = (ROOT / "contracts/gameplay-v3.json").read_text(encoding="utf-8")
    if hashlib.sha256(source.encode()).hexdigest() != "eaa00ec3d9e8cc9692eff0317164d6396d179a2ca610292e94f4b88a8b88f6a5":
        raise ValueError("001 tuning changed")
    table = json.loads(source, parse_float=Decimal)
    physics, p = table["simulation"], table["player"]
    hz = physics["tick_hz"]
    v = p["move_m_per_s"] * physics["position_units_per_m"]
    required = dict(HZ=hz, SPEED=v, DODGE=p["dodge_ticks"], COOLDOWN=p["dodge_cooldown_ticks"],
                    INVULNERABLE=p["dodge_invulnerable_ticks"])
    gd = (ROOT / "game/movement.gd").read_text(encoding="utf-8")
    for name, value in required.items():
        line = re.search(rf"^const {name} := (\d+)$", gd, re.M)
        if line is None or int(line[1]) != value:
            raise ValueError(name)
    distance = v * p["dodge_ticks"] / hz
    if not 2 * distance < table["sync"]["afterimage_min_net_dodge_q8"] <= 3 * distance:
        raise ValueError("recheck burst multiple")
    return table["identity"]


def vector(mode, seed, recipe_digest, versions):
    # Each hub is 64 m from its neighbor. The first landing is at 24 m,
    # the second at 40 m. Entry is strict. Equality belongs to the pad.
    quick = mode == "quick"
    last = 960 if quick else 2666
    if quick:
        crossings = [(427, "32"), (640, "23")]
    else:
        crossings = [(428, "31"), (641, "22"), (1280, "33"), (1493, "24"),
                     (2133, "34"), (2346, "23")]
    events = []

    def event(tick, kind, payload, other="124"):
        events.append(dict(tick=tick, phase=3, ordinal=0, insertionSeq=0,
                           primaryId="124", secondaryId=other, eventType=kind, payload=payload))

    ground = "21"
    for tick, new in crossings + [(last + 321, "35")]:
        event(tick, "groundChanged", {"from":ground}, new)
        ground = new
    event(last + 326, "dodgeStarted", dict(x=6240, z=0))
    event(last + 343, "dodgeEnded", dict(netSquared=1036 ** 2))
    event(last + 498, "groundChanged", {"from":"35"}, "25")

    bindings = dict(ruleset="ruleset", content="content", arena="arena", generator="generator",
                    command="commands", replay="replay", profile="save")
    identity = {field + "Version": versions[key] for field, key in bindings.items()}
    identity.update(recipeDigest=recipe_digest, mode=mode, seed=seed, difficulty="normal", loadout="civicPulse")
    player = dict(id="124", x=16377, y=1024, z=0, carryX=36, carryZ=0, surface="25",
                  facingX=127, facingZ=0, originX=6240, originZ=0, dodgeTicks=0,
                  cooldownTicks=0, invulnerableTicks=0)
    state = dict(identity=identity, player=player, tick=last + 817,
                 gates=["open", "quick"] if quick else ["open"])
    return dict(state=sha(state), ticks=state["tick"], mode=mode, seed=seed, ordered=sha(events), events=len(events))


def verify(directory, matrix):
    versions = check_tuning()
    with (ROOT / "tests/world/evidence/world.csv").open(encoding="utf-8", newline="") as f:
        recipes = {(r["mode"], r["seed"]): r["recipe_sha256"] for r in csv.DictReader(f)}
    seeds = ["0"] * 3
    if matrix:
        seeds.extend(str(i) for i in range(1, 99))
        seeds.append("18446744073709551615")
    expected = [vector(mode, seed, recipes[mode, seed], versions)
                for mode in ("quick", "standard", "daily") for seed in seeds]
    for part in ("source", "pack"):
        lines = (directory / f"{part}.txt").read_text(encoding="utf-8-sig").splitlines()
        facts = [json.loads(line) for line in lines if line.startswith("{")]
        if any(s in line for line in lines for s in ("ERROR", "WARNING", "FAIL")):
            raise ValueError(f"{part} contains engine or test errors")
        if len(facts) != len(expected) or lines[-1] != "movement failures 0":
            raise ValueError(f"{part} is incomplete")
        for observed, want in zip(facts, expected):
            if observed != want:
                raise ValueError(f"{part} mismatch, observed {observed} expected {want}")
    print("PASS movement,", len(expected), "runs per target,", 2 * sum(r["ticks"] for r in expected), "ticks")


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", nargs="?", type=Path)
    parser.add_argument("--matrix", action="store_true")
    args = parser.parse_args()
    verify(args.directory or HERE / "evidence", args.directory is None or args.matrix)
