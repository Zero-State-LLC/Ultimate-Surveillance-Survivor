# USS Creator SDK · implementation specification 0.2
Private engineering · Windows x64 · integration 2b17f66050889179a2fbdebe1ff167b9847b7011

## Constitution impact and purpose
The existing authority, cue, evidence, privacy and asset clauses apply without amendment. This plan supersedes the illustrative v0.1 JSON and file layout for the private candidate. The supplied SDK-A01 through SDK-A15 remain acceptance criteria. Preserve the 001 generator and historical identities. Reversible engineering decisions are delegated. No signing, publishing, spending, licensing or acceptance by proxy.

1. A new creator opens Studio, selects a city starter, edits a district and sees the actual surfaces, cover, links and objectives for a selected seed. Invalid placement identifies the field and leaves undo available.
2. An artist starts with a courier, Vendor or Moderate recipe, sees a tactical and close view and checks motion. A bounded rigid GLB path can add authored geometry. Source art remains local.
3. A creator validates, playtests a disposable session in the sibling game and exports one .usskit. Opening the project later preserves editable data. The standalone workflow requires neither code nor Godot installation.
4. A player opens Content from Home, inspects and imports local files, selects one version per slot and launches Custom Quick or Standard. Stock options remain independently accessible.
5. Missing dependencies block activation. Installed revisions coexist. Switching back is explicit. Uninstall shows history impact. Reinstall of exact bytes restores replay eligibility.
6. A tester replays the same accepted command stream in the source project and exported pack and compares state and event digests. Cosmetic changes can change only the presentation and exact lock.
7. A reviewer inspects build, provenance, test and native records separately from independent creator, device and release decisions.

## Technical plan
See [ADR 0006](../docs/adr/0006-creator-sdk.md) and [version 1 interfaces](../contracts/sdk/interfaces.md). Staged Windows executables share pinned Godot 4.7.2 and GDScript validation, with different entry scenes. The Studio preview and game consume the same templates. The existing 60 Hz kernel retains all authority. An enabled set is resolved before reset. Changes take effect between operations. Failed compilation leaves no live custom session. No external resource paths, remote dependency requests, PCK mounts or creator callbacks.

## State and acceptance
Project → edited → validated → cooked → locally exported. An edit invalidates prior validation. Player file → inspected → admitted disabled → enabled → locked while in use → disabled or removed. Rejection leaves the prior generation intact. Custom history → exact dependencies checked → available or unavailable → replay all accepted inputs → compare terminal receipt. Restore requires the original set. Official history never migrates.

| Local ticket and owner | Depends on | Public test and acceptance | Existing gates |
|---|---|---|---|
| [P0 live baseline](../docs/sdk/tasks/00.md) · lead | — | ref pins, legacy source/PCK, change map | A12 A16 A18 |
| [P1 admit and resolve](../docs/sdk/tasks/01.md) · lead | P0 | SDK-A01–03, A08, A12 · one file, version conflict, missing dependency, immutable lock, rejection | A04 A11 A12 A16 A18 |
| [P2 city operation](../docs/sdk/tasks/02.md) · world | P0 and interface freeze | SDK-A04–05, A08 · 100 seeds per mode, two layouts, extraction, death, retry and optional failure | A03–05 A07–10 A12 |
| [P3 character binding](../docs/sdk/tasks/03.md) · actors | P0 and interface freeze | SDK-A06–08, A12–13 · actual rig, GLB cook, role, visual, pose, motion and authority | A02 A05 A14–16 |
| [P4 create and export](../docs/sdk/tasks/04.md) · Studio | interface freeze, integrate P1–3 | SDK-A01, A04, A06, A11–12, A14 · new, edit, undo, playtest, package and reopen | A02 A04 A14 A16–18 |
| [P5 content and replay](../docs/sdk/tasks/05.md) · runtime | P1, integrate P2–3 | SDK-A02–03, A07–10 · install, compose, play, replay, remove, restore | A01 A02 A06 A11–13 A17 |
| [P6 integrated verification](../docs/sdk/tasks/06.md) · review | P1–5 | SDK-A01–15 · regressions, matched visuals, Windows export, performance and recovery | A01–18 A20, A19 outside Windows |

Use a failing behavioral check before each new seam, then small changes and independent review. The live queue, settings, shared interfaces, staging and merge sequence stay with one lead. Worktree isolation replaces concurrent edits, with a single native capture owner. The live repository is public, so the runbook's local ticket fallback applies. No outside assignment or substituted human feedback. The owner delegated the design questions covered by the Pocock HITL steps. The branches and evidence stay private until separately cleared.

## Interoperability and handoff

The audit pin above records the starting state. The integrated candidate includes the later Civic Seam cast from `b60d198f8c51e2ad16599a15e87cdcbc0f0ace9d`. See the [integration report](../docs/sdk/verification.md), [operation matrix](../docs/sdk/operations.md), [creator walkthrough](../docs/sdk/studio.md), [character contract](../docs/sdk/characters.md) and [build instructions](../docs/sdk/build.md). Stable wire and creator compatibility remain at 001 and 0.1 respectively. Version 0.2 identifies this implementation plan.

## Exit and rollback
An integration build is suitable for engineering review only until each gate has its own evidence. A15 requires 60 s warm-up, three matched trials per preset, raw timing and a 30 min soak with real workloads. A14/A20 require independent people. Preserve failed cases. Roll back by launching the previous build from its own folder, keeping versioned Custom data separate. No geography imports, arbitrary meshes at runtime, gameplay presets before qualification or Workshop in this revision.
