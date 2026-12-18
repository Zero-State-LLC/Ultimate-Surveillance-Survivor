"""Build and verify the opt-in Residential study with locked desktop templates."""
import argparse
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


def staged_name(rel):
    return "courier.gd" if rel == "lab/encounter/runner.gd" else Path(rel).name


def stage(game):
    sources = relay.stage(game)
    # Preserve the frozen Relay sources and their script UIDs. Replace only
    # the encounter actor and atmosphere implementations in the isolated encounter staging directory.
    for frozen_rel, override_rel in (
        ("lab/districts/courier.gd", "lab/encounter/runner.gd"),
        ("lab/districts/atmosphere.gd", "lab/encounter/atmosphere.gd"),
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
    for script in ("options", "home", "history", "awards", "ghost_review", "bindings", "lessons", "journal", "archive", "receipt", "tape", "playback", "ghost", "calendar", "large", "impact", "spatial", "daemon_view", "tour", "appeal", "moderate_view", "plaza", "journey", "district_review", "review_metrics", "transit", "score", "departure", "quay", "rain", "crossings", "detour", "evening", "vat", "horde_mesh", "projectile_mesh", "spectacle"):
        extra.extend(ROOT / "lab/encounter" / (script + ext) for ext in (".gd", ".gd.uid"))
    for path in extra:
        if path.resolve() != path or not path.is_file() or path.stat().st_nlink != 1:
            raise ValueError(f"Unexpected study input for {path.name}")
        sources[path.relative_to(ROOT).as_posix()] = vb.digest(path)
        shutil.copyfile(path, game / path.name)
    return sources


def procedural_assets(sources):
    """Record exact code recipes for the generated encounter visuals and sound."""
    outputs = {
        "atmosphere": "district light, weather and water",
        "city": "courts, streets, walls and links",
        "frontage": "facades and street furniture",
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
        "moderate_view": "Moderate",
        "impact": "recoil and dodge trail",
        "overlay": "combat, objective and field graphics",
        "signals": "network indicators",
        "large": "enlarged HUD",
        "cues": "local sounds",
        "spatial": "positional cues",
        "score": "Last Transfer",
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
        records.append(dict(id="encounter."+name, kind="audio" if name in ("score", "cues", "spatial")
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


def exercise_encounter(build, pack, linux_pack):
    if vb.digest(pack) != vb.digest(linux_pack):
        raise ValueError("Encounter pack mismatch")
    checks = {}
    for label, args in (("source", ("--path", build.game)), ("windows", ("--main-pack", pack)),
                        ("linux", ("--main-pack", linux_pack))):
        for task, test, marker in [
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
            ("large", "tests/large/check.gd", "PASS large"),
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
        ]:
            name = f"{label}-{task}"
            log = build.out / f"{name}-engine.log"
            flags = ("--", "--network") if task == "network-controls" else ()
            if task in ("home", "session-only", "first-use", "title-options", "pointer",
                        "title-audio", "focus-modals", "unsaved-revisit",
                        "lesson-comprehension", "mode-journey"):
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
                flags = ("--", "--crossings", (build.out / name).resolve())
            if task in ("crossings","eviction","detour"):
                flags = ("--fixed-fps", "60")
            if test in ("tests/modes/finish.gd", "tests/moderate/kits.gd", "tests/extraction/routes.gd"):
                flags = ("--", task.split("-", 1)[1])
            output = build.run(name, build.editor, "--headless", *args, "--log-file", log,
                               "--script", ROOT / test, *flags, engine_log=log,
                               timeout=170 if task.startswith(("finish-", "archive-", "journal-", "mode-", "benchmark-")) else 60,
                               expected_exit=20 if task == "capture-close" else 0)
            lines = evidence(task, marker, output)
            if checks.get("source-" + task, lines) != lines:
                raise ValueError(f"Missing or divergent {label} proof for {task}")
            checks[name] = lines
    return checks


def build_encounter(cache, out):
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
    checks = exercise_encounter(build, pack, other)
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
    args = parser.parse_args()
    build_encounter(args.engine.resolve(), args.out.resolve())
