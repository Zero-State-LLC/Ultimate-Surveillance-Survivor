# Audio direction · U-16

Ticket #25 (U-16), acceptance A02, A03, A05 and A14. Every sound in the encounter build is synthesized at runtime by project code. There are no audio files, samples, sound libraries or media from earlier Surveillance Survivor repositories. Sound reads kernel snapshots and ordered events only. It never writes to the kernel, and wall-clock time never changes a gameplay fact.

## Intent

PROPOSED. Surveillance is the mechanic, so you should be able to hear it. A camera noticing you, its Confidence building, each alert it sends and each rise in Detection should have its own sound, from first contact up to Lockdown. You should also be able to tell where you are by ear. Each of the seven districts has a quiet bed of its own, and you should know what is attacking you before you read its nameplate. The score follows the threat, not the clock. Critical alerts always win the mix.

## Modules

| Module | Owns |
|---|---|
| [synth.gd](../lab/encounter/synth.gd) | Deterministic recipe renderer: sine, triangle, pulse, saw, noise (integer LCG) and two-operator FM parts. It also handles envelopes, glides, one-pole filters, vibrato, tremolo and repeats. Loop beds snap frequency, vibrato, tremolo and FM ratio to whole cycles, warm filters up and crossfade noise over a 0.25 s seam. |
| [soundscape.gd](../lab/encounter/soundscape.gd) | The single owner of the audio rules: district beds and chimes, surveillance and enemy cue recipes, the cue key for each event, the critical-fact predicate, which facts are new to a presenter, intensity, tension and the tracked camera. Pure static functions. |
| [mix.gd](../lab/encounter/mix.gd) | Creates the runtime buses through AudioServer and applies ducking. |
| [ambience.gd](../lab/encounter/ambience.gd) | Plays the district bed with crossfade, border hysteresis and chime, the Exposure tension layer, the Lockdown siren and the spatial tracking click. |
| [spatial.gd](../lab/encounter/spatial.gd) | The existing one-shot presenter, now playing the designed cues. Captions are unchanged, and every new cue adds a caption. |
| [score.gd](../lab/encounter/score.gd) | The existing three-stem score, now driven by intensity, with boss-phase key changes and retry restarts. The interface the SDK silent build and the Tatami study stand in for is unchanged. |

Synthesis runs ahead of time on one low-priority worker thread per module, never per frame. Each worker can be cancelled, and shutdown waits for it. Until a clip arrives, the presenter falls back to the sound it used before.

## Buses and mix

| Bus | Carries | Ducked by critical facts |
|---|---|---|
| USS Music | the three score stems | no; the score lowers its own stems by 12 dB, as before |
| USS Ambience | district beds and chimes | −10 dB |
| USS Effects | routine one-shots, movement, tension, siren, tracking | −6 dB |
| USS Alerts | cues with priority 3 or higher (contact, alerts sent, Detection, arrival, phase, harm, run end) and every cue for a critical fact | never |

All four buses send to Master. The player's levels stay on each voice: Master × Effects for cues, movement and ambience, and Master × Music for the score. Bus volume carries only ducking, so the levels and the duck never fight over the same control. Ducking holds for 0.74 s after the last critical fact and fades over 0.32 s. Critical facts are warnings, arrivals, camera contact, alerts sent at a Confidence threshold, delivered alerts, Detection changes, boss phases, death, and damage to the courier only. A critical fact's own cue always plays on the Alerts bus, so it is never ducked by the fact that caused the duck.

The shell presents the last accepted batch on every frame until the next move. Each presenter acts on a fact once, keyed by tick and then ordinal, so a batch already heard never re-arms a duck. A retry clears the duck.

## Surveillance cues

| Fact | Cue | Caption | Bus |
|---|---|---|---|
| Camera contact gained / lost | `acquire` rising two-tone with static / `release` falling tone | CONTACT / LOST | Alerts |
| Camera tracking | `track` click from the camera's position, every 24 ticks at first sight and every 6 near certainty | Confidence meter and the camera's gold field rim (existing) | Effects |
| Confidence 400 / 700 / 900: the camera sends an alert | `lock1` two pulses, `lock2` three faster and higher, `lock3` a held tremolo tone | ALERT SENT 1/3 / 2/3 / 3/3 | Alerts |
| Alert delivered / dropped | `relay` FM chirps / `dropped` cut-off | ALERT / ALERT LOST | Alerts / Effects |
| Detection rises | `escalate_observed`, `escalate_tracked`, `escalate_hunted`, `escalate_lockdown`: longer and harsher with each band | OBSERVED / TRACKED / HUNTED / LOCKDOWN | Alerts |
| Detection falls | `recover` falling two-note | HIDDEN and so on | Alerts |
| Exposure | continuous tension drone, louder and higher in pitch as Exposure approaches the next band | Exposure meter and Detection label (existing) | Effects |
| Lockdown | siren layer; steady two-tone when reduced motion and flashes is on | LOCKDOWN | Effects |
| Node hit / suppressed / restored / destroyed | `nodeHit` FM tick, `suppressed` falling gate, `restored` rising, `destroyed` crunch with debris | (none) / SUPPRESSED / RESTORED / DESTROYED | Effects |
| Tamper spike / blackout | `tamper` buzz / `blackout` power-down | TAMPER / BLACKOUT | Effects / Alerts |
| Run lost / Lockdown end | falling cadence / siren collapse | COURIER DOWN / LOCKDOWN | Alerts |

## Districts

PROPOSED. Each bed is an 8 s, 16 kHz loop that closes without a seam. A district change crossfades over 1.6 s and plays a soft two-note chime, which is different for each district. The district name on screen is the visual equivalent.

The city reports the nearest hub, so walking along a border can flip the district every few steps. Sound follows a new district only after it has held for 45 ticks (0.75 s), and chimes are at least 240 ticks (4 s) apart. If you step back while the old bed is still fading out, that bed fades back in from where it was instead of restarting. After pause, mute or a zero level, a bed resumes from its place and fades in over the same 1.6 s.

- Residential Wedge: dusk wind, window units, crickets, a far chime.
- Transit Cut: rail rumble, line hum, track joints.
- Civic Plaza: open air, crowd murmur, fountain, pigeons.
- Service Seam: drizzle, ventilation, pipe drips.
- Grid Junction: transformer hum with beating, crackle.
- Authority Court: hall drone on D and A, a slow metal swell.
- Phoenix Steps: water lapping, spray, gulls, a far horn.

OBSERVED. The [model exercise](../tests/audio/model.gd) renders the beds with these SHA-256 PCM digests on two runs:

| District | Digest |
|---|---|
| Residential Wedge | `b6963d7fc8c0ebac76566b7b70bb0352ad679c1368c8a4eec6340c83850d7e92` |
| Transit Cut | `ba684c64f3db3ca617dd15ba359854e5c645f2a62f02a3d3d02cd26afcf1be5e` |
| Civic Plaza | `b81511dca70241eaacd6716fb77b2d495fc00b8920824d6b4ad47c0800d510ab` |
| Service Seam | `4407b57db779c5b73ed7ce52216d8ed68dbfe8b81481a2b569f6c9e93803b9c0` |
| Grid Junction | `76d9009749c9fc18a404961429c8f0cf06d24951235e167b4a43da85fa583285` |
| Authority Court | `b96312daa40ba9b42622bd48825f1a3b18481ef5beb31dc385576c3598835684` |
| Phoenix Steps | `1e676c010a29cb2b303b852095c0f12a07e0a4987fa3ab6a7bdc541beb494f32` |

## Enemies

Every attack warning keeps the shared two-ping alarm, so a warning still reads as a warning, and adds a timbre for its archetype. The arrival forecast plays the same signature without the alarm.

| Archetype | Signature |
|---|---|
| Autonomous Informant | fast shutter clicks over a low saw |
| Interceptor Drone | rotor buzz, rising |
| Fog Analytics Cloud | slow filtered hiss with a low tone |
| Sutro Signal Witch | high warbling glide |
| Victorian Vendor | wooden knocks and a bell |
| Cable Car Correlator | metallic FM clang over rumble |
| Relay Warden | low pulsing drone |
| Improper Search Daemon | dense FM growl with data ticks |
| Algorithmic Moderate | low thud and a dark fifth |

Captions keep the existing wording, such as LINE LEFT. The enemy nameplate is the visual equivalent. Defeats play a short burst, limited to one every 6 ticks. A boss defeat always plays.

## Intensity and transitions

Intensity runs from 0 to 100 and is a pure function of the snapshot. It rises with the Detection band, live camera contact, living enemies within 12 m, an active boss and its phase, an active extraction, and courier HP at or below 30. Below 20 the score plays only the calm bed. Rhythm enters at 20, contact being the usual trigger, and swells within its tier. The Court ostinato enters at 60: Hunted, a boss, or an extraction.

- Boss phase: a 0.5 s rhythm break, after which all stems move up one semitone per phase above the first. The break changes only levels and pitch, and no stem restarts. Sample alignment between stems is not measured. A defeat returns them to the home key.
- District change: once the new district holds, the bed crossfades and the chime plays.
- Extraction: full intensity.
- Death or Lockdown end: a terminal cadence on the Alerts bus with its caption.
- Retry: the clock rewinds, every stem restarts from bar one at home pitch and unducked, and ambience resets without an opening chime.

## Accessibility

Every new audible fact has a caption, or an existing visual twin as the tables above show. Mute and a zero level stop the voices they govern and start no new cue, while captions still appear: a zero Master or Effects level silences cues, movement and ambience, and a zero Master or Music level silences the score. Pause and focus loss stop the score and ambience, and no new cue starts while the simulation is held. Muted captions stay at 42 characters or fewer and do not duck anything. INFERRED: for sound, "reduced" means no sweeping siren, so the Lockdown siren holds a steady two-tone. Nothing else changes.

## Evidence

OBSERVED on this Windows host with Godot 4.7.2, on source. Every run used a fresh profile with HOME, USERPROFILE, APPDATA, LOCALAPPDATA and the XDG variables redirected, as `verify_build.isolated_environment` does.

- New encounter tasks pass: audio-model, audio-ambience, audio-cues, audio-score and audio-shell. They are listed in `encounter_cases()`.
- Existing tasks also pass: score, mixer, spatial, large, alerts, network, retire, title-audio, access, focus, focus-modals, boarding, interruption, pressure, controls, home, pointer, journey (seven districts), lessons, daemon-run, mode-journey and finish-quick.
- Worker synthesis takes about 2 s for ambience, about 0.4 s for cues and 26 to 33 s for the model exercise, which renders everything once and every whole-loop part alone.
- The seam check caught 93 of 96 arbitrary splices in tonal and low-passed parts. Against synth copies with frequency, vibrato or tremolo snapping, the noise crossfade or the filter warm-up removed, the old largest-step check caught 3 of 5 and this one catches 5 of 5.
- A short real-window run used the WASAPI driver at 44.1 kHz and recorded the Master mix on the accepted tour and each bus on a scripted walk into camera 71.
  - Tour: peak −5.7 dBFS (−7.2 dBFS in the Daemon fight). Nothing clipped and no second was silent.
  - Walk: contact, ALERT SENT 1/3 to 3/3, ALERT, then Observed, Tracked, Hunted and Lockdown by tick 498. Each step played on the expected bus with its caption. The ambience and effects ducks engaged and released, alert delivered played on the Alerts bus, the tension layer rose from −28.8 dB to −15 dB, and the siren entered at Lockdown. Master peak −9.9 dBFS. The engine reported no errors.
  - On the accepted tour the city view never flickers at a border: six district changes and six chimes, each now 45 ticks after the name changes on screen.
- The baseline build without these changes has the same one-off stall at tour tick 8: 1702 to 2343 ms over three baseline runs and 1649 to 2537 ms over three runs of this build, on a shared machine. The second-worst frame was 24 to 153 ms on the baseline and 26 to 46 ms on this build.

## Limits and open questions

NOT_COMPUTABLE here: subjective balance, whether the districts can actually be told apart by ear, and comfort over a long session. Nobody has listened to this build, so this document is not a human evaluation.

- Bed level. Pre-duck, the ambience bus measured about −44 dBFS RMS, around 10 to 13 dB under the calm score. Is that loud enough to notice a district change?
- Should ambience follow the Effects level, as now, or the Music level?
- Is a steady siren the right meaning of "reduced" for sound?
- Near certainty the tracking click repeats every 0.1 s. Is that informative or tiring?
- The accepted tour never enters camera contact. Only the scripted walk and the headless exercises cover the surveillance cues.
- The loop check in the model exercise compares each wrap with the steps around it (1.5 times the local 99th percentile of first and second differences). It also renders every whole-loop part alone and checks the renderer closes deliberately ill-fitting rates. It catches more than 90% of arbitrary splices in tonal and low-passed parts. It cannot verify broadband noise parts such as Civic Plaza's air, Service Seam's drizzle or Phoenix Steps' spray: a splice there is indistinguishable from another noise sample, and by the same measure inaudible.
- Copy review of `ALERT SENT %d/3`, `COURIER DOWN` and the run-end `LOCKDOWN` was the integrator's (W114), not an independent reviewer's.
- Listen on physical speakers and headphones through contact, recovery, both fights, extraction and a retry before closing #25.
