# Civic Seam local records

CS-1C · #27 · U-18 · A11–13 and A20. This is an opt-in engineering candidate. Human comprehension and release acceptance remain open.

## What the player sees

Launch with `-- --civic-seam` for a fresh local profile. The switch takes precedence over `--density`. Launch without that switch to return to the old settings, unlocks, history and personal bests. No import, conversion or online service is involved.

After a run, open **Run history**. The private view pairs the final warning and hit by attack ID. A win instead names the successful exit and how long you held it. A retry suggestion uses the attack type, a reset hold, a priority shutter or a delivered report. The network line keeps a delivered report visible if a later copy was cut. Delivery counts include individual hops. They do not measure how many squads know where you are. A priority line names the charging vehicle and reader. Restoration appears only after an actual matching return event.

**Copy summary** includes only mode, outcome, UTC date, elapsed time and peak Detection State. The private record, actor numbers, commands, seed and digests stay on the device.

## Contract

| Boundary | Default and density | Civic Seam |
| --- | --- | --- |
| Profile directory under `user://` | `ultimate-v3` | `ultimate-v3-civic` |
| Rules and content | 001 or 002 | 003 |
| Arena and generator | 001 | 002 |
| Save, replay and receipt | 001 | 002 |
| Command | 001 | 001 |
| Tape | UT1 | UT2 |

The existing [Daily rule](../contracts/candidate-001.md) uses the seven new version fields in `Movement.VERSIONS_CIVIC` for Civic Seam. The UTC date and fixed Normal difficulty stay common to every loadout. For 2026-12-13, the Civic seed is `7690812252781183953` and the existing seed is `2921657041927289805`. The public shell resolves the UTC date once at launch. A retry uses the same date.

UT2 retains the three-byte command frame and bounds of UT1. The serialized value is `UT2:<digest>:<lowercase hex payload>`. The SHA-256 input is the UTF-8 text `UT2:` followed by the payload. UT1 retains its original checksum input. The prefix guards against accidentally relabeling tapes. Neither checksum authenticates an author.

Civic receipts add a bounded `incident` object. It counts emissions, deliveries, cuts and exit resets, records the first delivered report through its last observed hop, the last cut, the latest priority event with its restoration if observed, the latest player hit and its warning when available, and the final hold ticks. The verifier rebuilds the whole record, command by command, with a fresh route selected from its complete identity. The best key hashes that identity including recipe, mode, seed, difficulty and loadout. Only a verified win can publish positions or a best. Award eligibility remains a separate decision. Court rehearsal replays the verified prefix without a recording observer.

A profile writer verifies a staged generation before publication and retains the previous validated generation. The five manual backups and fifty recent receipts use the same edition directory as settings. An invalid generation may recover only within that directory.

## Reproduction

Use an isolated profile for each invocation. With the staged source directory in `$game` and the pinned editor in `$editor`, the following PowerShell example exercises network and fatal-hit projections at both text settings.

```powershell
& $editor --headless --path $game --script (Resolve-Path tests/seam_records/receipt.gd) -- --civic-seam
python -B tests/seam_records/recovery.py $editor $game
```

Run `calendar.gd`, `tape.gd`, `guard.gd` and `journal.gd` with the same command structure, using a fresh profile for each. Use `--main-pack $pack` in place of `--path $game` for export checks. The recovery script accepts a PCK as its second argument too. It creates disposable profiles, exercises separate processes and compares the original profile and backup bytes on rollback. Its partial staging file simulates an interrupted write. A real operating-system termination and a hardware power loss require separate evidence.
