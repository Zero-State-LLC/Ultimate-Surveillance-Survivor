# Package Provenance, Rights & Native Windows Recovery Audit

**Scope:** Issue #31 · Acceptance Gates [A16, A17, and A18](../specs/acceptance.md) · Branch `neon/c-package` (branched from `integration/ultimate` commit `cb133003f031e4fd298942afe309e693320d1382`, verifying encounter build `750c2c8` and prior rollback build `33f0672`).

**Current source (Civic Seam R6, 2026-12-21):** The repository rights audit passes. The private R6 Windows package passes the engineering audit and is not cleared for distribution. No release-channel package of R6 has been built, so A16 clearance and A17 reproduction are open for R6. The results below cover earlier builds.

**Commercial Rights Update (OBSERVED — `0bc60ed`, PR `#51`, following PR `#48` / A16 PASS):**
- Repository root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`, Zero State LLC Commercial License preserving all 102 upstream notices in `Godot-notices.json`) is committed, and `scripts/audit_package.py::_has_root_license` enforces non-empty file size (`st.st_size > 0`).
- Dual reproducible commercial Windows x64 ZIPs built via `scripts/private_desktop.py --channel release --license-id LicenseRef-ZeroState-Commercial` on `0bc60ed` (`CivicPulse.pck` SHA-256 `5ff7d473fd68772184bcee25efe073e17917514999674a92dfd3cb3d7f6b89de`, `501,484` B, `152` PCK entries reconciled vs `141` in the `cb13300` baseline below; `zip1 == zip2` SHA-256 `f362c96ffcd857f64d3a8dba24c310c9ae3b62e469199b524d303a0a2f2cddec`, `109,915,290` B, 55.0% of 200 MB budget) pass `scripts/audit_package.py --require-commercial-clearance` with **`commercial_release_cleared: true`**, `0` failures, `0` release blockers, `0` project `NOASSERTION` records, clean native Windows space+Unicode offline launch (`RC_0BC60ED_COMMERCIAL_EXE_EXIT=0`), and bit-identical 3-step downgrade/return profile rollback against `uss-builds/return-focus/` (`sha256 = 97b36fe1ddf87062ba65810d8de7aebbcbbe0da0fe44c4691c3b52fda0dd60ab`). Prior `6c29c92` commercial ZIP (`87b8666b…`) also passed identically.
- Remaining A17 item is **optional** Windows Authenticode signing via `scripts/sign_windows.py` when the owner supplies a local certificate thumbprint prior to external release. The original baseline Lane C audit (`cb13300` / `750c2c8`) is preserved verbatim below for provenance lineage.

---

**Baseline Status Summary (OBSERVED on `cb13300` / `750c2c8` prior to PR `#48`):**
- **Private engineering build verification (A17 technical & native Windows offline recovery):** **PASS** (unsigned private local engineering review candidate only; two independent Windows ZIPs byte-identical, native Windows x64 Unicode/space extraction & offline launch clean, native Windows vs Linux digest parity exact, native Windows downgrade-and-return rollback rehearsal passed with zero profile mutation).
- **Commercial distribution & legal rights clearance (A16):** **BLOCKED (PENDING OWNER ACTION)** — **ZERO** third-party components carry `NOASSERTION`, GPL/LGPL/AGPL, ODbL, or commercial restrictions; all 102 embedded Godot Engine component notices are reconciled. The **only** unresolved rights blockers are Zero State LLC's own project originals: the 24 procedural scripts marked `license: "NOASSERTION"` in `provenance.json`, the missing root `LICENSE` file in the repository, and the private-review-only `scope` string. No commercial distribution license is fabricated here.
- **Automated enforcement (A16/A17/A18):** Implemented in [`scripts/audit_package.py`](../scripts/audit_package.py) with TDD unit tests in [`tests/test_package_audit.py`](../tests/test_package_audit.py).

> **Evidence Labels:** Statements below are explicitly tagged **OBSERVED** (directly executed and measured in this audit), **INFERRED** (derived from observed outputs), **PROPOSED** (recommended follow-up outside Lane C file ownership), or **NOT_COMPUTABLE** (requires hardware, signing authority, or human review outside this lane).

---

## 1. Reproducible Windows Package Verification (A16 / A17)

**Host Environment (OBSERVED, anonymized):**
- **Linux build & audit host:** `Ubuntu 26.04.1 LTS` (`Linux 6.6.87.2-microsoft-standard-WSL2+ x86_64`)
- **Native Windows x64 verification host:** `Microsoft Windows NT 10.0.26300.0` (`Build 26300.10251`, `26H2`)

**OBSERVED:** Two independent builds of `CivicPulse-Windows-x64.zip` were reproduced from scratch on Linux x86_64 using [`scripts/private_desktop.py`](../scripts/private_desktop.py) against the verified `cb13300` / `750c2c8` encounter record (`Windows.pck` & `Linux.pck` SHA-256 `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080`), locked Linux Godot editor `4.7.2.stable.official.ed1daf0bf` (SHA-256 `8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e`), and locked Windows x64 release template `windows_release_x86_64.exe` (SHA-256 `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562`) into two fresh private output directories (`<PRIVATE_OUT>/zip1` and `<PRIVATE_OUT>/zip2`).

| Artifact | Size (bytes) | SHA-256 | Match vs Recorded Baseline |
|---|---:|---|---|
| Fresh build `zip1/CivicPulse-Windows-x64.zip` | 109,817,091 | `244c3b5c6e382f5b600a4b75df3c8453d8ab90cb105f7b67191af828a31a1a70` | **EXACT (byte-identical)** |
| Fresh build `zip2/CivicPulse-Windows-x64.zip` | 109,817,091 | `244c3b5c6e382f5b600a4b75df3c8453d8ab90cb105f7b67191af828a31a1a70` | **EXACT (byte-identical)** |
| Recorded `return-focus/zipa` & `zipb` | 109,817,091 | `244c3b5c6e382f5b600a4b75df3c8453d8ab90cb105f7b67191af828a31a1a70` | **EXACT (byte-identical)** |
| Prior rollback build `33f0672` (`focusring`) | 109,816,979 | `e6544f54b05bbdc9a28ca1d65cbf122249b959020219a73c8c98dcb417da19e1` | Separate prior baseline (diff: `lab/encounter/home.gd` only) |

### ZIP Metadata & Storage Budget Audit (OBSERVED)
- **CRC integrity (`zipfile.testzip()`):** `None` (all 7 members valid).
- **Member ordering & allowlist:** Exactly 7 members in canonical sorted order; zero duplicate names; zero archive/entry comments; zero extra fields; first local header at byte offset `0`.
- **ZIP slip protection:** Zero relative traversal (`..`), zero leading slashes, zero backslashes; all 7 names are flat root filenames.
- **Deterministic attributes:** Every entry uses `ZIP_STORED` (`compress_type = 0`), DOS timestamp `(1980, 1, 1, 0, 0, 0)`, `create_system = 3`, `external_attr = 0o100644 << 16`.
- **Storage budget vs Brotato 200 MB target ([`docs/survival-comparison.md`](survival-comparison.md)):**
  - Unpacked member total: **109,816,343 bytes** (104.73 MiB / 109.82 MB)
  - Archive size on disk: **109,817,091 bytes** (104.73 MiB / 109.82 MB)
  - Margin below 200 MB decimal (200,000,000 B): **90,183,657 bytes free (54.9% of budget)**
  - Margin below 200 MiB binary (209,715,200 B): **99,898,857 bytes free (52.4% of budget)**

---

## 2. Complete Reconciliation of All 7 Shipped ZIP Members (A16)

**OBSERVED** from `zip1/CivicPulse-Windows-x64.zip` and [`contracts/build-lock.json`](../contracts/build-lock.json):

| Shipped Member | Size (B) | CRC-32 | SHA-256 | Source / Upstream Pin | License | Attribution | Build Recipe | Distribution Status |
|---|---:|---|---|---|---|---|---|---|
| `CivicPulse.exe` | 109,268,480 | `0x1ee85628` | `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` | Official Godot `4.7.2-stable` `Godot_v4.7.2-stable_export_templates.tpz` (`templates/windows_release_x86_64.exe`), SHA-512 pinned in `contracts/build-lock.json` | MIT (`Expat`) + embedded third-party notices in `Godot-notices.json` | Godot Engine contributors & third-party authors in `Godot-notices.json` | Unmodified copy of locked template via `scripts/private_desktop.py` | Third-party binary permitted under MIT/permissive notices (unsigned; no Authenticode signature) |
| `CivicPulse.pck` | 407,524 | `0x39daf9eb` | `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080` | 142 staged project inputs from `game/`, `lab/districts/`, `lab/relay/`, `lab/encounter/` (reconciled in Section 3) + generated presets (`4236cfc1...`) | `NOASSERTION` (Zero State LLC project originals) | Zero State LLC project | `scripts/private_desktop.py` -> `scripts/verify_encounter.py` -> Godot `4.7.2` `--export-pack Windows` | **Private engineering review only** (pending owner license decision) |
| `Godot-notices.json` | 116,083 | `0x76da0453` | `3a08d17dba9082cba19262d07ec5b58ede94695cfb5efa2d9132eb84fcff8eb4` | Generated from locked Godot `4.7.2` editor `Engine.get_license_text()`, `Engine.get_copyright_info()`, `Engine.get_license_info()` | MIT + bundled third-party notice texts (19 licenses, 102 components) | Godot Engine & upstream authors | `scripts/private_desktop.py:notices()` | Required legal notice artifact; must accompany `CivicPulse.exe` |
| `Operations.cmd` | 84 | `0xda68ceb8` | `b549e792cbbc844ad3382270a2d115a7d4dc15778380b3346566917743bcdf96` | Generated deterministic ASCII CRLF wrapper (`scripts/private_desktop.py:launcher("operations")`) | `NOASSERTION` (project original; repo root `LICENSE` missing) | Zero State LLC project | `scripts/private_desktop.py` | Private engineering review only |
| `README.txt` | 1,054 | `0x78605fd1` | `495e5c1a1230d673d25a6598232c4be354c6821dfde5c1ec6a80dd1b8adaf073` | Generated UTF-8 CRLF engineering instructions (`scripts/private_desktop.py:README`) | `NOASSERTION` (project original; repo root `LICENSE` missing) | Zero State LLC project | `scripts/private_desktop.py` | Private engineering review only |
| `Tutorial.cmd` | 82 | `0xe0be9988` | `82f230632791ab7895a5d3141acaf6e770b75375d10e7299ed4a5fc0671d16de` | Generated deterministic ASCII CRLF wrapper (`scripts/private_desktop.py:launcher("tutorial")`) | `NOASSERTION` (project original; repo root `LICENSE` missing) | Zero State LLC project | `scripts/private_desktop.py` | Private engineering review only |
| `provenance.json` | 23,036 | `0x78070a35` | `63498a75a678a744d42855859ffea8add271f16f0cabdc7fc16c8654ebe5e93c` | Generated manifest binding all 143 source SHA-256s, 24 procedural recipes, 6 payload SHA-256s, 7 tooling SHA-256s, and engine pin | `NOASSERTION` (project original; repo root `LICENSE` missing) | Zero State LLC project | `scripts/private_desktop.py:payload()` | Private engineering review only |

### Launcher & README Audit (OBSERVED)
- **`Tutorial.cmd` (82 B, ASCII CRLF):** `@echo off\r\nsetlocal DisableDelayedExpansion\r\n"%~dp0CivicPulse.exe" -- --tutorial\r\n` — Safe: disables delayed expansion (`!` safe), quotes `%~dp0`, does NOT forward untrusted `%*`, no network or external commands.
- **`Operations.cmd` (84 B, ASCII CRLF):** `@echo off\r\nsetlocal DisableDelayedExpansion\r\n"%~dp0CivicPulse.exe" -- --operations\r\n` — Same hardened contract.
- **Unicode `%~dp0` probe on Windows `cmd.exe` (OBSERVED):** A dry-run probe batch file in a space+Unicode directory (`... 夜`) verified `cmd.exe /d /c` expanded `%~dp0` accurately and resolved sibling files (`FOUND_SELF=YES`).
- **`README.txt` (1,054 B, UTF-8 CRLF):** Explicitly discloses private unsigned engineering review status, pending rights/human/GPU/controller gates, offline operation, SHA-256 verification, rollback procedure, isolated profile path `%APPDATA%\ultimate-encounter-test\ultimate-v3`, `provenance.json`, and `Godot-notices.json`. Contains zero personal paths, zero secrets, and zero external URLs.

### Build Tooling Pin Reconciliation (OBSERVED)
All 7 tooling scripts in `provenance.json:tooling_sha256` and all 143 input files in `provenance.json:source_sha256` matched the `cb13300` checkout byte-for-byte with **0 mismatches**:
- `contracts/build-lock.json`: `fc337c95c788d50ff5d496decbb8bed6690e18c0cd6174d95c8b2af549529b9e`
- `scripts/check_platforms.py`: `fa38bba3354af44e78da8a3d67fadb7a20b1b3bed88f980fcc64e64cb2558cce`
- `scripts/private_desktop.py`: `c800ceb499f6c859c937c32148b9fd4f5d52d737745aa37f5c5ce69e43fc6920`
- `scripts/verify_build.py`: `741c74e7e3cee7323bdf815b3bc50e93ce21c4a668dffb109b2b7f16b07bd4ed`
- `scripts/verify_encounter.py`: `faff8891e7b2006e5a490727a4bd31b0bccca45e6900e9aed1c36005747c520c`
- `scripts/verify_relay.py`: `bc0b4026b019886d965e2cd01a7c2368adf76a33f442c2404daa4a82840a53ae`
- `tests/contact/check.gd`: `7d5610cdf4d02cfda6bf9fb323a7e7fb74c40e6a30d9a16bc33fbdf804ec5552`
- Staged `export_presets.cfg` (`generated_presets_sha256`): `4236cfc151f5a1ca900a1a74aa3ab71e59bff9e73db16f4a6c8fd3f19b51ba0b` (not packed into `CivicPulse.pck`).

---

## 3. Complete Reconciliation of All 141 Resources Packed Inside `CivicPulse.pck` (A16)

**OBSERVED** via two independent inspections:
1. Binary Godot PCK v4 parser (`scripts/audit_package.py:parse_pck`): `magic = GDPC`, `format_version = 4`, `godot_version = 4.7.2`, `flags = 0x2` (`PACK_REL_FILEBASE`), `file_base = 112`, `dir_offset = 399,584`, `total = 407,524` bytes, **0 trailing bytes**, **141 entries**, **141/141 embedded MD5 checksums valid**.
2. Live Godot 4.7.2 engine VFS walk (`DirAccess` over `res://` with `--main-pack CivicPulse.pck`): **`GODOT_RES_COUNT 141`**, matching the binary parser 1:1.

### Category Summary (141 Packed Entries, 0 Unmapped)
- **66** compiled GDScript bytecode files (`*.gdc`) — 1:1 with the 66 admitted `.gd` sources (`lab/encounter/runner.gd` is staged as `courier.gd` -> `courier.gdc`).
- **66** GDScript remap files (`*.gd.remap`) — 1:1 with the 66 `.gdc` files (`path="res://<stem>.gdc"`).
- **4** verbatim shader source files (`cover.gdshader`, `frontage.gdshader`, `pavement.gdshader`, `shore.gdshader`) — all 4 match their repository source SHA-256 byte-for-byte.
- **1** compiled binary scene (`.godot/exported/133200997/export-3070c538c03ee49b7677ff960a3f5195-main.scn`) + **1** scene remap (`main.tscn.remap`) — derived from `lab/relay/main.tscn`.
- **1** compiled project settings file (`project.binary`) — derived from `lab/encounter/project.godot`.
- **1** UID cache (`.godot/uid_cache.bin`) — derived from the 70 staged `*.uid` files (`66 .gd.uid` + `4 .gdshader.uid`).
- **1** global script class cache (`.godot/global_script_class_cache.cfg`) — 8 bytes (`list=[]`).
- **0** external textures, meshes, fonts, audio files, or geographic datasets. Every visual and audio asset is procedurally synthesized at runtime from the audited project scripts and shaders.

### Full 141-Resource Packed Inventory

All 141 resources below are built via `scripts/verify_encounter.py` + `scripts/private_desktop.py` using locked Godot `4.7.2.stable.official.ed1daf0bf`. Source SHA-256 previews in the table are truncated to 16 hex characters for readability; full 64-character source SHA-256 digests for all 143 inputs are recorded in `provenance.json:source_sha256` inside `CivicPulse-Windows-x64.zip` (SHA-256 `63498a75a678a744d42855859ffea8add271f16f0cabdc7fc16c8654ebe5e93c`) and verified verbatim by `scripts/audit_package.py --zip <ZIP> --repo .`.

| # | Packed Resource (`res://...`) | Category | Size (B) | Packed SHA-256 | Source Path | Source SHA-256 | License | Attribution | Distribution Status |
|---:|---|---|---:|---|---|---|---|---|---|
| 1 | `.godot/exported/133200997/export-3070c538c03ee49b7677ff960a3f5195-main.scn` | `compiled_scene` | 673 | `361112ed8b8be4da64489e2a63bcbe3c3341a006a5fc6f95246e03baf3696691` | `lab/relay/main.tscn` | `a737cab289dabba7…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 2 | `.godot/global_script_class_cache.cfg` | `class_cache` | 8 | `f61aa7ad3097022d6a9d110ca3f73fa7bb348ec2cf9a6e7c9523574dc75f5a16` | `Godot export class cache` | Derived (Godot export) | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 3 | `.godot/uid_cache.bin` | `uid_cache` | 2027 | `27cdc9fe1a5df7b70dc1feb4c1c16cb6076c2ccacbb77a12afea44377209c29b` | `staged *.uid files` | Derived (Godot export) | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 4 | `alerts.gd.remap` | `gdscript_remap` | 33 | `d15afd1c0f9524be9d70bcfb1a2039a354735d40c31660af7a17841714dcebdd` | `game/alerts.gd` | `44b695003a4a17b9…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 5 | `alerts.gdc` | `compiled_gdscript` | 3046 | `193c9f3a0e60666143f1e4c0aed3f5e09519588c2049325991a19a2b1d1db220` | `game/alerts.gd` | `44b695003a4a17b9…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 6 | `appeal.gd.remap` | `gdscript_remap` | 33 | `7df8f643ef1e00bb689b266ef1a4c4e270648e179eccb68989e0e765e3bd61b2` | `lab/encounter/appeal.gd` | `a34e04d7e85fc91a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 7 | `appeal.gdc` | `compiled_gdscript` | 883 | `679271246d4a53f56d03110a2c0d7005e2c61d79391b263532c174e9f265db4c` | `lab/encounter/appeal.gd` | `a34e04d7e85fc91a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 8 | `archive.gd.remap` | `gdscript_remap` | 34 | `bd185d7adf2092bcd4e87f3f8141d720b91dfa40da0dabf37d8afe735342a1d4` | `lab/encounter/archive.gd` | `32bcff22a167d1a4…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 9 | `archive.gdc` | `compiled_gdscript` | 5689 | `fe0482c7a5977539e7e80a24972f4ed5a50ab2602f1cba329b5e1d98083ca859` | `lab/encounter/archive.gd` | `32bcff22a167d1a4…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 10 | `arsenal.gd.remap` | `gdscript_remap` | 34 | `47244394bb6d01be97fd794a5dcd11cd85ec0550ec3db2647e30c09b2d423366` | `game/arsenal.gd` | `76834affa6bd1fe4…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 11 | `arsenal.gdc` | `compiled_gdscript` | 9722 | `629acee0346b062912249c21f36c2506175cbdf0c76b4db1ccc14d203c97f583` | `game/arsenal.gd` | `76834affa6bd1fe4…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 12 | `atmosphere.gd.remap` | `gdscript_remap` | 37 | `e52415059280f236ccf6369d4c9bafde31fc2c092b0c37fdc30ce7fdc2f060de` | `lab/districts/atmosphere.gd` | `2020c86f6116ed67…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 13 | `atmosphere.gdc` | `compiled_gdscript` | 3358 | `64043e3d3b030bb52f519887dfb7c5837637f74cdf7c55b70a7794b6d3bdaad3` | `lab/districts/atmosphere.gd` | `2020c86f6116ed67…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 14 | `awards.gd.remap` | `gdscript_remap` | 33 | `da564372ec2733282aa6e29655a46eb549366406a0f2244106c06755ad4034f0` | `lab/encounter/awards.gd` | `9e3172f66f29b192…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 15 | `awards.gdc` | `compiled_gdscript` | 3916 | `92e344d84be759a3239ac28b2308d9371362e5e2415df4f364e8d2fc47a7dab8` | `lab/encounter/awards.gd` | `9e3172f66f29b192…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 16 | `bindings.gd.remap` | `gdscript_remap` | 35 | `d91ef70a59e350c1ba233fcaf220589606d926f7a5c78d947931ca7993d2e4df` | `lab/encounter/bindings.gd` | `a303686282059ea5…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 17 | `bindings.gdc` | `compiled_gdscript` | 4213 | `3ad344ea30c6b2694ebd0775da2539d57f225838c34e649aa26f0b6cc76628e8` | `lab/encounter/bindings.gd` | `a303686282059ea5…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 18 | `calendar.gd.remap` | `gdscript_remap` | 35 | `c3ce51cd0f5813938d3b892a989ce944c3bf9ee424cf9401a628d5cd5fb3bd08` | `lab/encounter/calendar.gd` | `ad0a07a844434f91…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 19 | `calendar.gdc` | `compiled_gdscript` | 1506 | `3ac61cd7d9a586bf173b7b986f75fe695472c78ebb3bf6f48353187394282987` | `lab/encounter/calendar.gd` | `ad0a07a844434f91…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 20 | `choices.gd.remap` | `gdscript_remap` | 34 | `44517952638b467a245ebd24b2dcd500a1d7abced2d5f6e551a0d29d1b3406a1` | `game/choices.gd` | `012ed44e5137dfd8…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 21 | `choices.gdc` | `compiled_gdscript` | 3624 | `82f220824f0bc85db2aee708764a8fdeaf541e41dca30612635c5ba101099fdf` | `game/choices.gd` | `012ed44e5137dfd8…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 22 | `city.gd.remap` | `gdscript_remap` | 31 | `6a6cc91db24a33813440db2403944c8ef2083b61f9f3c8696878051dc51cda32` | `lab/districts/city.gd` | `d2217c6ce7f00551…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 23 | `city.gdc` | `compiled_gdscript` | 5875 | `28fe1a8b4a18755fe152f93b5d6fc20519af3f3a01c9138d6d34bf8cc063bf78` | `lab/districts/city.gd` | `d2217c6ce7f00551…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 24 | `contact.gd.remap` | `gdscript_remap` | 34 | `f0cccb8c43928f552051fb94e24407e72e6b7b8a015af544294db1464488dfb5` | `game/contact.gd` | `9e804abcfe273460…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 25 | `contact.gdc` | `compiled_gdscript` | 7706 | `833cf235d6232e3d95baae8ab2dcfffa8dfec5559716582e6c4313ae945019e6` | `game/contact.gd` | `9e804abcfe273460…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 26 | `contracts.gd.remap` | `gdscript_remap` | 36 | `cc959328dcab7e37618bb819c3d377b6b53238c5df34bfc072855b9c255803fa` | `game/contracts.gd` | `b9cd7317aa905aad…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 27 | `contracts.gdc` | `compiled_gdscript` | 3427 | `e99d3d101a4b3a67ef88345215c2157b1471ad449e84d4b0d65135c0d39f2d71` | `game/contracts.gd` | `b9cd7317aa905aad…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 28 | `courier.gd.remap` | `gdscript_remap` | 34 | `4a0b36209c742495547596c8ccfa2b7e148f6bd82be812319712f646c1579db6` | `lab/encounter/runner.gd` | `9e9ad666caff74d0…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 29 | `courier.gdc` | `compiled_gdscript` | 8040 | `2263e8a6bfcaebd73092975816615cb376abc77c1ee2f8192bde7bf39c2e695c` | `lab/encounter/runner.gd` | `9e9ad666caff74d0…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 30 | `cover.gdshader` | `shader_source` | 2437 | `c3ca7416729bc7938c17bc76e0ecdd0e46e401adb612117f7d8eca5514a6e6fd` | `lab/districts/cover.gdshader` | Matches packed SHA-256 | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 31 | `crossings.gd.remap` | `gdscript_remap` | 36 | `346f6506c3081494cbab2672e827859880da09a6cfa0b59934fb10b0bc659592` | `lab/encounter/crossings.gd` | `cce94cc89ac87748…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 32 | `crossings.gdc` | `compiled_gdscript` | 3527 | `566c1a3c73f5e0ff559ef7511063a7babd6b2fcf92f7ddc173db7a0036805d97` | `lab/encounter/crossings.gd` | `cce94cc89ac87748…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 33 | `cues.gd.remap` | `gdscript_remap` | 31 | `08b996419a01da9592c890f7b64f89a0ab133fbec95227edf4a1ebd5872f6d91` | `lab/relay/cues.gd` | `0ae4ba49428d3499…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 34 | `cues.gdc` | `compiled_gdscript` | 2135 | `5cb39080ecf5c99925f9a7393d5a5cb64ac4dcac7a522c71183e0b05c244a030` | `lab/relay/cues.gd` | `0ae4ba49428d3499…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 35 | `daemon.gd.remap` | `gdscript_remap` | 33 | `4e3ef5d528e2bc8cf19396a85d0d3080e92e5d8e93a3ba8ab32f115cc2cdab65` | `game/daemon.gd` | `43ee337b8bae0a2a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 36 | `daemon.gdc` | `compiled_gdscript` | 3320 | `cc6db84f0666294705693046b76f73d8793a2f9b87764dd62efe5a36b6118bc7` | `game/daemon.gd` | `43ee337b8bae0a2a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 37 | `daemon_view.gd.remap` | `gdscript_remap` | 38 | `e8d368b6d898cdd0bd81a814ffd13cd90503e2d61c1db9950d4b5270f1a791a2` | `lab/encounter/daemon_view.gd` | `3fd02c90aed8f33e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 38 | `daemon_view.gdc` | `compiled_gdscript` | 2664 | `9f81b56cb1934b286591a3c6b60bb3d88a7a2ac35f7203cfec8f91c4831fc993` | `lab/encounter/daemon_view.gd` | `3fd02c90aed8f33e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 39 | `departure.gd.remap` | `gdscript_remap` | 36 | `eb07255d826dd5e6538e9ee3e0eecb440427755c46945b3fa6f7c74a57176ff1` | `lab/encounter/departure.gd` | `4cdef43f5134cdec…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 40 | `departure.gdc` | `compiled_gdscript` | 1095 | `80a1c690ade3a06ed0e7823704d551f8bdf651dd223530ac59d45ed165ab3121` | `lab/encounter/departure.gd` | `4cdef43f5134cdec…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 41 | `detour.gd.remap` | `gdscript_remap` | 33 | `3c64016745728f37d484655ae74d403ca7b6071e339098e5110a73f7b7c7081d` | `lab/encounter/detour.gd` | `21a619d111dc726b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 42 | `detour.gdc` | `compiled_gdscript` | 2221 | `080e9e51799c1002ad77233ee6ed6ff3f753e490570bfdfb3302012a6d5bc8c7` | `lab/encounter/detour.gd` | `21a619d111dc726b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 43 | `director.gd.remap` | `gdscript_remap` | 35 | `f2ab02bb2af027799de46759326211c16dbbfc2fa060dae0596a604edaf04346` | `game/director.gd` | `c9693c2b9f9803b0…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 44 | `director.gdc` | `compiled_gdscript` | 17198 | `b2886b732ca5b42c1b277333ec3334bdee3be0975d834f3df3c2b1ff1d4d7197` | `game/director.gd` | `c9693c2b9f9803b0…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 45 | `district_review.gd.remap` | `gdscript_remap` | 42 | `35416d5bca65e061da57668aad4f5c53661e0d5da496ec499e5106b52dce4331` | `lab/encounter/district_review.gd` | `082b7187aac46c60…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 46 | `district_review.gdc` | `compiled_gdscript` | 3936 | `d75b2927c2d1b08d70c73e76d31f87da0408d00747d0a7c03714dc4fb49fbe56` | `lab/encounter/district_review.gd` | `082b7187aac46c60…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 47 | `encounter.gd.remap` | `gdscript_remap` | 36 | `85bde7c37436681aa089889c3a74fd6aab1e4005ca5dcb1bf78cb5f4e5e6f2aa` | `game/encounter.gd` | `a20c9ee69edf8ff0…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 48 | `encounter.gdc` | `compiled_gdscript` | 13230 | `e994225f132863b50c29027710eb5885b574f1f6832a89f90118cbc9f4f46495` | `game/encounter.gd` | `a20c9ee69edf8ff0…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 49 | `evening.gd.remap` | `gdscript_remap` | 34 | `6e4a8747215e891d78557c9c3a6c385fc9e9a967975ba838d1791dc94822cb6a` | `lab/encounter/evening.gd` | `ff3d0465591ebd3e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 50 | `evening.gdc` | `compiled_gdscript` | 2802 | `28480e227f5790ef507d7ca43c56e457923ef652da15c11bd9e709b7b06be707` | `lab/encounter/evening.gd` | `ff3d0465591ebd3e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 51 | `extraction.gd.remap` | `gdscript_remap` | 37 | `11c703b931b8d97ae4c1b3ebd20a4467b84b70d3c089490d1d8e56f90d4e0caf` | `game/extraction.gd` | `6f7f171f94390bc5…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 52 | `extraction.gdc` | `compiled_gdscript` | 1401 | `52d265b49d95a0c33b3c6334076296895ea010319348c525d4a9768aa17cf859` | `game/extraction.gd` | `6f7f171f94390bc5…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 53 | `frontage.gd.remap` | `gdscript_remap` | 35 | `79bd066fd6a65b034827c995310ac9bb76344778dde6dd4e06e024812843f1e6` | `lab/districts/frontage.gd` | `b652cd546949bf1b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 54 | `frontage.gdc` | `compiled_gdscript` | 7519 | `45bb13d6be660b5525a3751baa73f465b95af10ee6b6bf6821f86e962f1252a2` | `lab/districts/frontage.gd` | `b652cd546949bf1b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 55 | `frontage.gdshader` | `shader_source` | 933 | `108da87b13a81ae0a3907271d16071bab45ec11faedd577f5fe4f205b13c8b93` | `lab/districts/frontage.gdshader` | Matches packed SHA-256 | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 56 | `ghost.gd.remap` | `gdscript_remap` | 32 | `20e529448637944e7f237bfed04def51ad2183faf75f64b3f3a2b30b0e3c9d5e` | `lab/encounter/ghost.gd` | `1620e699b0111cd1…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 57 | `ghost.gdc` | `compiled_gdscript` | 1824 | `fc1fab9da807c7cabe9ab15f7290a32f48a0055f7e8ccbbae43d70342d6c0bae` | `lab/encounter/ghost.gd` | `1620e699b0111cd1…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 58 | `ghost_review.gd.remap` | `gdscript_remap` | 39 | `db517cb5c89e1f437d9fdfcdcf24bb0b8039769ef6dad85d0fb668e791752731` | `lab/encounter/ghost_review.gd` | `6fd4861951e0ac1d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 59 | `ghost_review.gdc` | `compiled_gdscript` | 920 | `2ae563d0980f02e52b51d93025b13387f5eedcc63ed579c616269aa8c4863023` | `lab/encounter/ghost_review.gd` | `6fd4861951e0ac1d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 60 | `history.gd.remap` | `gdscript_remap` | 34 | `f2d76cfb5b4d23ed40351053e1d95060c3f7edd76272b6d2ce79679cbda2fc7e` | `lab/encounter/history.gd` | `a3a8d657c1c89c88…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 61 | `history.gdc` | `compiled_gdscript` | 9017 | `d51afc2bc51688438f5fc00b8977da2e52c2226fb8a0c7a796c5bac607ddaafa` | `lab/encounter/history.gd` | `a3a8d657c1c89c88…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 62 | `home.gd.remap` | `gdscript_remap` | 31 | `957c8d3b2f591be338f4d9be9d665c6d1e816724c0d229958efa4679d68cdfc6` | `lab/encounter/home.gd` | `2d6df1349be01d3d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 63 | `home.gdc` | `compiled_gdscript` | 4455 | `56f7acb1ffeb4078969e921d48e895bc72a1fd3254b44c6980d5759df6ca4b13` | `lab/encounter/home.gd` | `2d6df1349be01d3d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 64 | `impact.gd.remap` | `gdscript_remap` | 33 | `9f0cb286d0337cdc00f94ad8bcefd9753226b56fb3425ac73eac51db60f9cbc7` | `lab/encounter/impact.gd` | `4d5838c42fc3183f…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 65 | `impact.gdc` | `compiled_gdscript` | 5944 | `776397a8c3c418cf9ca02b5c9a036f9a18c79246bc52d10b230772656d3cf690` | `lab/encounter/impact.gd` | `4d5838c42fc3183f…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 66 | `journal.gd.remap` | `gdscript_remap` | 34 | `4dece58acfb4fbd673ae6549fddad7867c8384426250630ca5217e0658e1ed3d` | `lab/encounter/journal.gd` | `e8f4f3319750926d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 67 | `journal.gdc` | `compiled_gdscript` | 5504 | `d1c31272bbb5831ccaa9f7b7cbca0b8a2779e665011559b3802cb79255f18529` | `lab/encounter/journal.gd` | `e8f4f3319750926d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 68 | `journey.gd.remap` | `gdscript_remap` | 34 | `b7dbe6aea1539fb89fef16824728df7a54bb28be80dd1324b409a19dca9b9dd9` | `lab/encounter/journey.gd` | `729d9256513b5c99…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 69 | `journey.gdc` | `compiled_gdscript` | 1288 | `e3a463140b7bae526135e4fb28e5cd3c717301ddeb1c7d6c5c202c5f6b93154e` | `lab/encounter/journey.gd` | `729d9256513b5c99…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 70 | `large.gd.remap` | `gdscript_remap` | 32 | `dead8ea382592343f66acfdd2f40de30f73eb2949f7dafae5242eff55b936625` | `lab/encounter/large.gd` | `3c354740392571d6…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 71 | `large.gdc` | `compiled_gdscript` | 10959 | `8ceaf5228eef428a4a0d6fa4a77880748e22fcda442af563999a343b9b5ca8d1` | `lab/encounter/large.gd` | `3c354740392571d6…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 72 | `lessons.gd.remap` | `gdscript_remap` | 34 | `91f96be4213ea29ad47ad3c0af43e229415c09b7448285c0b7672be39496dd99` | `lab/encounter/lessons.gd` | `a74c77137f87cc34…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 73 | `lessons.gdc` | `compiled_gdscript` | 3125 | `c227d7fffa020fe27201102af5b4da04193cd5f69eafe52d55af08ea67eedf6d` | `lab/encounter/lessons.gd` | `a74c77137f87cc34…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 74 | `main.gd.remap` | `gdscript_remap` | 31 | `973e0aeab662d1689eadf1dcd3f73cbbb221874786663fb0100c3ad10fb9cd17` | `lab/encounter/main.gd` | `5f23fc6695d2783c…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 75 | `main.gdc` | `compiled_gdscript` | 39442 | `e0fac43d025c8838c1d73ed976e3405cb3f05e40fb09176cefbaa0d74b9191b6` | `lab/encounter/main.gd` | `5f23fc6695d2783c…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 76 | `main.tscn.remap` | `scene_remap` | 97 | `d9c97331527c6a3b9104e4fa99f521a20116b428cb40fad052d76a8c7ffd0500` | `lab/relay/main.tscn` | `a737cab289dabba7…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 77 | `moderate.gd.remap` | `gdscript_remap` | 35 | `89249861f43125c288ae2246aed67c53099270f7bbab814938506686b4e2f471` | `game/moderate.gd` | `318e7f09eb371292…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 78 | `moderate.gdc` | `compiled_gdscript` | 3887 | `627ead57f3b042e1f8a7bf4bc25aedc46549ad47a2f0cbd845989c1976788180` | `game/moderate.gd` | `318e7f09eb371292…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 79 | `moderate_view.gd.remap` | `gdscript_remap` | 40 | `ff2945f7db90f401f830f8c8babfe620802e36f6778b511e7e149e1a884e90a8` | `lab/encounter/moderate_view.gd` | `fc30bf48fce8a93e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 80 | `moderate_view.gdc` | `compiled_gdscript` | 3444 | `63ccbad7dc5c16b1cf08d88646d75fb821482b3082c624b0758d6de6e34f4b11` | `lab/encounter/moderate_view.gd` | `fc30bf48fce8a93e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 81 | `movement.gd.remap` | `gdscript_remap` | 35 | `3f3f9dd4b90c8067c3d216c37a82dcfc9d8b599a6e2a2f96ab9c3bb715b755e5` | `game/movement.gd` | `182e7d541170e9b7…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 82 | `movement.gdc` | `compiled_gdscript` | 5326 | `c709d38f507e518097db017b1a40739dfec76c1227726c5723c24c1b626a97e7` | `game/movement.gd` | `182e7d541170e9b7…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 83 | `movement_input.gd.remap` | `gdscript_remap` | 41 | `96588644cd6b746f14c5092c2301a9ee3e700357012efd4100e650d5647cb8ab` | `game/movement_input.gd` | `3569b0646315139d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 84 | `movement_input.gdc` | `compiled_gdscript` | 1234 | `205091789764cae63d0efd9f2b3a8ffbdff911bc084d9ed85ed9e41d16aad274` | `game/movement_input.gd` | `3569b0646315139d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 85 | `nodes.gd.remap` | `gdscript_remap` | 32 | `a1399ed07a3e62d44ab3566ba5fb6a64065ba11c2632fa08e21d5793f89c8655` | `game/nodes.gd` | `2ece8c366bf274aa…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 86 | `nodes.gdc` | `compiled_gdscript` | 3360 | `49a7792228c6906587b09759d8f617f9a44281385d82d4c19ed85db55f58c07c` | `game/nodes.gd` | `2ece8c366bf274aa…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 87 | `options.gd.remap` | `gdscript_remap` | 34 | `293339a2c447a3fa0cb2f5cffd36282bc7a6d6e02329c33d78dece92bca47c99` | `lab/encounter/options.gd` | `7f1b717680e9101e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 88 | `options.gdc` | `compiled_gdscript` | 7137 | `216e84be7952fad8f91ddb21b3b6efcf24a0c1c49f39d08513300cfaffde81c2` | `lab/encounter/options.gd` | `7f1b717680e9101e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 89 | `overlay.gd.remap` | `gdscript_remap` | 34 | `32a24a7c49b1eba63af1cb4f0fc386ec2483582ded8703b12e2fb43b4e747341` | `lab/encounter/overlay.gd` | `6276dfa42950216b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 90 | `overlay.gdc` | `compiled_gdscript` | 39148 | `ecba6d852f4056dd5056506f5db72a2bc527ece4a64135d14810ba242c1d9e50` | `lab/encounter/overlay.gd` | `6276dfa42950216b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 91 | `pavement.gdshader` | `shader_source` | 5383 | `abe22f36ac786c3648110866d8446f6f9d07b589b0b3e2ebbf657491f7334911` | `lab/districts/pavement.gdshader` | Matches packed SHA-256 | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 92 | `playback.gd.remap` | `gdscript_remap` | 35 | `f14c130e79875d3c935b660b30f655e1e67595031edbb8012b72a4278b08ab7c` | `lab/encounter/playback.gd` | `5d250a2da491375a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 93 | `playback.gdc` | `compiled_gdscript` | 3276 | `46744f8768d77337afdb219ef0805846a0e8c9bf1b35e0711c201afd0fdf025f` | `lab/encounter/playback.gd` | `5d250a2da491375a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 94 | `plaza.gd.remap` | `gdscript_remap` | 32 | `636e0ca209993df24d353da08c0d703dfbb105c6e97c2834450a88d2ec1c54e0` | `lab/encounter/plaza.gd` | `3657e2ad2f4b4a6e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 95 | `plaza.gdc` | `compiled_gdscript` | 5065 | `2fa8d512d08bb285360db1377fd2afe586033181836563878421e22d936f1440` | `lab/encounter/plaza.gd` | `3657e2ad2f4b4a6e…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 96 | `project.binary` | `compiled_project` | 865 | `14144a350ccc535a24417bde5b3e9ff70620629fa5352630e228b15e6397a844` | `lab/encounter/project.godot` | `6a2fe666ebe183de…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 97 | `pulse.gd.remap` | `gdscript_remap` | 32 | `bd219539818dc0d0f3042cda19f0398fb961f1fe5a6e95d3fd35181d6e9cc7f0` | `game/pulse.gd` | `6f644f0d84b81516…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 98 | `pulse.gdc` | `compiled_gdscript` | 7488 | `47ebe31c3899606f944b473d5dc1229f36b5d12aab0a8bf5fdc3af88e2bc13d2` | `game/pulse.gd` | `6f644f0d84b81516…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 99 | `quay.gd.remap` | `gdscript_remap` | 31 | `6008c8dab936101ee5a5f65ad55b85fad82a6211398141ac65b4b12db6cbeaf5` | `lab/encounter/quay.gd` | `4ec77b228c906212…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 100 | `quay.gdc` | `compiled_gdscript` | 4095 | `5c41769fd1b2ffa85aeb6b2001e4ba25ab774889e07aa8de73fe522eb3cbaea4` | `lab/encounter/quay.gd` | `4ec77b228c906212…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 101 | `rain.gd.remap` | `gdscript_remap` | 31 | `b0a96f4a07716df8139cee536ac144f41e6bc4cc89358048b690cfd2375e46fe` | `lab/encounter/rain.gd` | `bf0df57e7f9c630c…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 102 | `rain.gdc` | `compiled_gdscript` | 3003 | `d525dddf0d7920375acbff760d46663a2acfe72d9c6c13d13893d01478487aa9` | `lab/encounter/rain.gd` | `bf0df57e7f9c630c…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 103 | `receipt.gd.remap` | `gdscript_remap` | 34 | `5d6a7a1337bffba9f25c3a7613ea4d3a8dd02b7eabb2be06d39ae247915e2906` | `lab/encounter/receipt.gd` | `0cadef7f0d6b0111…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 104 | `receipt.gdc` | `compiled_gdscript` | 4314 | `c331fefe84b5e45d319c4d195358cdb6c5921bfa85a7d4d0583da14d15d8c781` | `lab/encounter/receipt.gd` | `0cadef7f0d6b0111…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 105 | `residency.gd.remap` | `gdscript_remap` | 36 | `56807974f6a682a4e746dcd3a6017288eb52c310e72f9f25bb10376560f3cddd` | `lab/districts/residency.gd` | `44496ee798c5f861…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 106 | `residency.gdc` | `compiled_gdscript` | 3378 | `563f6a849a521dbf1e7301294e1c8aab4399693d4d4aeeaff99303a4561c9895` | `lab/districts/residency.gd` | `44496ee798c5f861…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 107 | `review_metrics.gd.remap` | `gdscript_remap` | 41 | `66e7d379a189c1bd2cc02514e08acce5528dcac0dfbfa3c2fe1c6871b9e0ad97` | `lab/encounter/review_metrics.gd` | `590eb43090d71753…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 108 | `review_metrics.gdc` | `compiled_gdscript` | 3090 | `f4ecf3bae429ba654a46d9cf7a27c1edac6ea59ef10188a76a27455d6b027689` | `lab/encounter/review_metrics.gd` | `590eb43090d71753…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 109 | `roles.gd.remap` | `gdscript_remap` | 32 | `81aaa7120cf4f2ca8cdda301db02ba6338416c0041edfefe24247e723feec2b8` | `game/roles.gd` | `0b294df01782106b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 110 | `roles.gdc` | `compiled_gdscript` | 6474 | `3bd4f8133068e1b34d2d70a901ec55501bd34e71bc1fcad7406bd07f7c6e4da8` | `game/roles.gd` | `0b294df01782106b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 111 | `route.gd.remap` | `gdscript_remap` | 32 | `1c29dd73f5b544b5d4c23c936453df18c1051cf0c3d33b2ceeef4374c613372c` | `lab/encounter/route.gd` | `37336a2204bd42c7…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 112 | `route.gdc` | `compiled_gdscript` | 2314 | `8b291e391a140a2c2a73950a04f2c5d59e1a5918394a1d55bc82cb792e342378` | `lab/encounter/route.gd` | `37336a2204bd42c7…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 113 | `score.gd.remap` | `gdscript_remap` | 32 | `7d031a682c1b51f96507ec502aebaf08b4146909b29357ca287e15298d87b37e` | `lab/encounter/score.gd` | `50797f4d4e82e897…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 114 | `score.gdc` | `compiled_gdscript` | 5847 | `dbc82339dea6cd8e7d540a572d52d7a64ccb3c107ac4bfc9c18ddfd0d6ec3810` | `lab/encounter/score.gd` | `50797f4d4e82e897…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 115 | `shore.gdshader` | `shader_source` | 662 | `70cd34e5dcaa361b3776604459cbb07ebd766912d3e5373b413e323b7ce098b8` | `lab/districts/shore.gdshader` | Matches packed SHA-256 | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 116 | `signals.gd.remap` | `gdscript_remap` | 34 | `49f9cfb325b195d3061511ad1eea2cc345190c971c22a79ae443fe6880b09c2c` | `lab/encounter/signals.gd` | `78d7b487e25dfeca…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 117 | `signals.gdc` | `compiled_gdscript` | 17885 | `52411c202838b87ad37f556e032da32dfcadad5eab528e359bef410dc5b62006` | `lab/encounter/signals.gd` | `78d7b487e25dfeca…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 118 | `spatial.gd.remap` | `gdscript_remap` | 34 | `38f38f14a182304f9e0e1f3cdaf8cc8b516410dd23ce20553a7fd7b026f2f1d1` | `lab/encounter/spatial.gd` | `f08fb97f495bef4b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 119 | `spatial.gdc` | `compiled_gdscript` | 8900 | `2137565b08ac159f3c423dfda4ffd0a6cf6e8490576b6da246d419051ea51630` | `lab/encounter/spatial.gd` | `f08fb97f495bef4b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 120 | `stream.gd.remap` | `gdscript_remap` | 33 | `81d1428f3d8daa80646fa446f5b47d5bb1e29b5150df5d062df5815935f03856` | `lab/districts/stream.gd` | `70936f3f73af073d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 121 | `stream.gdc` | `compiled_gdscript` | 1328 | `fe065620b004844b05663e4782cdcfbc955cba9714fca806a4dcfae9dc18badd` | `lab/districts/stream.gd` | `70936f3f73af073d…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 122 | `street_detail.gd.remap` | `gdscript_remap` | 40 | `c379c9ddf9fa9e72bd9abccd74013ebb64ea8a144a6e954efb044f128ead2f92` | `lab/encounter/street_detail.gd` | `4533aff6da52cf01…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 123 | `street_detail.gdc` | `compiled_gdscript` | 3370 | `f582731ab71f784f944a4b40c412a7bf3191b4f76dc790fcc44aa8afde7e5f39` | `lab/encounter/street_detail.gd` | `4533aff6da52cf01…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 124 | `tape.gd.remap` | `gdscript_remap` | 31 | `eee4c1c1e9ac3f1cd87c71241f1bb1d602a20b471bbbb6e5b459a6ae84d7b740` | `lab/encounter/tape.gd` | `1c13f5ccb94a31bb…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 125 | `tape.gdc` | `compiled_gdscript` | 3004 | `3e1d7aeb04a32366efb33c6d22c9ca594cdde1387323051ddf6d7233045e231d` | `lab/encounter/tape.gd` | `1c13f5ccb94a31bb…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 126 | `tour.gd.remap` | `gdscript_remap` | 31 | `fe2fb3cb5cbb9cbd2804e5f0da53e5a35e6842f88137c921241a8a5c7e13db34` | `lab/encounter/tour.gd` | `6b87ee9187f92a4a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 127 | `tour.gdc` | `compiled_gdscript` | 1245 | `b6ad331dc39169152d9a688b85b6cdc61d42924f7a85f7a6e5bc05553e29b45e` | `lab/encounter/tour.gd` | `6b87ee9187f92a4a…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 128 | `transit.gd.remap` | `gdscript_remap` | 34 | `38291f40ca5b6313e2b4ab127453259380dad92ed181ddba2252c50744209612` | `lab/encounter/transit.gd` | `35d1b2d1ad430703…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 129 | `transit.gdc` | `compiled_gdscript` | 5552 | `d8b79c5e62beed1aa87c0f804ab391f39e66ce758557226a1147ee4e3abd1e72` | `lab/encounter/transit.gd` | `35d1b2d1ad430703…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 130 | `traversal.gd.remap` | `gdscript_remap` | 36 | `a45611652e45d39620a46dc7c71f708521e74093116c615436ad2d341500e1f2` | `game/traversal.gd` | `50cb5f0f72216440…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 131 | `traversal.gdc` | `compiled_gdscript` | 3831 | `11f0c5ae498a197314852c8ae5a1e261334799ab2ea747dca131b0f528dec67e` | `game/traversal.gd` | `50cb5f0f72216440…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 132 | `tribunal.gd.remap` | `gdscript_remap` | 35 | `d5a6faf80a6e71d55ca1cae50cdfe0c9fe335e6096f3b13edfca3996c30e10f2` | `game/tribunal.gd` | `e4af8eeb960ef76b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 133 | `tribunal.gdc` | `compiled_gdscript` | 4005 | `db2b1cbb0fd5b6b33e9f865d68242eb23bf8af87c005a25dfa4c90508565483d` | `game/tribunal.gd` | `e4af8eeb960ef76b…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 134 | `world_geometry.gd.remap` | `gdscript_remap` | 41 | `17dfcb547408362838383e7a38b896d832f8576c99a49628ad6b75d4a22f810a` | `game/world_geometry.gd` | `76c0200edb917be3…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 135 | `world_geometry.gdc` | `compiled_gdscript` | 7118 | `06ffe040b2b366e9e97af64dc353b27ef0cfd6863eaadb8a959eb6e2f73660c4` | `game/world_geometry.gd` | `76c0200edb917be3…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 136 | `world_recipe.gd.remap` | `gdscript_remap` | 39 | `e6ab741d9dc46cf04671e7fbf9cb03417dfff64832406c05648db824ea5fcb5a` | `game/world_recipe.gd` | `b757d06f5f14a851…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 137 | `world_recipe.gdc` | `compiled_gdscript` | 6698 | `0a0ad06592657190824f6d026165049bffecf9c7ef47f80dd40002e238dd560b` | `game/world_recipe.gd` | `b757d06f5f14a851…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 138 | `world_rng.gd.remap` | `gdscript_remap` | 36 | `ca9e27e639979dd538fa70c76ce2c65cf3ca0bf23195aaf85696f2114952876f` | `game/world_rng.gd` | `208b445dd888d8d4…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 139 | `world_rng.gdc` | `compiled_gdscript` | 1796 | `193656350dea6541559e259722aeea912d9a0ea7613f51e1d65d48a8333b2fc9` | `game/world_rng.gd` | `208b445dd888d8d4…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 140 | `world_source.gd.remap` | `gdscript_remap` | 39 | `4171d9985ce9ab452870324ef7b479ba3238deced1959fba3b7e8ecbf8b5bfae` | `game/world_source.gd` | `eb48e10da13f4e30…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |
| 141 | `world_source.gdc` | `compiled_gdscript` | 1785 | `063f4d4a9f26535d3be4d3e6fc479350a906759b12414a33cda4f9b469506eb1` | `game/world_source.gd` | `eb48e10da13f4e30…` | `NOASSERTION` (project original) | Zero State LLC project | Private engineering review only |

---

## 4. `Godot-notices.json` Third-Party License & Obligation Audit (A16)

**OBSERVED** by parsing all entries in shipped `Godot-notices.json` (116,083 bytes, SHA-256 `3a08d17dba9082cba19262d07ec5b58ede94695cfb5efa2d9132eb84fcff8eb4`):
- **Engine license:** MIT (`Expat`) — `Godot Engine contributors (2014-present); Juan Linietsky, Ariel Manzur (2007-2014)`.
- **Total embedded third-party/engine component entries:** **102 components** comprising **106 licensed parts** referencing **18 active license identifiers** (+ 1 unreferenced historical license text `WOL` exported in Godot's 19-entry `licenses` dictionary).
- **Disallowed license scan:** **0 GPL**, **0 LGPL**, **0 AGPL**, **0 SSPL**, **0 ODbL**, **0 CC-BY-NC / CC-BY-ND**, **0 proprietary/commercial-restricted**, **0 unknown**, and **0 `NOASSERTION`** third-party components.

### License Family Breakdown (106 Component Parts across 102 Components)

| License Family | Parts | Exact Identifiers Observed | Commercial Bundling & Notice Notes |
|---|---:|---|---|
| MIT / Expat | 42 | `Expat` (40), `HarfBuzz` (1, "Old MIT"), `X11` (1) | Permissive; retain copyright & license notice (`Godot-notices.json`). |
| BSD | 18 | `BSD-3-clause` (16), `BSD-2-clause` (2) | Permissive; retain copyright & disclaimer (`Godot-notices.json`). |
| Apache-2.0 | 16 | `Apache-2.0` (16) | Permissive with patent grant; retain notices (`Godot-notices.json`). |
| Zlib | 6 | `Zlib` (6) | Permissive; no attribution required in binaries, retained anyway. |
| OFL-1.1 (fonts) | 5 | `OFL-1.1` (5: Inter, JetBrains Mono, Noto Sans, Open Sans, Vazirmatn) | Permits commercial bundling inside games; fonts may not be sold standalone; retain OFL notice. |
| Dual / Combined Permissive | 11 | `Expat and Zlib` (3), `Unlicense or Expat` (2), `Unlicense or MIT-0` (1), `Apache-2.0 or Expat` (1), `Expat and Apache-2.0` (1), `BSD-3-clause and Expat` (1), `BSD-3-clause and IJG` (1), `CC0-1.0 and Apache-2.0` (1) | All permissive / public-domain / IJG notice-retaining terms; satisfied by `Godot-notices.json`. |
| Public Domain / CC0 / Unlicense | 2 | `CC0-1.0` (1), `Unlicense` (1) | Public domain dedication / waiver. |
| FreeType (`FTL`) | 1 | `FTL` (The FreeType Project) | Permissive with credit requirement ("Portions of this software are copyright © The FreeType Project"), satisfied by `Godot-notices.json`. |
| Boost (`BSL-1.0`) | 1 | `BSL-1.0` (Clipper2) | Permissive; binary distribution requires no notice, retained anyway. |
| Unicode | 1 | `Unicode` (ICU4C) | Permissive; retain Unicode notice (`Godot-notices.json`). |
| glslang | 1 | `glslang` (`thirdparty/glslang/*`) | Core glslang is BSD-3/BSD-2/MIT/Apache-2.0 + NVIDIA permissive preprocessor license. Notice text explicitly states *"Bison was removed long ago. You can build glslang from the source grammar, using tools of your choice, without using bison or any bison files"* (historical GPL-3-with-bison-exception text does not infect shipped builds). |
| CC-BY-4.0 (attribution) | 1 | `CC-BY-4.0` (Godot Engine logo `misc/logo/*`) | Attribution satisfied by `Godot-notices.json`; logo is also disabled in runtime (`boot_splash/show_image=false`). |
| **MPL-2.0 (weak file-level copyleft)** | **1** | `MPL-2.0` (`CA certificates` — `thirdparty/certs/ca-bundle.crt`) | Weak file-level copyleft only: requires disclosing modifications to `ca-bundle.crt` if modified. Shipped template is the **unmodified** official Godot 4.7.2 binary (`d34d36f3...`) and runtime makes zero network calls. Mention of GPL/LGPL/AGPL inside the MPL-2.0 text is solely Section 1.12's standard "Secondary License" definition. |

---

## 5. Contamination, Privacy, Secret & External Asset Audit (A16 / A17)

**OBSERVED** via `scripts/audit_package.py` across all **7 ZIP members**, all **141 PCK payloads**, and all **597 repository files** (594 baseline tracked files + 3 new Lane C audit files, including all 150+ files inside tracked `docs/evidence/u01.zip`):

| Audit Dimension | Shipped ZIP & `CivicPulse.pck` | Shipped Source Trees (`game/`, `lab/`) | Docs / Research / Audit / Tests (`docs/`, `specs/`, `contracts/`, `scripts/`, `tests/`) | Result |
|---|---|---|---|---|
| **Earth Online code/data** (`eo-data`, `eo-render`, `eo-kit`, `eo-street`, `eo-streetscape`, `eo-look`, `eo-sky`, `eo-water`, `eo-sim`, `eo-agents`, `eo-props`, `earthonline`, `duolahypercho`) | **0 hits** | **0 hits** | 9 documentation/research/audit files citing upstream references or scanner rules only (no copied code or data) | **CLEAN** |
| **OSM / ODbL derived datasets** (`ODbL`, `OpenStreetMap`, `DataSF`, `Overpass`, `.osm`, `.pbf`, `.geojson`) | **0 hits** | **0 hits** | 7 policy/research/audit/test files documenting ODbL quarantine policy or scanner rules only (zero OSM/DataSF/USGS datasets present) | **CLEAN** |
| **Legacy `SS-godot` / `SS-runtime` / `SS-specs` files or media** | **0 hits** | **0 hits** | 31 docs/contracts/oracle-verification/audit reference files (zero legacy media, scenes, or game packs shipped) | **CLEAN** |
| **External unlicensed binary media** (`.png/.jpg/.glb/.wav/.ogg/.ttf/.otf`, etc.) | **0 files** in `CivicPulse.pck` | **0 files** in `game/` and `lab/` | Only 2 engineering evidence artifacts in `docs/evidence/` (`u01.zip` sanitized logs, `u02/synthetic-failure.png` synthetic diagram — neither is packaged) | **CLEAN** |
| **Credentials, tokens, private keys** (`ghp_`, `github_pat_`, `AKIA`, `BEGIN ... PRIVATE KEY`, `xox*`, `sk-`) | **0 hits** | **0 hits** | **0 hits** (including inside `docs/evidence/u01.zip`) | **CLEAN** |
| **Personal paths** (`<WIN_DRIVE>:\Users\...`, `/home/<user>/`, `/mnt/.../Users/`, `/Users/<user>/`) | **0 hits** | **0 hits** | **0 hits** (including inside `docs/evidence/u01.zip`) | **CLEAN** |

---

## 6. Honest `NOASSERTION` & Rights Clearance Analysis (A16)

**OBSERVED — ZERO fabricated commercial clearance:**
1. **Third-party `NOASSERTION` count:** **0**. Every third-party component embedded in `CivicPulse.exe` has a verified permissive (or unmodified MPL-2.0 CA bundle) license in `Godot-notices.json`.
2. **Project-original `NOASSERTION` count:** All **24 procedural visual/audio recipes** in `provenance.json:assets.records` (plus the broader repository originals in `game/` and `lab/`) carry `license: "NOASSERTION"`, and the repository root contains **no `LICENSE` file**.
3. **Distribution classification:** This package is strictly an **unsigned private local engineering review candidate** (`scope: "Private local engineering review only. No release or redistribution."`) pending Zero State LLC's explicit rights decision.

### Exact 24 Procedural Scripts Carrying `NOASSERTION` in `provenance.json`

| Recipe ID | Kind | Repository Source | SHA-256 | Procedural Output |
|---|---|---|---|---|
| `encounter.atmosphere` | visual | `lab/districts/atmosphere.gd` | `2020c86f6116ed67e6ed436ab1b9a89bed16ef4ddf9211e1b2fcaa4d303df1a3` | district light, weather and water |
| `encounter.city` | visual | `lab/districts/city.gd` | `d2217c6ce7f0055131a5f4e5ad7402238f7ec2ffd83d273a62c3ff0f9ebd6b02` | courts, streets, walls and links |
| `encounter.frontage` | visual | `lab/districts/frontage.gd` | `b652cd546949bf1b8557fd42b0101c0a7333c4426175c83e2b9dee7e2acfe452` | facades and street furniture |
| `encounter.daemon_view` | visual | `lab/encounter/daemon_view.gd` | `3fd02c90aed8f33ed534e901c0591ec349e17ae0f5e9f1f8fb252b39de6ca313` | Daemon |
| `encounter.evening` | visual | `lab/encounter/evening.gd` | `ff3d0465591ebd3ecbf2fee2e0646d96f410ce6fb361707c4ed80bd99b239148` | dusk, twilight, moonlight and street lamps |
| `encounter.ghost` | visual | `lab/encounter/ghost.gd` | `1620e699b0111cd1f9825e4fdcbb40d390096cb674b0dcfca7329d5f6ce24871` | translucent local replay courier |
| `encounter.history` | visual | `lab/encounter/history.gd` | `a3a8d657c1c89c88de38edc455c18a475cfd52503adf1474f7a78b4b0a786586` | private run list and receipt details |
| `encounter.home` | visual | `lab/encounter/home.gd` | `2d6df1349be01d3d080c5b9e36fd298190bcdb71fb37955ebbf1aaf2a549fb5f` | dusk title and mode navigation |
| `encounter.impact` | visual | `lab/encounter/impact.gd` | `4d5838c42fc3183f8e7d28397cf86e0c5794245da5ebc3bed13c85aa36559575` | recoil and dodge trail |
| `encounter.large` | visual | `lab/encounter/large.gd` | `3c354740392571d6ff7d5ba20abcc151df8f00ad38118fc6a1083ee19cbae09e` | enlarged HUD |
| `encounter.main` | visual | `lab/encounter/main.gd` | `5f23fc6695d2783c55b6e94013148845c86ff895b8e78adaab900ee40577c44d` | enemy silhouettes |
| `encounter.moderate_view` | visual | `lab/encounter/moderate_view.gd` | `fc30bf48fce8a93e8808f28e1e102e8f46325bf4f1d613af2b72468404732e4f` | Moderate |
| `encounter.options` | visual | `lab/encounter/options.gd` | `7f1b717680e9101ea9a9f46a4c177026f49d4976923f505522121b00d2d4da94` | display, sound and feedback settings |
| `encounter.overlay` | visual | `lab/encounter/overlay.gd` | `6276dfa42950216b47a353a77c5769771cd3e281dbb00a4ec14a903ae48c5fb8` | combat, objective and field graphics |
| `encounter.plaza` | visual | `lab/encounter/plaza.gd` | `3657e2ad2f4b4a6e724004ad7b2ff04864808f99e95964d7b250dd56cf0f4412` | Court mosaic and Grid paint |
| `encounter.quay` | visual | `lab/encounter/quay.gd` | `4ec77b228c906212b57f8dba344c3229132d9ad8d62df8b9a31fb8e64b2f97fe` | Phoenix ferry landing |
| `encounter.rain` | visual | `lab/encounter/rain.gd` | `bf0df57e7f9c630c27881cd7362380eb3333cdab3c7c0861547d03a627b1dfdc` | Service Seam drizzle and ripples |
| `encounter.runner` | visual | `lab/encounter/runner.gd` | `9e9ad666caff74d01c69f344018bd663e2d741040fac68110241e994ac37047d` | articulated courier |
| `encounter.score` | audio | `lab/encounter/score.gd` | `50797f4d4e82e897323a1f9234aaeac64b1f56be8fa5f14d8f34d96265e00af2` | Last Transfer |
| `encounter.signals` | visual | `lab/encounter/signals.gd` | `78d7b487e25dfeca62c48b19a3eadff78aaff2cabf2c1207685aa7917ac3ba5a` | network indicators |
| `encounter.spatial` | audio | `lab/encounter/spatial.gd` | `f08fb97f495bef4b8cb27ac63ba9a9b6d1ace1bf816e2eecfef65be6f6c46a56` | positional cues |
| `encounter.street_detail` | visual | `lab/encounter/street_detail.gd` | `4533aff6da52cf01a59c5ec626d9ffc34bc90b19048be93e781b132b7b0a4219` | street props |
| `encounter.transit` | visual | `lab/encounter/transit.gd` | `35d1b2d1ad430703420c57b14a3132b4c6de41d956a4b69b9a58f2427ebeb5e9` | crossing arms, rails, shuttle and platform |
| `encounter.cues` | audio | `lab/relay/cues.gd` | `0ae4ba49428d3499cdf48db787f570fcf0cce833a82bd7841754c7343f92270e` | local sounds |

### Smallest Exact Owner Action Required to Clear `NOASSERTION` (PROPOSED)
1. Zero State LLC chooses and commits an explicit root `LICENSE` file (e.g., proprietary commercial EULA / `LicenseRef-ZeroState-Commercial` or an explicit SPDX open-source license such as `Apache-2.0` / `MIT`) declaring copyright ownership and distribution terms for all project originals.
2. Zero State LLC authorizes updating `scripts/verify_encounter.py:procedural_assets()` (`license`, `scope`, `decision`) and `scripts/private_desktop.py` (`README`, `provenance.scope`) to match that granted license identifier.
3. Rebuild `CivicPulse-Windows-x64.zip` twice and run `python3 -B scripts/audit_package.py --zip <ZIP> --repo . --require-commercial-clearance` — it will exit `0` only once all three blockers are genuinely cleared.

---

## 7. `scripts/resume.py` Compatibility Audit (A18)

**OBSERVED** on Ubuntu host with `gh version 2.46.0 (2025-12-13 Ubuntu 2.46.0-4)`:
- `scripts/resume.py` line 105 executes:
  `gh api --hostname github.com --paginate --slurp "repos/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues?state=all&per_page=100"`
- Running `python3 -B scripts/resume.py --check-only` failed with exit code `1` and printed the generic message:
  `gh api failed (1). Check authentication, access and branch state.`
- Direct invocation confirmed the root cause: `gh 2.46.0` does not implement `--slurp` (`unknown flag: --slurp`, added in newer `gh` releases).
- **RESOLVED in `f560500`:** Replaced `--paginate --slurp` in `scripts/resume.py` with `--paginate` parsed via incremental `json.JSONDecoder().raw_decode()` across concatenated JSON arrays (`decode_pages()` + unit tests in `tests/test_resume.py`). Verified live `python3 -B scripts/resume.py --check-only` exits `0` on Ubuntu's stock `gh 2.46.0`.

---

## 8. Native Windows x64 Clean Offline Verification (A17)

**OBSERVED** on native Windows x64 (fresh extraction via .NET `System.IO.Compression.ZipFile` into a directory containing spaces and non-ASCII Unicode: `<WIN_TMP>/Civic review 夜`, isolated `APPDATA`, `LOCALAPPDATA`, `USERPROFILE`, `TEMP`, `TMP`, zero network access):

### Clean Extracted Binary Launch (`CivicPulse.exe` Headless Offline)
Verified extracted hashes: `CivicPulse.exe` = `d34d36f3...`, `CivicPulse.pck` = `a97f81f8...` (exact match to ZIP).

| Invocation | Exit Code | Observed Markers | Engine Errors |
|---|---:|---|---:|
| `CivicPulse.exe --headless --quit-after 10` (default) | 0 | `HOME Residential Wedge` · `READY Civic Pulse 9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` | 0 |
| `CivicPulse.exe --headless --quit-after 10 -- --home` | 0 | `HOME Residential Wedge` · `READY Civic Pulse 9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` | 0 |
| `CivicPulse.exe --headless --quit-after 10 -- --tutorial` | 0 | `READY Civic Pulse 9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` | 0 |
| `CivicPulse.exe --headless --quit-after 10 -- --operations` | 0 | `READY Civic Pulse 9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5` | 0 |

### Offline Replay & Storage Verification — Native Windows x64 vs Linux x86_64 Parity
Executed with locked native Windows `Godot_v4.7.2-stable_win64_console.exe` (SHA-256 `c8f0a6bc45a19b33541501e57f6f7cd972ab18453743266339d495cbbe846643`, matching `contracts/build-lock.json`) against extracted `<WIN_TMP>/Civic review 夜/CivicPulse.pck`, and independently on Linux x86_64 with locked `Godot_v4.7.2-stable_linux.x86_64`:

| Verification Script | Native Windows x64 Result | Linux x86_64 Result | Cross-OS Parity |
|---|---|---|---|
| `tests/contact/check.gd` | `Replay 0/1/2 fb75b16e975f4d4302bf86b135d635c6262d6fe803eea05e6eca829489c1c3bc`, `Contact failures 0`, exit 0, 0 engine errors | Identical digest & 0 failures | **EXACT MATCH** |
| `tests/modes/finish.gd -- quick` | `tick=9339`, `hp=42`, `choices=["signalJammer","deadAir","vitality"]`, `digest=8f8236107725bed26791de97f54cfc915fbd07a46625e7e6e4db8d43d7cbd6d0`, `events=1c97729636bacef986877a3cf95d2cdac0baf5db61a56d758efe1f67b4293b3b`, exit 0 | Identical tick, HP, choices, state digest & events digest | **EXACT MATCH** |
| `tests/archive/storage.gd` | `PASS storage`, exit 0, 0 engine errors | `PASS storage`, exit 0, 0 engine errors | **EXACT MATCH** |

---

## 9. Native Windows Downgrade & Return Rollback Rehearsal (A17)

**OBSERVED** on native Windows x64 using isolated disposable profile directories (`<WIN_TMP>/rollback-profile/{current-750c2c8, disposable-copy}`) following the rollback contract in [`handoff.md`](../handoff.md):

| Phase | Build Under Test (ZIP / PCK SHA-256) | Actions Executed | Retained Generations | Canonical Profile Aggregate SHA-256 | Observed Outcome |
|---|---|---|---|---|---|
| **(a) Baseline Profile Creation** | Current `750c2c8` (`244c3b5c…` / `a97f81f8…`) | 1. `tests/archive/journal.gd` (abandonment receipt + verified Standard Phoenix Steps extraction + Arc Loom unlock + verified best tape)<br>2. `tests/access/title.gd -- --home` (settings: `enlarged=true`, `contrast=true`, `rumble=true`, `mix=[75,100,100]`) | `generation-3` (77,356 B, `2c24d42a…`), `generation-4` (77,502 B, `0e96c331…`) | `56fb30e0aef0eeb22663e04a5c0fc28faa03174968378f3566a7207959e50498` | `PASS archive journal`, `PASS title options`, 0 engine errors |
| **(b) Downgrade Rehearsal (on disposable copy)** | Prior verified `33f0672` (`e6544f54…` / `38fa0d22…`) | 1. Preserved `current-750c2c8` untouched; copied to `disposable-copy`<br>2. Launched `prior-33f0672\CivicPulse.exe --headless --quit-after 10 -- --home`<br>3. Verified `Archive.load()`, settings, both receipts, Arc Loom unlock, `Playback.verify()` of stored best tape, and `main.tscn` load | `generation-3`, `generation-4` (**unchanged**) | `56fb30e0aef0eeb22663e04a5c0fc28faa03174968378f3566a7207959e50498` (**unchanged**) | `ARCHIVE_STATUS loaded`; settings identical; `RECEIPT_0 abandoned 7cbf8bde…`; `RECEIPT_1 extracted 4653bc29…` (12,164 ticks); `ARC_LOOM true ["Arc Loom","City Key","Full Service"]`; `PLAYBACK_VERIFIED positions=12165 court=9076`; `SCENE_LOADED true`; 0 engine errors |
| **(c) Return Upgrade Rehearsal (same disposable copy)** | Current `750c2c8` (`244c3b5c…` / `a97f81f8…`) | 1. Launched `Civic review 夜\CivicPulse.exe --headless --quit-after 10 -- --home`<br>2. Re-ran identical profile, unlock, settings, scene, and best-tape replay verification<br>3. Re-hashed both `disposable-copy` and preserved `current-750c2c8` | `generation-3`, `generation-4` (**unchanged**) | `56fb30e0aef0eeb22663e04a5c0fc28faa03174968378f3566a7207959e50498` (**unchanged**; preserved original also **unchanged**) | Every setting, receipt digest, Arc Loom label, best-tape key (`b111b1ce…`), and full replay verification (`positions=12165 court=9076`) matched Phase (b) 100%; 0 engine errors |

**Interpretation & Scope Limits (INFERRED / NOT_COMPUTABLE):**
- This rollback rehearsal proves native Windows profile compatibility, non-destructive downgrade, full best-tape replay verification, and clean return across builds sharing `profileVersion = "uss-save-001"` (`33f0672` <-> `750c2c8`).
- **NOT_COMPUTABLE in this lane:** Native Windows graphical GPU rendering, physical controller/audio interaction, Windows SmartScreen/Authenticode signing behavior, and cross-`profileVersion` schema downgrade (which is designed to fail closed under A11).

---

## 10. Automated Enforcement & Remaining Gates

### Repeat the Automated Audit
```sh
python3 -B -m unittest discover -s tests -p "test_package_audit.py" -v
python3 -B -m unittest discover -s tests -p "test_private_desktop.py" -v
python3 -B scripts/audit_package.py --zip <ZIP_PATH> --repo . --expected-sha256 244c3b5c6e382f5b600a4b75df3c8453d8ab90cb105f7b67191af828a31a1a70
```
Add `--require-commercial-clearance` to enforce a hard exit code `1` whenever `NOASSERTION`, missing root `LICENSE`, or private-review-only scope remains unresolved.

### Remaining Open Blockers Before External Distribution
1. **Owner Rights Clearance (A16 — RESOLVED in PR `#48` / `6c29c92`):** Root [`LICENSE`](../LICENSE) (`LicenseRef-ZeroState-Commercial`) is committed and `scripts/audit_package.py --require-commercial-clearance` passes with `commercial_release_cleared: true` (`0` `NOASSERTION` records, `0` release blockers).
2. **Optional Code Signing (A17 — Owner Authorization Gate):** `CivicPulse.exe` is currently an unsigned Godot release template (`authenticode_signed: false`); external Windows distribution can optionally add owner-authorized Authenticode signing via `scripts/sign_windows.py` (never performed autonomously).
3. **Hardware & Human Gates (A02 / A14 / A20 — Separate Lanes / Human Gate):** Physical gamepad (`#28`), independent human visual/comprehension qualification (`#24` Gate 1, `#33`), and unaided human pacing (`#30`) remain open outside offline package verification *(native RTX 5060 Ti A15 performance is PASS)*.

### Release-Channel, Signing & Offline Storefront Tooling Readiness (Todos 3, 4, 17 — OBSERVED)
- **Authenticode Wrapper ([`scripts/sign_windows.py`](../scripts/sign_windows.py)):** Credential-free Windows `signtool.exe` sign/verify wrapper with strict symlink/key-extension rejection, build-lock unsigned hash check, RFC 3161 HTTPS timestamping, redacted receipts, and `--dry-run` verified against the locked `CivicPulse.exe` template (`tests/test_sign_windows.py`).
- **Release Channel & Signed-EXE Audit (`scripts/private_desktop.py`, `scripts/audit_package.py`):** Added `--channel release --license-id <SPDX> [--signing-receipt <path>]` (failing closed unless non-empty root `LICENSE` exists and signing receipts pass strict verification), while keeping the default `--channel engineering` workflow unchanged.
- **Offline Storefront Templates ([`packaging/README.md`](../packaging/README.md)):** Added zero-DRM, zero-telemetry templates for itch.io ([`packaging/itch/.itch.toml`](../packaging/itch/.itch.toml), no OAuth `scope`) and SteamPipe ([`packaging/steam/app_build.vdf.template`](../packaging/steam/app_build.vdf.template), [`packaging/steam/depot_windows_x64.vdf.template`](../packaging/steam/depot_windows_x64.vdf.template)) validated by `tests/test_packaging_templates.py`. Commercial rights clearance (`commercial_release_cleared`) is now **TRUE** on `0bc60ed` (`f362c96f…`, and prior `6c29c92` `87b8666b…`) while optional Authenticode signing (`authenticode_signed: false`), physical gamepad, and independent human gates remain open before external release.
