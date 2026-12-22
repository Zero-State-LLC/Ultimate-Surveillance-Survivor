# Lighting bible

Implemented in `light_scene`, `pool` and `grade` in [street.gd](../../lab/corridor/street.gd). The playable Civic Pulse encounter uses its own dusk-to-night grade: see [Civic Pulse lighting](CIVIC_PULSE_LIGHTING.md).

## Hierarchy

| Layer | Setting | Job |
| --- | --- | --- |
| Sky fill | Ambient `A3A9AB`, energy 0.78 | Carries the frame. Neutral grey, so nothing goes blue or black. |
| Key | Directional `C9CFD4`, energy 0.5, shadow opacity 0.5 | Form and one shadow direction. Soft penumbra in High only. |
| Fog | Density 0.008, `8D999B`, energy 0.8 | Depth. Far blocks fade to the background `5C676B`. |
| Practicals | Lamp spots energy 2.4, reach 6.5 m. Shopfront and window spill 0.6 to 0.9 | Small warm accents on wet paving. No shadows. |
| Emissive glass | Half-strength emission on lit panes | Says the buildings are occupied. Must stay below the actors in contrast. |
| Signals | Unshaded cues, cast glow surfaces | The brightest, most saturated things on screen. |

Tone mapping is ACES at exposure 1.0, white 6.0. Glow is on at intensity 0.3 with threshold 1.0, so only emissive signals bloom. Ambient occlusion is on in High only.

## Surface grade

Every world colour passes through `grade`: value to the power 1.25 times 0.82, saturation times 0.6. Emissive practicals skip it. Paving is mid-grey with a wetness mask that lowers roughness to 0.3, which is what turns lamp light into soft reflections.

## Exposure bands

[bands.json](../../tools/visual-regression/bands.json) holds the accepted range per capture shot. [check_bands.py](../../tools/visual-regression/check_bands.py) fails a capture that leaves it.

| Metric, gameplay shots | Band | Now | Before this work |
| --- | --- | --- | --- |
| Mean luma | 0.27 to 0.42 | 0.33 to 0.37 | 0.50 to 0.57 |
| 5th percentile | 0.05 to 0.16 | 0.09 | 0.10 |
| Pixels above 0.8 | under 3 % | 0.4 % | 17 to 33 % |
| Pixels under 0.02 | under 2 % | 0 % | 0 % |
| Mean saturation | 0.10 to 0.30 | 0.17 to 0.18 | 0.25 to 0.31 |

The original game's gameplay frames average about 0.38.

## History

The first rebuild in this pass went to a dark blue dusk with strong amber pools, mean luma 0.20 to 0.25. An independent review against the original screenshots found it too dark and too blue, and found that actors sank into the ground. The current grade is the correction. Do not go back below a mean of 0.27.

## Rules for new content

- A warm light needs a visible fixture.
- No shadowed local lights without a measured frame cost.
- Check a new scene with the capture and band tools before review.
