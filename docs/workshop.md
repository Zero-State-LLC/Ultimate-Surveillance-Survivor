# Countermeasure Workshop

Press **P**, then **Tab**, then **Enter** in [Civic Pulse](residential-trace.md#run-from-the-repository-root). On a controller click the right stick, press X, then A. Or launch with `-- --workshop`. The picker still supports all four kits and three difficulties. Retry keeps the kit and clears upgrades. This is an isolated rehearsal with no save, ranked reward or campaign clearance.

Defeat an enemy for one point or disable a node for two. Each node scores once, whether suppressed or destroyed. Earn two points for the first upgrade, two more for its specialization, then three per perk. Movement, hostile warnings, contact timers and damage stop while choosing. Release the controls, use Up and Down, then Enter or A to equip. Escape or B pauses and preserves the offer. Release again before moving. Practice checkpoints continue after the second perk so you can exercise subsequent-clear effects.

| Branch | First specialization | Second specialization |
|---|---|---|
| Signal Jammer reduces direct Exposure by 35% and pulse gains by 25%. Earn Sync for 12 effective points saved. | Dead Air cancels one early pulse per dodge and extends suppression to four seconds. | Short Memory recovers four points per tick after 30 clear ticks. |
| Ricochet Pulse adds a five-damage continuation on a kill or Camera hit. Node integrity damage earns Sync. | Long Wire reaches eight metres. | Closed Circuit can also bounce on a surviving target. |
| Ghost Step conceals contact for half a second. Clean crossings and projectile evasions can earn Sync. | Long Fade conceals for 48 ticks and leaves a one-second decoy. | Slipstream cuts a clean crossing's recharge to 54 ticks, or 42 with Quick Recovery. |

Try Chorus and Closed Circuit against a cluster. The continuation reserves its own recipient before echoes are assigned. Three distinct confirmed hits on a natural root earn Sync. A bonus derived from Sync cannot refill it. A removed node alone cannot count as leaving a live field. Concealment leaves Afterimage's underlying field test intact. Rounding Jammer independently each tick would save 100 points out of 200. Fractional carry preserves the intended 70.

## Reproduction and limits

The [six-path tape](../tests/checkpoints/six.gd) uses the same Chorus Assist inputs on seed 20261212. It approaches a Relay, suppresses the west Camera, dodges as the field recovers and heads east. Each branch reaches both perks. The tape verifies specific effects including a Long Wire hit beyond five metres and a nonlethal Closed Circuit continuation. Across all six routes it accepts 7,356 movement ticks and 24 selections. A private mutation shortening Long Wire to five metres failed at tick 1225. [The combo tape](../tests/checkpoints/combo.gd) tests an early rejected dodge and a legal dodge at 42 ticks.

Review reproduced a choice event colliding with an earlier damage ordinal, held Enter escaping the neutral gate, a missing combined cooldown discount and a lost suppression caption. [Admission](../tests/checkpoints/check.gd), [queued input](../tests/checkpoints/menu.gd) and [caption](../tests/checkpoints/caption.gd) probes exercise the corrected behavior. [Sensing](../tests/branchsense/check.gd), [Ricochet](../tests/ricochet/vectors.gd) and [offers](../tests/choices/check.gd) have independent vectors.

The field trials exercise the progression rules while the campaign is in development. Their points do not stand in for required contracts. Human playtesting, physical pad verification, audible mix approval and visual benchmark review remain open.

[All 93 local results](../tests/checkpoints/editor-packs.json) cover source and both desktop packs. SHA-256 was `a27086ba05f5c0e869af639e5342ddd0bb77d2f5bfd4fc869c7c344de62adff4` for each pack. Local import and export still reported the restricted editor listener. The accelerated caption test originally left audio playbacks outstanding on exit. Yielding to Godot during replay cleared that warning in eight runs and the full comparison. The engine diagnostic check remains active.
