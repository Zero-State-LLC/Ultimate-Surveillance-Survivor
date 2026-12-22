"""Build and verify the opt-in Residential study with locked desktop templates."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import platform
import re
import shutil
import sys
import zipfile

if __package__:
    from . import verify_relay as relay
else:
    import verify_relay as relay

vb = relay.vb
ROOT = vb.ROOT


SDK_SHARED = ("sdk_actor", "sdk_glb", "sdk_player", "sdk_preview", "sdk_wire", "sdk_kit")
SDK_RUNTIME = ("sdk_library", "sdk_run", "sdk_content")
SDK_NAMES = {"lab/encounter/runner.gd": "courier.gd", "lab/corridor/courier.gd": "sdk_courier.gd",
             "lab/corridor/courier.gd.uid": "sdk_courier.gd.uid", "sdk/runtime/sdk_silent.gd": "score.gd"}


def staged_name(rel):
    return SDK_NAMES.get(rel, Path(rel).name)


def stage_module(game, sources, rel):
    source = ROOT / rel
    target = game / staged_name(rel)
    if source.resolve() != source or not source.is_file() or source.stat().st_nlink != 1 or target.exists():
        raise ValueError(f"Invalid or duplicate input {rel}")
    sources[rel] = vb.digest(source)
    shutil.copyfile(source, target)


def stage_sdk(game, sources, studio=False):
    for module in SDK_SHARED:
        stage_module(game, sources, f"sdk/shared/{module}.gd")
    for name in ("courier.gd", "courier.gd.uid", "parts.gd", "parts.gd.uid"):
        stage_module(game, sources, "lab/corridor/" + name)
    if studio:
        stage_module(game, sources, "sdk/shared/sdk_cli.gd")
    else:
        for module in SDK_RUNTIME:
            stage_module(game, sources, f"sdk/runtime/{module}.gd")
        stage_module(game, sources, "sdk/shared/sdk_streets.gd")
        for name in ("sdk_accept", "world_pilot"):
            stage_module(game, sources, f"tests/sdk/{name}.gd")



def assign_script_uids(game):
    """Pin generated UIDs across all clean encounter and Studio staging paths."""
    for path in sorted(game.glob("*.gd")):
        target = path.with_name(path.name + ".uid")
        if not target.exists():
            key = hashlib.sha256(("uss-sdk-001/" + path.name).encode()).hexdigest()
            target.write_bytes(("uid://b" + key[:11].replace("9", "g") + "\n").encode())


def stage(game, *, without_score=False, silent_study=False):
    if without_score and silent_study:
        raise ValueError("Choose one silent score stand-in")
    sources = relay.stage(game)
    # Preserve the frozen Relay sources and their script UIDs. Replace only the
    # encounter actor, atmosphere, frontage, city presenter and frontage residency
    # implementations in the isolated encounter staging directory.
    for frozen_rel, override_rel in (
        ("lab/districts/courier.gd", "lab/encounter/runner.gd"),
        ("lab/districts/atmosphere.gd", "lab/encounter/atmosphere.gd"),
        ("lab/districts/frontage.gd", "lab/encounter/frontage.gd"),
        ("lab/districts/city.gd", "lab/encounter/city.gd"),
        ("lab/districts/residency.gd", "lab/encounter/residency.gd"),
    ):
        override = ROOT / override_rel
        if override.resolve() != override or not override.is_file() or override.stat().st_nlink != 1:
            raise ValueError(f"Unexpected encounter override input: {override_rel}")
        del sources[frozen_rel]
        sources[override_rel] = vb.digest(override)
        shutil.copyfile(override, game / staged_name(override_rel))
    extra = [p for p in vb.admitted_game_files(study=True) if p.name in vb.STUDY_FILES]
    for name in ("main.gd", "route.gd", "overlay.gd", "project.godot"):
        # Keep the scene and its stable script UIDs. Only the study replaces the view.
        del sources["lab/relay/" + name]
        extra.append(ROOT / "lab/encounter" / name)
    extra.extend(ROOT / "lab/encounter" / name for name in ("street_detail.gd", "street_detail.gd.uid", "signals.gd", "signals.gd.uid", "vat.gdshader", "vat.gdshader.uid"))
    for script in ("watchworks", "options", "home", "history", "awards", "ghost_review", "bindings", "lessons", "journal", "archive", "receipt", "tape", "playback", "ghost", "calendar", "large", "impact", "spatial", "daemon_view", "tour", "appeal", "moderate_view", "plaza", "journey", "district_review", "review_metrics", "transit", "score", "synth", "soundscape", "mix", "ambience", "departure", "quay", "rain", "crossings", "detour", "evening", "vat", "horde_mesh", "projectile_mesh", "spectacle"):
        extra.extend(ROOT / "lab/encounter" / (script + ext) for ext in (".gd", ".gd.uid"))
    stage_sdk(game, sources)
    stage_module(game, sources, "lab/encounter/field_notes.gd")
    stage_module(game, sources, "lab/encounter/bearings.gd")
    stage_module(game, sources, "lab/encounter/report_book.gd")
    stage_module(game, sources, "lab/encounter/civic_trace.gd")
    if without_score or silent_study:
        # Both private builds keep gameplay cues and replace only the music score.
        extra.remove(ROOT / "lab/encounter/score.gd")
        if silent_study:
            extra.append(ROOT / "studies/tatami/score.gd")
        else:
            stage_module(game, sources, "sdk/runtime/sdk_silent.gd")
    for path in extra:
        if path.resolve() != path or not path.is_file() or path.stat().st_nlink != 1:
            raise ValueError(f"Unexpected study input for {path.name}")
        sources[path.relative_to(ROOT).as_posix()] = vb.digest(path)
        shutil.copyfile(path, game / path.name)
    assign_script_uids(game)
    return sources


def procedural_assets(sources):
    """Record exact code recipes for the generated encounter visuals and sound."""
    outputs = {
        "atmosphere": "district light, weather and water",
        "city": "courts, streets, walls and links",
        "frontage": "facades and street furniture",
        "watchworks": "sensor housings, operating lenses, shutters and relay plinths",
        "runner": "articulated courier",
        "ghost": "translucent local replay courier",
        "main": "enemy silhouettes",
        "home": "dusk title and mode navigation",
        "options": "display, sound and feedback settings",
        "history": "private run list and receipt details",
        "street_detail": "street props",
        "plaza": "Court mosaic and Grid paint",
        "evening": "dusk, twilight, moonlight and street lamps",
        "rain": "Service Seam drizzle and ripples",
        "quay": "Phoenix ferry landing",
        "transit": "crossing arms, rails, shuttle and platform",
        "daemon_view": "Daemon",
        "moderate_view": "commissioner, camera and paper scales, policy indicator and charge",
        "impact": "recoil and dodge trail",
        "overlay": "combat, objective and field graphics",
        "signals": "network indicators",
        "large": "enlarged HUD",
        "cues": "local sounds",
        "spatial": "positional cues",
        "score": "Last Transfer",
        "synth": "deterministic PCM recipes",
        "soundscape": "district, surveillance and enemy sound recipes",
        "mix": "runtime audio buses and ducking",
        "ambience": "district beds and surveillance layers",
        "vat": "procedural VAT silhouette meshes and animation textures",
        "horde_mesh": "spatial-chunked MultiMesh horde projection",
        "projectile_mesh": "MultiMesh projectile batch projection",
        "spectacle": "Civic Seam signal sparks and wet-asphalt reflections",
    }
    records = []
    for path, digest in sorted(sources.items()):
        name = Path(path).stem
        if not path.startswith("lab/") or not path.endswith(".gd") or name not in outputs:
            continue
        records.append(dict(id="encounter."+name, kind="audio" if name in ("score", "cues", "spatial", "synth", "soundscape", "mix", "ambience")
                            else "visual", recipe=path, version="sha256:"+digest, output=outputs.pop(name)))
    if outputs:
        raise ValueError("Missing procedural recipes: " + repr(sorted(outputs)))
    return dict(origin="https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor",
                creator="Ultimate Surveillance Survivor project contributors",
                attribution="Zero State LLC project", changes="Project originals generated at runtime",
                license="NOASSERTION", scope="Repository engineering review only",
                decision="Integration owner admits study inputs. Release rights review pending.",
                build="scripts/verify_encounter.py with contracts/build-lock.json", records=records)


def evidence(task, marker, output):
    lines = output.splitlines()
    summary = [line for line in lines if line.startswith(marker)]
    if len(summary) != 1 or "FAIL " in output:
        raise ValueError(f"Missing {task} proof")
    if task == "civic-vendor":
        rows = [line for line in lines if line.startswith("Service pass ")]
        if len(rows) != 3 or any(not re.fullmatch(rf"Service pass {i}   checkpoints=25   [a-f0-9]{{64}}", row)
                                for i, row in enumerate(rows, 1)) or len({row.split()[-1] for row in rows}) != 1:
            raise ValueError("Missing or divergent Service drill verification")
        return summary + rows
    if task == "civic-practice":
        losses = [line for line in lines if line.startswith("Loss ")]
        starts = [line for line in lines if line.startswith("Practice ")]
        if len(losses) != 4 or len(starts) != 4:
            raise ValueError("Missing loss or practice proof")
        for i, mode in enumerate(("standard", "quick", "Residential", "Service")):
            if not re.fullmatch(rf"Loss {mode} [a-f0-9]{{64}} [a-f0-9]{{64}}", losses[i]) or not re.fullmatch(
                    rf"Practice {mode} [1-9]\d* [a-f0-9]{{64}}", starts[i]):
                raise ValueError("Invalid practice state or receipt")
        return summary + losses + starts
    if task == "civic-journal":
        records = [line.split()[:3] for line in lines if line.startswith("verified ")]
        if len(records) != 1 or len(records[0]) != 3 or not all(re.fullmatch("[a-f0-9]{64}", v) for v in records[0][1:]):
            raise ValueError("Missing state or event digest in verified Civic journal")
        return summary + [" ".join(records[0])]
    if task == "civic-priority":
        traces = [line for line in lines if line.startswith("TACTIC ")]
        if len(traces) != 4:
            raise ValueError("Missing Transit strategy")
        for kind, row in zip(("bait", "miss", "quiet", "through"), traces):
            if not re.fullmatch(rf"TACTIC {kind} warning \d+ trip \[\d*\] restored \d+ hits \d+ "
                                r"reports \d+ seen \d+ toSeam [1-9]\d* [a-f0-9]{64} [a-f0-9]{64}", row):
                raise ValueError("Missing Transit state or event trace")
        return traces
    if task == "civic-fields":
        samples = [line for line in lines if line.startswith("PASS A")]
        if len(set(samples)) != 7 or len(samples) != 7:
            raise ValueError("Incomplete civic geometry proof")
        return samples
    prefix = {"contact": "Replay", "pulse": "A12 seed 0 standard", "trace": "Trace",
              "alerts": "Alerts", "nodes": "Nodes", "network": "Network"}.get(task)
    if task == "director":
        sample = [line for line in lines if line.startswith("Standard seeds=")]
        if len(sample) != 1 or not re.fullmatch(r"Standard seeds=100 ticks=54000 reinforcements=[1-9][0-9]* kinds=7", sample[0]):
            raise ValueError("Incomplete director stress report")
        return summary + sample
    if task == "settlement":
        routes = [line for line in lines if line.startswith("Lockdown ")]
        if len(routes) != 2 or not all(re.fullmatch(f"Lockdown {i} [a-f0-9]{{64}}", line)
                                       for i, line in enumerate(routes, 480)):
            raise ValueError("Incomplete terminal proof")
        return summary + routes
    if not prefix:
        return summary
    trials = [line for line in lines if line.startswith(prefix + " ")]
    if len(trials) != 3:
        raise ValueError(f"Incomplete {task} replay")
    digest = trials[0].split()[-1]
    if not re.fullmatch("[a-f0-9]{64}", digest) or trials != [f"{prefix} {i} {digest}" for i in range(3)]:
        raise ValueError(f"Invalid or divergent {task} replay")
    return summary + trials


def encounter_cases():
    return [
        ("civic-launch", "tests/seam/launch.gd", "PASS Civic title to Standard"),
        ("civic-r6-city", "tests/seam/r6_city.gd", "PASS R6 city"),
        ("civic-r6-eye", "tests/seam/r6_eye.gd", "PASS R6 single eye"),
        ("civic-r6-fleet", "tests/seam/r6_fleet.gd", "PASS R6 fleet"),
        ("civic-r6-record", "tests/seam/r6_record.gd", "PASS R6 record"),
        ("civic-r6-line", "tests/seam/r6_line.gd", "PASS R6 alignment"),
        ("civic-r6-bell", "tests/seam/r6_bell.gd", "PASS R6 Bell"),
        ("civic-r6-cast", "tests/seam/r6_cast.gd", "PASS R6 cast"),
        ("civic-r5-city", "tests/seam/r5_city.gd", "PASS R5 city"),
        ("civic-r5-cast", "tests/seam/r5_cast.gd", "PASS R5 cast"),
        ("civic-r5-warnings", "tests/seam/r5_threat.gd", "PASS R5 warnings"),
        ("civic-read", "tests/seam/r5_read.gd", "PASS R5 route cues"),
        ("civic-short", "tests/seam/r5_practice.gd", "PASS R5 last warning"),
        ("civic-lease", "tests/seam/r5_trace.gd", "PASS R5 car lease"),
        ("civic-decisions", "tests/seam/r4_view.gd", "PASS R4 decisions"),
        ("civic-r4-city", "tests/seam/r4_city.gd", "PASS R4 city"),
        ("civic-r4-cast", "tests/seam/r4_cast.gd", "PASS R4 actor profiles"),
        ("civic-r4-sync", "tests/seam/r4_sync.gd", "PASS R4 Sync cards and credited shots"),
        ("civic-opportunities", "tests/balance/sync_encounters.gd", "PASS R4 Sync opportunities"),
        ("civic-sightlines", "tests/seam/r3_view.gd", "PASS R3 sightlines"),
        ("civic-r4-home", "tests/seam/r4_home.gd", "PASS R4 opening"),
        ("civic-home", "tests/seam/r3_home.gd", "PASS R3 title"),
        ("civic-city", "tests/seam/r3_city.gd", "PASS R3 city"),
        ("civic-cast", "tests/seam/r3_cast.gd", "PASS R3 cast "),
        ("civic-boss", "tests/seam/r3_boss.gd", "PASS Civic boss silhouettes"),
        ("commissioner", "tests/moderate/commissioner.gd", "PASS Court commissioner"),
        ("civic-vendor", "studies/receipt/test.gd", "PASS Service study"),
        ("civic-vendor-keys", "studies/receipt/keys.gd", "PASS Service input"),
        ("civic-projected", "tests/fields/projected.gd", "PASS civic projected fields"),
        ("civic-reader-ties", "tests/seam/reader_ties.gd", "PASS civic reader ties"),
        ("civic-crossing", "tests/seam/crossing.gd", "PASS Civic crossing "),
        ("civic-paired", "tests/seam/paired.gd", "PASS Civic paired 2acd479d57924347d64eac24e37d91d5759c7e9a1101e41259ca5241a02d83ef"),
        ("civic-practice", "tests/seam_records/practice.gd", "PASS Civic practice"),
        ("watchworks", "tests/art/watchworks.gd", "PASS watchworks"),
        ("civic-return", "tests/balance/plaza_return.gd", "PASS Civic Service return "),
        *((f"civic-journey-{variant}", "tests/seam/journey.gd", "PASS Civic journey ")
          for variant in ("default", "access", "high")),
        *((f"civic-blackout-{case}", "tests/balance/civic_blackout.gd", f"PASS Civic Blackout {case} ")
          for case in (2432, 2435, 5294, 5297, 4439, 3323)),
        ("civic-baseline", "tests/fields/baseline.gd", "PASS 001 field and report audit"),
        ("civic-fields", "tests/fields/check.gd", "PASS A04 opt-in civic recipe"),
        ("civic-identity", "tests/seam/identity.gd", "PASS civic identity"),
        ("civic-street", "tests/seam/street.gd", "PASS street"),
        ("civic-priority", "tests/seam/priority.gd", "TACTIC bait "),
        ("civic-calendar", "tests/seam_records/calendar.gd", "PASS Civic Daily"),
        ("civic-tape", "tests/seam_records/tape.gd", "PASS Civic tape"),
        ("civic-guard", "tests/seam_records/guard.gd", "PASS Civic profile guard"),
        ("civic-receipt", "tests/seam_records/receipt.gd", "PASS Civic receipt"),
        ("civic-journal", "tests/seam_records/journal.gd", "PASS Civic journal"),
        ("runner", "tests/art/runner.gd", "Courier planted intervals "),
        ("sight", "tests/art/sight.gd", "PASS courier sight"),
        ("perimeter", "tests/art/perimeter.gd", "PASS perimeter"),
        ("plaza", "tests/art/plaza.gd", "PASS plaza"),
        ("transit", "tests/art/transit.gd", "PASS transit"),
        ("score", "tests/art/score.gd", "PASS score"),
        ("focus", "tests/art/focus.gd", "PASS focus"),
        ("mixer", "tests/art/mixer.gd", "PASS mixer"),
        ("metrics", "tests/art/metrics.gd", "PASS metrics"),
        ("journey", "tests/art/journey.gd", "PASS seven districts"),
        ("spatial", "tests/spatial/test_spatial.gd", "U-16 spatial presentation passed"),
        ("audio-model", "tests/audio/model.gd", "PASS audio model"),
        ("audio-ambience", "tests/audio/ambience.gd", "PASS audio ambience"),
        ("audio-cues", "tests/audio/cues.gd", "PASS audio cues"),
        ("audio-score", "tests/audio/score.gd", "PASS audio score"),
        ("audio-shell", "tests/audio/shell.gd", "PASS audio shell"),
        ("priority-view", "tests/seam/priority_view.gd", "PASS priority presentation"),
        ("large", "tests/large/check.gd", "PASS large"),
        ("writing-display", "tests/writing/display.gd", "Display errors 0"),
        ("writing-choices", "tests/writing/choices.gd", "PASS choice cards"),
        ("field-notes", "tests/choices/preview.gd", "PASS field notes"),
        ("writing-onboarding", "tests/writing/onboarding.gd", "PASS onboarding"),
        ("impact", "tests/impact/test_impact.gd", "Impact failures 0"),
        ("status", "tests/access/status.gd", "PASS enlarged markers"),
        ("interruption", "tests/access/interrupt.gd", "PASS interrupted forecasts"),
        ("access", "tests/access/check.gd", "PASS settings"),
        ("retire", "tests/access/retire.gd", "PASS caption retirement"),
        ("spacing", "tests/access/spacing.gd", "PASS guidance spacing"),
        ("standard", "tests/access/standard.gd", "PASS standard guidance"),
        ("daemon-view", "tests/daemon/view.gd", "PASS Daemon presentation"),
        ("daemon-ties", "tests/daemon/ties.gd", "DAEMON_TIES_OK"),
        ("daemon-late", "tests/daemon/late.gd", "PASS late ricochet"),
        ("daemon-optional", "tests/daemon/optional.gd", "PASS four Court routes"),
        ("boarding", "tests/art/boarding.gd", "PASS boarding"),
        ("capture-close", "tests/art/interrupt.gd", "PROBE crossing close at warmup 1140"),
        ("clash", "tests/art/clash.gd", "PASS contact plates"),
        ("tags", "tests/art/tags.gd", "PASS combat tags"),
        ("detour", "tests/art/detour.gd", "PASS detour "),
        ("eviction", "tests/art/eviction.gd", "PASS eviction "),
        ("arch-variety", "tests/city/arch_variety.gd", "PASS arch variety"),
        ("evening", "tests/art/evening.gd", "PASS evening"),
        ("lamplight", "tests/art/lamplight.gd", "PASS street lighting"),
        ("rain", "tests/art/rain.gd", "PASS rain"),
        ("crossings", "tests/art/crossings.gd", "PASS crossings"),
        ("quay", "tests/art/quay.gd", "PASS quay"),
        ("labels", "tests/art/labels.gd", "PASS combat labels"),
        ("leaders", "tests/art/leaders.gd", "PASS leader routing "),
        ("projection-scale", "tests/art/projection_scale.gd", "PASS projection scale 1080p 1440p 720p"),
        ("benchmark-cards", "tests/art/benchmark_cards.gd", "PASS benchmark cards 10 "),
        ("density-infra", "tests/density/infra.gd", "PASS density infra"),
        ("density-vat", "tests/density/vat.gd", "PASS density vat"),
        ("density-patterns", "tests/density/patterns.gd", "PASS density patterns"),
        ("density-evolutions", "tests/density/evolutions.gd", "PASS density evolutions"),
        ("density-qualification", "tests/density/qualification.gd", "PASS density qualification"),
        ("jobs", "tests/extraction/jobs.gd", "PASS late jobs"),
        ("sidestep", "tests/extraction/sidestep.gd", "PASS sidestep "),
        ("return", "tests/extraction/return.gd", "PASS return "),
        ("exit-blackout", "tests/extraction/blackout.gd", "PASS Extraction blackout "),
        ("exit-model", "tests/extraction/model.gd", "EXTRACTION_MODEL_OK"),
        ("exit-view", "tests/extraction/view.gd", "PASS exit view"),
        ("exit-ties", "tests/extraction/settle.gd", "PASS settlement exits"),
        *((f"exit-{zone}", "tests/extraction/routes.gd", f"PASS Extraction {zone} ")
          for zone in ("phoenixSteps", "serviceGate", "transitExit")),
        ("court", "tests/moderate/run.gd", "PASS Court "),
        ("court-model", "tests/moderate/model.gd", "MODERATE_MODEL_OK"),
        ("moderate-ties", "tests/moderate/ties.gd", "MODERATE_TIES_OK"),
        ("pressure", "tests/moderate/pressure.gd", "PASS Court pressure"),
        ("court-view", "tests/moderate/view.gd", "PASS Moderate presentation"),
        *((f"court-{kit}", "tests/moderate/kits.gd", "PASS Moderate kits ")
          for kit in ("civicPulse", "chorus", "arcLoom", "afterimage")),
        ("daemon-model", "tests/daemon/model.gd", "DAEMON_MODEL_OK"),
        ("daemon-run", "tests/daemon/run.gd", "PASS daemon "),
        ("crowd", "tests/load/stress.gd", "PASS load stress"),
        ("title-options", "tests/access/title.gd", "PASS title options"),
        ("title-audio", "tests/access/title_audio.gd", "PASS title audio"),
        ("quit-guard", "tests/access/quit_guard.gd", "PASS quit guard paused"),
        ("quit-guard-terminal", "tests/access/quit_guard.gd", "PASS quit guard terminal"),
        ("focus-modals", "tests/access/focus_modals.gd", "PASS focus modals"),
        ("pointer", "tests/access/pointer.gd", "PASS access pointer"),
        ("return-window", "tests/load/soak_window.gd", "PASS return route"),
        ("options", "tests/access/options.gd", "PASS access options"),
        ("home", "tests/modes/home.gd", "PASS home navigation"),
        ("first-use", "tests/art/first_use.gd", "PASS first use"),
        ("session-only", "tests/access/session_only.gd", "PASS first use session only and keyboard focus"),
        ("archive-awards", "tests/archive/awards.gd", "PASS archive awards"),
        ("archive-history", "tests/archive/history.gd", "PASS archive history"),
        ("bindings", "tests/bindings/check.gd", "PASS bindings"),
        ("binding-menu", "tests/bindings/menu.gd", "PASS binding menu"),
        ("binding-hints", "tests/bindings/signals.gd", "PASS binding signals"),
        ("pad-disconnect", "tests/bindings/disconnect.gd", "PASS gamepad disconnect"),
        ("unsaved-revisit", "tests/bindings/unsaved_revisit.gd", "PASS bindings unsaved revisit"),
        ("lessons", "tests/lessons/check.gd", "PASS lessons "),
        ("lesson-comprehension", "tests/lessons/comprehension.gd", "PASS lesson comprehension and kp_enter"),
        ("tutorial", "tests/lessons/launch.gd", "PASS tutorial launch"),
        ("storage", "tests/archive/storage.gd", "PASS storage"),
        ("storage-edges", "tests/archive/storage_edges.gd", "PASS storage edges"),
        ("backup-a11y", "tests/archive/backup_and_a11y.gd", "PASS archive backup and a11y"),
        *((f"archive-{part}", f"tests/archive/{part}.gd", f"PASS archive {part}")
          for part in ("receipt", "tape", "playback", "ghost", "journal")),
        ("journal-edges", "tests/archive/journal_edges.gd", "PASS archive journal edges"),
        ("calendar", "tests/modes/calendar.gd", "PASS calendar"),
        ("mode-kernel", "tests/modes/kernel.gd", "PASS mode kernel"),
        ("selection", "tests/modes/selection.gd", "PASS mode selection"),
        ("mode-journey", "tests/modes/journey.gd", "PASS journey a01 a02"),
        *((f"finish-{mode}", "tests/modes/finish.gd", f"PASS mode finish {mode} ")
          for mode in ("quick", "standard", "daily")),
        ("contract-route", "tests/contracts/route.gd", "PASS contract route"),
        ("contract-hud", "tests/contracts/hud.gd", "PASS contract HUD"),
        ("contract-controls", "tests/contracts/menu.gd", "PASS contract controls"),
        ("contract-model", "tests/contracts/model.gd", "U-10 model PASS"),
        ("contract-waves", "tests/contracts/waves.gd", "U-10 waves PASS"),
        ("contracts-complete", "tests/contracts/complete.gd", "PASS district contracts"),
        ("choices", "tests/choices/check.gd", "U-09 choices PASS"),
        ("sensing", "tests/branchsense/check.gd", "U-09 branch sensing PASS"),
        ("ricochet", "tests/ricochet/vectors.gd", "U-09 Ricochet vector failures 0"),
        ("workshop", "tests/checkpoints/check.gd", "PASS workshop "),
        ("workshop-menu", "tests/checkpoints/menu.gd", "PASS checkpoint menu"),
        ("six", "tests/checkpoints/six.gd", "PASS six "),
        ("combo", "tests/checkpoints/combo.gd", "PASS combo "),
        ("caption", "tests/checkpoints/caption.gd", "PASS protected caption"),
        ("workshop-cues", "tests/checkpoints/cues.gd", "PASS workshop cues"),
        ("arsenal", "tests/arsenal/vectors.gd", "U-08 vector failures 0"),
        ("roles", "tests/roles/check_roles.gd", "roles failures=0"),
        ("director", "tests/director/check_director.gd", "U-11 PASS"),
        ("patrol", "tests/patrol/check.gd", "PASS patrol 12"),
        ("patrol-controls", "tests/patrol/controls.gd", "PASS patrol controls"),
        ("pacing", "tests/patrol/pacing.gd", "PASS pressure"),
        ("contact", "tests/contact/check.gd", "Contact failures 0"),
        ("pulse", "tests/pulse/check_pulse.gd", "pulse failures=0"),
        ("trace", "tests/encounter/check.gd", "PASS encounter"),
        ("settlement", "tests/encounter/settlement.gd", "PASS settlement"),
        ("registration", "tests/encounter/registration.gd", "PASS registration 100"),
        ("alerts", "tests/alerts/check.gd", "PASS alerts"),
        ("nodes", "tests/nodes/check.gd", "PASS nodes"),
        ("network", "tests/network/check.gd", "PASS network"),
        ("blackout", "tests/network/blackout.gd", "PASS blackout "),
        ("intent", "tests/network/intent.gd", "PASS intent"),
        ("network-controls", "tests/network/controls.gd", "PASS network controls"),
        ("signals", "tests/signals/check.gd", "PASS signals"),
        ("street", "tests/encounter/street.gd", "PASS street"),
        ("queued", "tests/encounter/controls.gd", "PASS queued controls"),
        ("controls", "tests/relay/test_controls.gd", "PASS relay controls"),
        ("view", "lab/encounter/test_view.gd", "PASS encounter projection"),
        ("city-scale", "tests/city/scalability.gd", "PASS city scalability"),
    ]


def encounter_flags(task, test, out, name):
    if task.startswith("civic-blackout-"):
        return ("--", "--civic-seam", task.rsplit("-", 1)[1])
    if task == "civic-journey-high":
        return ("--fixed-fps", "120", "--", "--civic-seam", "--high")
    if task == "civic-journey-access":
        return ("--fixed-fps", "30", "--", "--civic-seam", "--large", "--reduced")
    if task.startswith("civic-"):
        return ("--", "--civic-seam", "--large", "--reduced", "--density") if task == "civic-launch" else ("--", "--civic-seam")
    flags = ("--", "--network") if task == "network-controls" else ()
    if task in ("home", "session-only", "first-use", "title-options", "pointer",
                "title-audio", "focus-modals", "unsaved-revisit",
                "lesson-comprehension", "mode-journey", "writing-onboarding", "audio-shell"):
        flags = ("--", "--home")
    if task == "quit-guard-terminal":
        flags = ("--", "--terminal")
    if task == "return-window":
        flags = ("--", "--operations", "--high")
    if task == "tutorial":
        flags = ("--", "--tutorial")
    if task == "selection":
        flags = ("--", "--operations", "--seed", "18446744073709551615")
    if task == "capture-close":
        flags = ("--", "--crossings", (out / name).resolve())
    if task in ("crossings","eviction","detour"):
        flags = ("--fixed-fps", "60")
    if test in ("tests/modes/finish.gd", "tests/moderate/kits.gd", "tests/extraction/routes.gd"):
        flags = ("--", task.split("-", 1)[1])
    return flags


def exercise_encounter(build, pack, linux_pack, jobs=1):
    if vb.digest(pack) != vb.digest(linux_pack):
        raise ValueError("Encounter pack mismatch")
    cases = encounter_cases()
    if len({task for task, _, _ in cases}) != len(cases) or not 1 <= jobs <= 16:
        raise ValueError("Duplicate task or invalid worker count")
    targets = (("source", ("--path", build.game)), ("windows", ("--main-pack", pack)),
               ("linux", ("--main-pack", linux_pack)))
    def run_case(row):
        label, args, task, test, marker = row
        name = f"{label}-{task}"
        log = build.out / f"{name}-engine.log"
        flags = encounter_flags(task, test, build.out, name)
        # Each process owns a different user folder, log and (if applicable) capture directory.
        budget = 170 if task.startswith(("finish-", "archive-", "journal-", "mode-", "benchmark-", "civic-")) else 60
        output = build.run(name, build.editor, "--headless", *args, "--log-file", log,
                           "--script", ROOT / test, *flags, engine_log=log,
                           timeout=budget * min(jobs, 3),
                           expected_exit=20 if task == "capture-close" else 0)
        return name, task, evidence(task, marker, output)
    checks = {}
    work = [(label, args, *case) for label, args in targets for case in cases]
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        for name, task, lines in pool.map(run_case, work):
            if name in checks or checks.get("source-" + task, lines) != lines:
                raise ValueError(f"Duplicate or divergent proof for {name}")
            checks[name] = lines
    return checks


def build_encounter(cache, out, jobs=1):
    host = {"win32": "windows", "linux": "linux"}.get(sys.platform)
    if not host or platform.machine().lower() not in {"x86_64", "amd64"}:
        raise ValueError("Requires a Windows or Linux x86_64 host")
    if out.is_relative_to(cache) or out.is_relative_to(ROOT / "game") or out.is_relative_to(ROOT / "lab"):
        raise ValueError("Keep the build outside input directories")
    if out.exists():
        raise ValueError("Choose a new build directory")
    vb.inspect_interpreter()
    engine = vb.ENGINE
    for key in (host, "exports"):
        vb.verify(cache / engine[key], engine["archives_sha512"][engine[key]])
    out.mkdir(parents=True)
    editor = vb.portable_engine(cache, out, host)
    build = vb.Build(out, editor)
    if build.run("version", editor, "--version").strip() != engine["version"]:
        raise ValueError("Wrong Godot version")
    templates = editor.parent / "editor_data/export_templates" / engine["templates"]
    template = templates / "linux_release.x86_64"
    with zipfile.ZipFile(cache / engine["exports"]) as z:
        vb.extract(z, "templates/linux_release.x86_64", template)
    if host == "linux":
        template.chmod(0o700)
    name = "CivicPulse"
    sources = stage(build.game)
    pack = build.export(name)
    linux = out / "Linux" / (name + ".x86_64")
    linux.parent.mkdir()
    build.run("export-linux", editor, "--headless", "--path", build.game,
              "--export-release", "Linux", linux, timeout=120)
    vb.verify(linux, vb.digest(template))
    other = linux.with_suffix(".pck")
    checks = exercise_encounter(build, pack, other, jobs)
    native = linux if host == "linux" else pack.with_suffix(".exe")
    log = out / "standalone-engine.log"
    build.run("standalone", native, "--headless", "--verbose", "--log-file", log,
              "--quit-after", "25", timeout=45, engine_log=log)
    native_log = log.read_text(encoding="utf8")
    ready = "READY Civic Pulse "
    if ready not in native_log or "Completed load for: 'res://main.tscn'" not in native_log:
        raise ValueError("Native study scene did not load")
    for rel, digest in sources.items():
        vb.verify(ROOT / rel, digest)
        if Path(rel).name != "export_presets.cfg":
            vb.verify(build.game / staged_name(rel), digest)
    report = dict(host=host, godot=engine["version"], sources=sources,
                  driver=vb.digest(Path(__file__)), windows=vb.digest(pack), linux=vb.digest(other),
                  assets=procedural_assets(sources), native_binary=vb.digest(native), standalone_title=True, tests=checks)
    (out / "encounter.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf8", newline="\n")
    print("PASS", name, "source, Windows PCK, Linux PCK and standalone", host, report["windows"], report["linux"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", required=True, type=Path, help="Directory with the two locked archives")
    parser.add_argument("--out", required=True, type=Path, help="Fresh staging directory")
    parser.add_argument("--jobs", type=int, choices=range(1, 17), default=1, help="Isolated headless processes")
    args = parser.parse_args()
    build_encounter(args.engine.resolve(), args.out.resolve(), args.jobs)
