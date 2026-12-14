# Profile Integrity & Replay Audit (Issue #27, Acceptance A11–A13)

Concise engineering audit of local persistence, receipt privacy, replay verification, and native Windows NTFS crash recovery based on `integration/ultimate` (`cb133003f031e4fd298942afe309e693320d1382`), using Godot `4.7.2.stable.official.ed1daf0bf` on Linux and native Windows.

## Audited Modules

- `lab/encounter/archive.gd` — hardened (defects fixed below)
- `lab/encounter/journal.gd` — hardened (defects fixed below)
- `lab/encounter/receipt.gd` — hardened (defects fixed below)
- `lab/encounter/awards.gd` — hardened (defects fixed below)
- `lab/encounter/tape.gd` — audited; no defects found (strict 216,000-tick / 7-pick / canonical UT1 hex & SHA-256 enforcement verified)
- `lab/encounter/playback.gd` — audited; no defects found (fresh kernel per verification, strict type-aware receipt matching, full-prefix Court rehearsal digest match verified)

## Defects Found & Fixed (Red → Green)

1. **`archive.gd` null dereference on unavailable `user://` and native Windows indirect paths (`..`)** — *OBSERVED*
   - *Before*: `DirAccess.open("user://").is_link(ROOT)` crashed with `SCRIPT ERROR: Cannot call method 'is_link' on a null value` whenever `user://` was unavailable (blocked by a file or unwritable) on Linux/Windows, AND on native Windows whenever `APPDATA` contained a parent segment (`parent\..\private profile 夜`). In addition, `is_link("user://ultimate-v3")` returned `false` for a real NTFS Directory Junction under an indirect Windows path while `is_link(ProjectSettings.globalize_path(ROOT))` returned `true`.
   - *Fix*: Globalized physical paths (`ProjectSettings.globalize_path("user://")` and `ProjectSettings.globalize_path(ROOT)`) across all directory, link, staging, read, rename, and prune operations, with explicit null checks failing closed (`status = "invalid"` on `load()`, `"io_error"` on `commit()`).
2. **`archive.gd` unreadable or non-directory `ROOT` falsely reported `status = "fresh"`** — *OBSERVED*
   - *Before*: An unreadable `ultimate-v3` directory (`chmod 0000` / Windows `Deny Read`) or a regular file at `ultimate-v3` caused `_generations()` to return `[]` and `load()` to return `status = "fresh"` with an empty profile instead of failing closed.
   - *Fix*: Reject non-directory files (`FileAccess.file_exists`) and unreadable roots (`DirAccess.open(root_path) == null`) fail-closed with `status = "invalid"` and `{}`.
3. **`archive.gd` unchecked file write flush/error, missing explicit read close, orphan `stage-*` retention, and `current()` blind spot** — *OBSERVED*
   - *Before*: `_publish()` did not check `store_string()` return, `flush()`, or `get_error()` before `close()`; `_read()` relied on scope GC rather than explicit `close()` before NTFS rename; `_restore_numbers()` lacked depth/range guards prior to `verify()`; `stage-*` directories had no monotonic sequence or post-commit orphan cleanup; `current()` did not detect in-place corruption or link replacement.
   - *Fix*: Check `store_string()`, call `flush()`, check `get_error() == OK` before `close()`; explicitly `close()` on read; cap `_restore_numbers()` depth at 16 with safe-integer bounds; add monotonic `_stage_seq`; clean up same-PID orphan stages immediately and stale cross-process `stage-*` directories (`mtime >= 60s` old) after verified commits without touching fresh sibling stages or symlinks/junctions and without failing the commit on cleanup errors; validate root integrity and verified generation readability in `current()`.
4. **`journal.gd` in-place `_data` mutation before commit, stale ghost leakage on `begin()`, and worker lifecycle hygiene** — *OBSERVED*
   - *Before*: `save_preference()`, `_finish()`, `poll()`, and `_publish_best()` mutated `_data` in place before `_store.commit()` succeeded; a failed `save_preference()` (e.g., invalid float) poisoned `_data` and caused subsequent receipt commits to fail. Calling `begin()` without a prior `leave()` (or on invalid date) retained stale ghost `positions`/`court`.
   - *Fix*: Duplicate `_data` prior to mutation and swap `_data = next` only after `_store.commit(next)` succeeds; detach/cancel/reset all run and ghost fields at entry to `begin()`; clear `_job`/`_candidate` on worker completion or start failure; validate positive integer `ticks` and pass a duplicated receipt snapshot to the worker thread.
5. **`receipt.gd` & `awards.gd` defensive schema/type/exposure guards** — *OBSERVED*
   - *Before*: `Receipt.begin()` dereferenced `state.identity.mode` without checking `identity` shape; `Receipt.share()` accepted `StringName` schema values (`&"uss-receipt-001"`); `Awards._valid()` did not enforce `finalExposure <= peakExposure` or strict `TYPE_STRING` checks on `schema`/`outcome`/`highestDetection`.
   - *Fix*: Added explicit dictionary/string type guards and `finalExposure <= peakExposure` enforcement while preserving exact share allowlist formatting (mode, outcome, date, duration, peak detection only; no seed, local IDs, commands, device info, or private telemetry).

## Verification Coverage (A11–A13)

All tests ran with disposable profiles only (legacy `city-1`/`city-2` sibling preservation verified byte-for-byte).

- **GDScript suite (17/17 Linux + 17/17 native Windows Godot 4.7.2 console, staged game overlay)**:
  - `tests/archive/{storage,storage_edges,receipt,tape,playback,awards,ghost,history,journal,journal_edges}.gd`
  - `tests/access/{title,session_only}.gd`, `tests/bindings/menu.gd`, `tests/lessons/launch.gd`, `tests/modes/{calendar,selection,home}.gd`
  - Bit-for-bit identical 12,164-tick replay digests across Linux and native Windows (`eventsDigest` `bd362253...`, `stateDigest` `ef91c5f6...` in `tape.gd`; `6ce81f62...` / `4653bc29...` in `receipt.gd`).
- **Real native Windows NTFS forced-termination suite (`tests/archive/windows_crash_recovery.py`)**:
  - Real Win32 `TerminateProcess` (`taskkill /F /PID <win_pid>`) at all six boundaries:
    1. Mid-staging write (open handle before `rename_absolute`) + stale orphan cleanup
    2. Settings preference save (3 staggered kill timings: 10 ms, 35 ms, 75 ms)
    3. Receipt commit after run finish
    4. Best-tape & Arc Loom unlock promotion commit (atomic pairing + `Playback.verify()` re-check)
    5. Three consecutive rapid back-to-back commit & prune storms (~90 KB profiles with 50 receipts + 73 KB verified tape + Arc Loom)
    6. Background replay verification (`"win"` and `"load"` threads) + clean post-crash retry
  - Restarted twice in independent native Windows processes after every forced termination; exact profile integrity digests, accepted generations, receipts, settings, Arc Loom unlocks, and `Playback.verify()` results matched across both restarts.
- **Cross-OS A11–A13 OS matrix (native Windows NTFS & Linux)**:
  - Corrupt primary + valid backup → recovery → repair commit → 2× restart (`[1, 3]`)
  - Corrupt backup + valid primary → clean primary load
  - Both primary & backup corrupt → fail closed (`status = "invalid"`)
  - Unavailable `user://`, unreadable `ROOT` (`chmod 0000` / Windows `Deny Read`), read-only `ROOT` (`chmod 0555` / Windows `RX`-only ACL)
  - Indirect path (`parent/../private profile 夜` — `..`, spaces, Unicode) with `storage.gd`, `storage_edges.gd`, and `access/title.gd`
  - Symlink (Linux) and NTFS Directory Junction (Windows) rejection at both `ROOT` and `generation-1` under indirect Unicode paths
  - Pre-patch standalone `CivicPulse.exe` (`cb13300` pack) `taskkill /F` + 2× clean restart check

## Remaining Notes / Integration Gates

- **Packaged export parity (Lane C)**: The updated `archive.gd`, `journal.gd`, `receipt.gd`, and `awards.gd` were verified in staged `game/` directories on Linux and native Windows Godot 4.7.2 console. Re-exporting `CivicPulse.pck` / `Linux.pck` / `CivicPulse-Windows-x64.zip` with these changes and re-running `windows_crash_recovery.py` and `profile_path.py` against the re-exported packs remains part of integration packaging (Lane C / A17).
- **Power-loss / OS-reboot durability**: `FileAccess.flush()` flushes user-space C/Godot buffers and checks write errors, while Godot's `FileAccess` does not expose `fsync`/`FlushFileBuffers` or directory `fsync` directly. Real process-crash resilience (`TerminateProcess` / `SIGKILL`) is verified; full hardware power-cut durability remains bounded by OS filesystem writeback semantics.
