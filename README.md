# Ultimate Surveillance Survivor

**Specification baseline:** 0.1.0 | **Status:** implementation candidate, no runtime or benchmark certified | **Repository target:** `Zero-State-LLC/Ultimate-Surveillance-Survivor` (private)

Ultimate is a standalone evolution of Surveillance Survivor: Signal & Noise. Retain the deterministic daily-run identity and surveillance-as-threat thesis; rebuild presentation in real-time 3D and deepen every gameplay system. The goal is an exceptional, legible, replayable survival-action game, not a city simulator with incidental combat.

## Start here

1. Read [AGENTS.md](AGENTS.md), [constitution](specs/constitution.md), [intent](specs/intent.md), [product spec](specs/product.md) and [GLOSSARY.md](GLOSSARY.md).
2. Read [mechanics](specs/mechanics.md), [architecture](specs/architecture.md), [interfaces](contracts/interfaces.md), [acceptance](specs/acceptance.md) and [source audit](docs/source-audit.md).
3. Work the [Wayfinder map](wayfinder/MAP.md). Research tickets close only with evidence. The user has delegated design decisions; no fabricated human reviews.
4. Use the canonical [task graph](plan.json), individual [implementation tickets](.scratch/ultimate/issues/), and [agent runbook](docs/agents/runbook.md). The local ticket tree is the bootstrap tracker; once published, GitHub Issues is the operational tracker and `plan.json` remains the initial dependency manifest.
5. Run `python scripts/validate_plan.py` before publishing or implementation. Run `python scripts/bootstrap.py --dry-run` for the bootstrap plan. With authenticated `gh` and configured Git, `python scripts/bootstrap.py --publish` initializes and publishes the **new private repo** and issue graph. No existing SS repo is modified. Read [bootstrap instructions](docs/bootstrap.md).

## Developer build

See the [pinned oracle and isolated desktop shell](docs/u01-oracle-and-shell.md) for verification, export commands and the current scope. The private issue graph is live. Use the existing checkout for development and skip the original publication launcher.

## Scope in one sentence

A complete offline desktop-first, controller-friendly top-down 3D run through a fictionalized seven-district San Francisco, featuring a living surveillance network, escalating enforcement, branching builds and objectives, multiple viable extraction paths, seeded daily and standard runs, and a measurable quality/performance floor. Mobile is a separate feasibility and admission track.

## Status and evidence

All new gameplay values are design baselines, not balance or performance observations. No existing source, proprietary art or third-party content is copied into this planning package. Do not describe the product as production-ready until all release gates are evidenced. Keep SS-godot 2.0, SS-runtime and SS-specs untouched; Ultimate gets its own version and storage namespace.

## Windows Codex handoff

From the extracted seed root, run `powershell -NoProfile -ExecutionPolicy Bypass -File .\Start-Ultimate.ps1` after reviewing the launcher. This process-only policy applies to the launcher invocation, not machine policy. The launcher validates, publishes, reads back the private destination and issue graph, then opens Codex. Use `-DryRun` for offline validation or `-NoCodex` to publish without launching. See [Codex handoff](CODEX-HANDOFF.md). The launcher requires Python, Git, authenticated `gh`, and Codex on PATH.
