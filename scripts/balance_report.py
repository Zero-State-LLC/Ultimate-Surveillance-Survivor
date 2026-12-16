"""Combine completed Standard shards into a deterministic per-build report."""
import argparse
from collections import Counter
import json
from pathlib import Path

if __package__:
    from . import balance
else:
    import balance


def validate(rows, seeds=100):
    if not 1 <= seeds <= 100:
        raise ValueError("Expected 1 to 100 consecutive seeds")
    ordered = sorted(rows, key=lambda row: row["case"])
    if [row["case"] for row in ordered] != list(range(seeds * 72)):
        raise ValueError("Missing, duplicate or unexpected attempts")
    for row in ordered:
        if row["manifest"] != ordered[0]["manifest"]:
            raise ValueError("Mixed simulation inputs")
        balance.check(row)
    return ordered


def success(row):
    if row["outcome"] != "extracted" or row["wanted"] != row["actual"]:
        return False
    if row["policy"] == "blackout":
        return row["blackout"]
    if row["policy"] == "jobs":
        return all(row["side"].get(job) == "complete" for job in ("rescue", "restore", "token"))
    return row["cameraKills"] == 0


def summarize(rows, seeds=100):
    ordered = validate(rows, seeds)
    policies = balance.report(ordered)
    for policy, stats in policies.items():
        del stats["attempts"]["wallSeconds"]
        group = [row for row in ordered if row["policy"] == policy]
        stats["fatalSources"] = Counter(row["lastDamage"]["kind"] for row in group if row["outcome"] == "death")
        stats["policyWins"] = sum(map(success, group))
        stats["winsPerSeed"] = balance.distribution([
            sum(map(success, group[start:start+24])) for start in range(0, len(group), 24)])
        stats["winsByBuild"] = {
            kit: {spec: sum(success(row) for row in group if row["identity"]["loadout"] == kit
                            and row["wanted"][1] == spec) for _, spec in balance.PATHS}
            for kit in balance.KITS
        }
    return dict(manifest=ordered[0]["manifest"], digest=balance.digest_rows(ordered),
                count=len(ordered), complete=seeds == 100, byPolicy=policies)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shards", nargs="+", type=Path)
    parser.add_argument("--seeds", type=int, default=100, help="Report a prefix of complete seeds only")
    args = parser.parse_args()
    attempts = []
    for path in args.shards:
        with path.open(encoding="utf-8") as stream:
            for line in stream:
                if not line.endswith("\n"):
                    raise ValueError("Uncommitted attempt")
                attempts.append(json.loads(line))
    print(json.dumps(summarize(attempts, args.seeds), indent=2, sort_keys=True))
