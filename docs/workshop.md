# Countermeasure Workshop

From the title, choose Quick to open setup. Use Tab or X until Workshop appears, then press Enter or A. You can also [launch the encounter](residential-trace.md#run-from-the-repository-root) with `-- --workshop`. Practice offers all four kits and three difficulties. Retry keeps your kit and clears upgrades. It saves no run and grants no unlocks.

Defeat an enemy for one point or disable a node for two. Each node scores once, whether suppressed or destroyed. Earn two points for the first upgrade, two more for its specialization, then three per perk. Movement, hostile warnings, contact timers and damage stop while choosing. Release the controls, use Up and Down, then Enter or A to equip. Escape or B pauses and preserves the offer. Release again before moving. Practice checkpoints continue after the second perk so you can exercise subsequent-clear effects.

| Branch | First specialization | Second specialization |
|---|---|---|
| Signal Jammer cuts direct Camera Exposure by 35% and Exposure from pulses by 25%. Prevent 12 points while eligible for Sync to earn it. | Dead Air blocks one Exposure pulse within 0.6 s of starting a dodge and extends suppression from 3 s to 4 s. | Short Memory removes up to 240 Exposure per second after 0.5 s clear, or 0.3 s with Field Discipline. |
| Ricochet Pulse can bounce to an alerted enemy within 5 m for 5 base damage after a kill or Camera hit. Damaging a Camera or Relay can earn Sync. | Long Wire extends bounce range to 8 m. | Closed Circuit can also bounce when your target survives. |
| Ghost Step hides you from Cameras for 0.5 s when you dodge. To qualify for Sync, take no damage during the dodge and either evade a projectile or cross a live Camera field. A crossing counts only if you end the dodge outside all live fields. | Long Fade extends concealment to 0.8 s and leaves a decoy for 1 s. | Slipstream cuts the cooldown on a clean field crossing to 0.9 s, or 0.7 s with Quick Recovery. |

Try Chorus and Closed Circuit against a cluster. The bounce gets first pick of nearby targets. The echo can then hit a different enemy. Hitting three enemies with one unboosted shot can earn Sync. Sync holds one charge for up to 3 seconds. It takes 2 seconds after a grant before you can earn another. The next shot at an enemy spends the charge, even on a miss.

Afterimage primes when you leave all live Camera fields after at least 0.2 s of contact, or finish a dodge at least 3 m from where it started. Simply disabling a Camera or hiding from it does not count as leaving its field. Your next shot at an enemy within 1.5 s gains 4 damage. You can prime again after 2 s. Signal Jammer carries fractions across contact ticks, so 200 points of direct Exposure cost 130 before caps or other modifiers.

## Reproduction and limits

The [six-path tape](../tests/checkpoints/six.gd) uses the same Chorus Assist inputs on seed 20261212. It approaches a Relay, suppresses the west Camera, dodges as the field recovers and heads east. Each branch reaches both perks. The tape verifies specific effects including a Long Wire hit beyond five metres and a nonlethal Closed Circuit continuation. Across all six routes it accepts 7,356 movement ticks and 24 selections. A private mutation shortening Long Wire to five metres failed at tick 1225. [The combo tape](../tests/checkpoints/combo.gd) tests an early rejected dodge and a legal dodge at 42 ticks.

Review reproduced a choice event colliding with an earlier damage ordinal, held Enter escaping the neutral gate, a missing combined cooldown discount and a lost suppression caption. [Admission](../tests/checkpoints/check.gd), [queued input](../tests/checkpoints/menu.gd) and [caption](../tests/checkpoints/caption.gd) probes exercise the corrected behavior. [Sensing](../tests/branchsense/check.gd), [Ricochet](../tests/ricochet/vectors.gd) and [offers](../tests/choices/check.gd) have independent vectors.

The field trials exercise the progression rules while the campaign is in development. Their points do not stand in for required contracts. Human playtesting, physical pad verification, audible mix approval and visual benchmark review remain open.

[All 93 local results](../tests/checkpoints/editor-packs.json) cover source and both desktop packs. SHA-256 was `a27086ba05f5c0e869af639e5342ddd0bb77d2f5bfd4fc869c7c344de62adff4` for each pack. Local import and export still reported the restricted editor listener. The accelerated caption test originally left audio playbacks outstanding on exit. Yielding to Godot during replay cleared that warning in eight runs and the full comparison. The engine diagnostic check remains active.
