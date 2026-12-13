"""Inspect the pinned Git objects offline. Counts describe manifests, not a compiled target."""
import hashlib
import os
import re
import subprocess
import sys
import tomllib
from pathlib import Path

PIN = "1f224e74359c9cd189a8b968c1f23434897ff290"
source = Path(sys.argv[1])


def git(*args):
    return subprocess.check_output(
        ["git", "-C", source, *args], env={**os.environ, "GIT_NO_LAZY_FETCH": "1"}
    )


def read(path):
    return git("show", PIN + ":" + path)


def toml(path):
    return tomllib.loads(read(path).decode())


def package_id(entry):
    return entry["name"], entry["version"]


if git("rev-parse", "HEAD").decode().strip() != PIN:
    raise ValueError("unexpected Earth Online revision")
workspace = toml("native/Cargo.toml")["workspace"]
members = workspace["members"]
crates = {name: toml(f"native/{name}/Cargo.toml") for name in members}
direct = {name: set(crate.get("dependencies", {})) for name, crate in crates.items()}
print("Workspace", len(members), workspace["package"]["license"])
for name, crate in sorted(crates.items()):
    pkg = crate["package"]
    print(name, pkg["version"], pkg["license"], "deps", len(direct[name]), ",".join(sorted(direct[name])))
files = set(git("ls-tree", "-r", "--name-only", PIN, "native").decode().splitlines())
print("Build scripts", sorted(name for name in members if f"native/{name}/build.rs" in files))

lock = toml("native/Cargo.lock")["package"]
external = {package_id(p) for p in lock if p["name"] not in members}
registry = [p for p in lock if p.get("source", "").startswith("registry+")]
print("Locked", len(lock), "third-party", len(external), "registry", len(registry),
      "checksummed", sum("checksum" in p for p in registry))
print("Non-registry", sorted(external - set(map(package_id, registry))))

table = read("THIRD_PARTY_NOTICES.md").decode().split("## Rust crate licences")[1]
declared = set()
for count, group in re.findall(r"^\| `[^`]+` \| (\d+) \| (.*) \|$", table, re.M):
    items = group.split(", ")
    if len(items) != int(count):
        raise ValueError("unexpected licence row format")
    declared.update(tuple(item.split()) for item in items)
print("Declared", len(declared), "missing", sorted(external - declared), "extra", sorted(declared - external))

for seed in ["eo-kit", "eo-street", "eo-streetscape", "eo-data", "eo-props"]:
    parts = {seed}
    while True:
        deps = set().union(*(direct[name] for name in parts))
        more = (deps & crates.keys()) - parts
        if not more:
            break
        parts.update(more)
    print(seed, "local", len(parts), sorted(parts), "external names", len(deps - parts), sorted(deps - parts))

for path in ["native/Cargo.toml", "native/Cargo.lock", "LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md",
             "native/vendor/wgpu-hal/EARTH-ONLINE.md", "scripts/assets/build-street-props-v2.py"]:
    print(path, hashlib.sha256(read(path)).hexdigest())
