# Player Journey, Controls & Accessibility Audit (Issues #26 & #28, A01–A02)

This report records verified engineering evidence from the Lane D shell, controls,
and accessibility audit on Godot `4.7.2.stable.official.ed1daf0bf` (base commit
`cb133003f031e4fd298942afe309e693320d1382`, branch `neon/d-journey`). Every claim
is labeled `OBSERVED`, `INFERRED`, `PROPOSED`, or `NOT_COMPUTABLE`.

## 1. Shell & Controls Defects Diagnosed and Fixed (Red -> Green)

All production changes remain strictly inside the shell/presentation layer
(`lab/encounter/main.gd`, `lab/encounter/home.gd`, `lab/encounter/options.gd`,
`lab/encounter/lessons.gd`). No deterministic 60 Hz kernel logic, tuning
constants, or historical replay digests were altered.

| Defect | Root Cause (`OBSERVED`) | Minimal Fix | Behavioral Regression Test (Red -> Green) |
| --- | --- | --- | --- |
| **Title / front-end music playback & standalone `--quit-after` leak** | `_title()` called `reset()` before `home.open(...)`, `_show_state()` did not include `home.visible or history.visible or options.visible` in `score.present()`'s pause flag, and `_title_view()` did not pause `score`. Music started on Title/History/Settings and leaked 6 `ObjectDB` instances (`3 AudioStreamWAV` + `3 AudioStreamPlaybackWAV`) under abrupt `--quit-after` exit. | Extracted `_front_visible()` for `score.present()` pause gating, paused `score` in `_title_view()`, and moved `journal.leave(course)` + `home.open(...)` ahead of `reset()` in `_title()` to eliminate transient `play()`->`stop()` churn. | `tests/access/title_audio.gd` (RED: `[false, false, false, true, true, false]` -> GREEN: `PASS title audio`); standalone exported `CivicPulse.x86_64 --headless --verbose --quit-after N` (`N in {25, 25, 25, 40, 60, 120}`) observed 0 leaks vs 6 leaked instances on `cb13300` at `N=40,60`. |
| **Accidental unpaused `KEY_Q` instant-quit** | `main.gd` called `close_lab()` unconditionally on `KEY_Q` during active unpaused gameplay, unlike `JOY_BUTTON_B` which already gated quit behind `gate.paused or course.complete()`. | Gated `KEY_Q` to `if gate.paused or course.complete(): close_lab()`. | `tests/access/quit_guard.gd` (paused & `--terminal`; RED: `FAIL unpaused Q quit at tick 0` -> GREEN: `PASS quit guard paused` and `PASS quit guard terminal`). |
| **Focus loss / suspend-resume modal & 200% redraw gaps** | On `NOTIFICATION_APPLICATION_FOCUS_OUT`: (a) `_show_state()` was skipped, leaving 200% (`large.gd`) stuck on active HUD while unfocused; (b) Controls remapping (`_selection.has("row")`) and Setup Picker (`choosing`) were wiped/closed (kicking `from_title` back to Home and abandoning unsaved bindings without cleanly cancelling `listening`); (c) 1-frame pending `launching` window could strand `from_title`; (d) `pointer_confirm` was not cleared; (e) returning from Settings/History to Home left `home.pad` stale; (f) entering Picker from Home skipped immediate `_show_state()`. | Preserved `choosing` across `FOCUS_OUT`, cancelled pending `launching` back to Picker, cancelled `_selection.listening` with `"Capture cancelled"`, extracted shared `_interrupt_play()` (clearing `pointer_confirm` + momentary inputs, pausing, hiding `signals`, calling `_show_state()`), ran `_show_state()` on Home->Picker entry, and synced `home.pad = gamepad` + redraw on return to Home. | `tests/access/focus_modals.gd` (RED: `FAIL settings focus` -> GREEN: `PASS focus modals`). |
| **Controls remapping stale `unsaved` flag on unavailable profile** | In `_edit_bindings()`, `_selection.unsaved = true` ran after `_selection.erase("row")` and was not cleared on re-entry (`KEY_K`) or after subsequent edits, so revisiting Controls on an unavailable profile skipped the `"Session only"` warning on the first Back press. | Cleared `_selection.erase("unsaved")` on entry, exit, capture, and reset. | `tests/bindings/unsaved_revisit.gd` (RED on `cb13300` `Linux.pck`: `FAIL bindings unsaved revisit` -> GREEN: `PASS bindings unsaved revisit`). |
| **Active gamepad disconnect mid-run & rumble cleanup** | `main.gd` did not connect `Input.joy_connection_changed`, so disconnecting the active `pad_id` left gameplay running unpaused with stale `pad_id` and gamepad prompts. | Connected `Input.joy_connection_changed` (disconnected in `_exit_tree()`): guarded on `not connected and pad_id >= 0 and gamepad and device == pad_id`, clears `pad_id = -1`, falls back to keyboard prompts on Home/Settings/History (`options.set_pad(false)`), cancels pending `launching` back to Picker, and calls `_interrupt_play()` during active play; also stops rumble on settings disable, `FOCUS_OUT`, and `silence()`. | `tests/bindings/disconnect.gd` (RED: `FAIL disconnect pause [false, true, false, 3, true]` and RED on idle-pad disconnect while on keyboard -> GREEN: `PASS gamepad disconnect`). |
| **Defensive `Lessons.hint()` Lockdown accuracy & Numpad Enter parity** | `lessons.gd` returned `"Out of HP. Retry to practice your dodge."` for any non-extracted `state.terminal`, including `"lockdown"` at full HP (defensive API accuracy; Field training itself continues under Lockdown via `_nodes != null`, where authoritative Lockdown threshold is `900` Exposure in `game/contact.gd`). `home.gd` and `main.gd` did not accept `KEY_KP_ENTER` alongside `KEY_ENTER` (whereas `options.gd` did). | Formatted `state.contact.exposure` dynamically for `terminal == "lockdown"` (`"Lockdown at %d Exposure.\nBreak camera contact earlier." % state.contact.exposure`, <=46 chars/line, matching `overlay.gd`/`large.gd`) and accepted `KEY_KP_ENTER` across Home, Picker, Controls, Upgrade Offer, Pause, and neutral-input hold guard. | `tests/lessons/comprehension.gd` (RED at `900`/`950` Exposure -> GREEN: `PASS lesson comprehension and kp_enter`). |

## 2. A01 & A02 Verification Summary (`OBSERVED`)

### Automated Test & Mode Coverage (Fresh Isolated Profiles)
- **Staged worktree (`source`) — Linux Godot 4.7.2 & Native Windows x64 Godot 4.7.2 console**:
  - 38/38 Linux and 38/38 native Windows tests passed (76/76 total) with zero `SCRIPT ERROR`, `ERROR`, `WARNING`, or `ObjectDB` leaks across all logs:
    - `tests/access/*` (14 invocations: `check`, `interrupt`, `options`, `pointer`, `retire`, `session_only`, `spacing`, `standard`, `status`, `title`, `title_audio`, `quit_guard` paused & terminal, `focus_modals`)
    - `tests/bindings/*` (5 tests: `check`, `menu`, `signals`, `disconnect`, `unsaved_revisit`)
    - `tests/lessons/*` (3 tests: `check`, `launch`, `comprehension`)
    - `tests/modes/*` (8 invocations: `calendar`, `kernel`, `home`, `selection`, `journey`, `finish` for `quick`, `standard`, `daily`)
    - Regression checks (8 tests: `tests/art/first_use.gd`, `tests/art/focus.gd`, `tests/art/score.gd`, `tests/art/mixer.gd`, `tests/checkpoints/menu.gd`, `tests/contracts/menu.gd`, `tests/large/check.gd`, `tests/archive/history.gd`)
- **Exported Windows Release Pack (`CivicPulse.pck`, SHA-256 `a07b9d3c543d8dab0c613199a3dd8373f9b204325168fdea0f5e6da670f341ed`; earlier pre-polish pack `28e3a14d2e2b7719f2dcf2f817fdb3b69f7a7e9b92cf08769073da0e3929111a`) on Native Windows x64**:
  - Fresh-profile 2x completions verified on all four modes:
    - Field training (`tests/lessons/check.gd` ×2): `9441` ticks, 17 cues, all 3 branches.
    - Quick (`tests/modes/finish.gd -- quick`, 2x across retry): `9339` ticks, `hp=42`, digest `8f8236107725bed26791de97f54cfc915fbd07a46625e7e6e4db8d43d7cbd6d0`.
    - Standard (`tests/modes/finish.gd -- standard`, 2x across retry): `11993` ticks, `hp=46`, digest `e23bacb4450af0b451707c50619a367bee696b6fcd1c847aab500146eea14b83`.
    - Daily (`tests/modes/finish.gd -- daily`, 2x across retry): `13164` ticks, `hp=42`, digest `b20481f756a7664f49d68883991aae571d09166a27a0329d5a0dff08afe3bfc3`.
  - Full live shell journey (`tests/modes/journey.gd`): Field training 2x (zero profile writes), Quick Hard defeat + final-hit attribution + `victorianVendor` hazard retry tip + same-seed retry, Quick Hard movement abandonment receipt + simulated restart persistence, Daily locked `Normal` + UTC midnight rollover (same-day retry vs fresh Daily), and rendered 200% HUD cue survival (`HP`, `Exposure`, `Confidence`, enemy warnings, and live captions verified directly inside visible `large.gd` labels) under 200% text + high contrast + reduced motion + Master 0% + explicit mute.
- **Native Windows x64 Exported Executable (`CivicPulse.exe`) Offline Launch & Clean `WM_CLOSE` Shutdown**:
  - Verified on native Windows x64 Vulkan `1.4.357 - Forward+` (`NVIDIA GeForce RTX 5060 Ti`) with isolated offline profiles for both the baseline verified package (`cb13300`, ZIP SHA-256 `244c3b5c6e382f5b600a4b75df3c8453d8ab90cb105f7b67191af828a31a1a70`, PCK SHA-256 `a97f81f8dc711d4e61682e8fb1c33f6e9efff035d74427a7d1c60abe3056c080`) and the Lane D private export (default Title launch, `-- --tutorial`, `-- --operations`): clean startup (`READY Civic Pulse 9bc770cf578385596d1854d03691bcd8bef29473b02f3ebe341d7660cbc8a2d5`), clean `WM_CLOSE` shutdown (`exit=0`), zero script or engine errors.

## 3. Native Windows Assistive Technology / UIA Audit (A02 — `OBSERVED`)

Live Windows UI Automation (`System.Windows.Automation.AutomationElement`,
`TreeScope.Descendants`) was queried against Godot 4.7.2's AccessKit driver on
native Windows x64 (`Vulkan 1.4.357 - Forward+`) running the exported pack.

### Observed AccessKit / UIA Behavior

| Screen / Control | Implementation | `--accessibility auto` (no screen reader running) | `--accessibility always` (simulating Narrator / NVDA) | Interactive UIA Controls / Patterns |
| --- | --- | --- | --- | --- |
| **Title (`home.gd`)** | Custom `_draw()` | 0 UIA descendants exposed until screen reader activates AccessKit | **0 readable text nodes** (`10 ControlType.Group` [`CivicRelay` + 9 `@AudioStreamPlayer`], `1` empty `ControlType.Text`) | **None** (`0` buttons/menu items; only root `CivicRelay` focusable) |
| **100% Picker / Play / Pause (`overlay.gd`)** | Custom `_draw()` | 0 UIA descendants | **0 readable text nodes** from `overlay.gd` itself (on fresh 100% session: `text=0`) | **None** |
| **Settings (`options.gd`, 100% & 200%)** | Pooled `Label` children | Not active without screen reader | **30 `ControlType.Text` nodes** exposing setting titles, live values (`100%` -> `200%`), descriptions, and key hints | **Read-only text only** (`ScrollItemPattern` only; `0` `TogglePattern` / `ValuePattern` / `InvokePattern`; `IsKeyboardFocusable=false`) |
| **Run History (`history.gd`)** | Pooled `Label` children | Not active without screen reader | Exposes all visible `Label` rows (`Run history`, empty-state/receipt text, hints) as `ControlType.Text` | **Read-only text only** (no `ListItem` / `SelectionItemPattern` / `InvokePattern`) |
| **200% Picker / Controls / Play / Pause (`large.gd`)** | Pooled `Label` children | Not active without screen reader | Exposes active `Label` strings (`100 HP`, `HIDDEN`, `Exposure 0`, `GAMEPLAY CONTROLS`, `Run paused`, etc.) as `ControlType.Text` | **Read-only text only** (no `Button` / `MenuItem` / live-region announcements) |

### Observed Assistive-Technology Limitations & Unsupported Features (`OBSERVED`)
1. **Custom `_draw()` UI is completely invisible to screen readers**: `home.gd` (Title screen) and `overlay.gd` (100% Picker, 100% active HUD, 100% Upgrade Offer, 100% Pause/Result) expose **zero** text or menu items to Windows UIA (`Narrator` / `NVDA`).
2. **Hidden pooled `Label` children linger in AccessKit / UIA with stale text**: Across `options.gd`, `history.gd`, and `large.gd`, hiding unused pooled `Label` nodes (`.hide()`) or hiding parent panels (`options.hide()`, `large.hide()`) does **not** remove those nodes or clear their text in Godot 4.7.2 AccessKit. After visiting Settings, History, and 200% Controls, switching back to 100% `overlay.gd` left **68 stale hidden `ControlType.Text` nodes** from previously visited screens exposed in UIA (`IsOffscreen=false`).
3. **No semantic interactive roles, focus tracking, or live announcements**: Across all 11 audited screens, the UIA tree contains only `ControlType.Group` (including 9 internal `@AudioStreamPlayer@*` nodes and root name `CivicRelay`) and non-focusable `ControlType.Text` nodes. Moving menu cursors emits no UIA focus-change events, and real-time tactical captions (`cues.caption()`) do not emit UIA live-region notifications.
4. **No WCAG AA or full screen-reader support claim**: Screen-reader navigation of this desktop build is **unsupported** today. Supported desktop accessibility features verified in this build are keyboard/mouse/synthetic-gamepad menu-to-exit navigation, gameplay remapping with conflict swap, focus-loss pause and neutral-input choice/resume gates, 100%/200% text scaling, high-contrast outlines/panels, reduced motion and flashes, directional sound captions (active even while muted), independent Master/Effects/Music volume controls, and session-only error recovery.

### Proposed Follow-up (`PROPOSED`)
- Clear `.text = ""` (or set `accessibility_live` / detach pooled labels) when hiding pooled `Label` children in `options.gd`, `history.gd`, and `large.gd` if screen-reader partial readout is targeted later.
- Replace or mirror custom `_draw()` menus (`home.gd`, `overlay.gd`) with real focusable Godot `Button` / `MenuButton` / `Control` nodes if screen-reader navigation is added to product scope.

## 4. Open Hardware & Human Gates (Explicit Blockers)

- **Physical gamepad hardware gate (`A02` — OPEN / `NOT_COMPUTABLE` on this host)**: Native Windows Godot observed `Input.get_connected_joypads() == []`. All gamepad journeys (`D-pad`, `A`/`B`/`X`/`Y`, `LB`/`RB`, `L3`/`R3`, `Start`/`Back`, conflict swaps, disconnect/reconnect via `Input.joy_connection_changed`, and `_feedback()` rumble priority) are verified synthetically only. A physical XInput/SDL controller pass on native Windows hardware remains required before closing `A02`.
- **Independent human playtest & comprehension gate (`A20` — OPEN)**: Automated first-time journeys and `lessons.gd` checks verify mechanics and text clarity, not human comprehension. Five independent human playtesters remain required to close `A20`.
- **Assistive technology / screen-reader product scope (`A02` — DOCUMENTED LIMITATION)**: Screen-reader navigation is explicitly unsupported in this build per Section 3.
