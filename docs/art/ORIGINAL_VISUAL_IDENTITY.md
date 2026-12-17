# Original visual identity

What Surveillance Survivor looked like, recovered from the private SS-godot masters and their design notes. The masters stay outside this repository ([asset policy](../asset-policy.md)); this page records conclusions only.

## Evidence

- Original gameplay screenshots and sprite sheets in the private baseline checkout, viewed during this work. Mean luma of representative gameplay frames is about 0.38 on a 0 to 1 scale.
- The original art brief: a fictional San Francisco district, "The Civic Seam". It forbids "generic full-neon cyberpunk".
- Owner feedback kept with the masters: keep the courier's narrow stance, opposing arm swing and knee pad; the old legs read as "twiggy".

## What defines it

| Trait | Original | Consequence here |
| --- | --- | --- |
| Time and weather | Overcast, foggy, desaturated. Never sunny. | No blue sky, no warm sun. Cool key, fog in the distance. |
| Ground | Dark wet charcoal paving and asphalt. | The ground is the darkest large surface. Wetness shows as soft lamp reflections. |
| Buildings | Brick, limestone, stucco in muted civic colours. | Painted fronts are desaturated by a third and darkened. |
| Light sources | Small amber street lamps and lit windows. | Warm light is local and motivated. It never floods the frame. |
| Saturated colour | Reserved for information and threat. | Cyan is the courier and safe signals. Amber is watching. Red is detection and damage. |
| Clear colour | Near-black blue-green, about `#0C1012`. | Background and fog sit in that family. |
| Courier | Hooded, faceless, long charcoal-olive coat, ochre lining and patches, satchel, one knee pad. | Rebuilt to that description. See the [character bible](CHARACTER_DESIGN_BIBLE.md). |
| Opponents | Civic machines in navy-grey, each a pun on a city fixture. | Seven distinct silhouettes with one accent each. |

## Palette

| Role | Hex |
| --- | --- |
| Fog light | `CBD1CF` |
| Limestone | `BDB39F` |
| Stucco | `A79C8B` |
| Asphalt | `343D43` |
| Brick | `594541` |
| Bay teal | `406C6A` |
| Transit red | `A83D39` |
| Brass | `A68449` |
| Phoenix gold | `D29A37` |
| Surveillance cyan | `39C8D8` |
| Detection red | `EF4B47` |

## How the 3D lab had drifted

The corridor lab was lit as a clear day: sky `ABC7D6`, ambient energy 0.65, sun energy 1.58 and pastel fronts. Its gameplay frames measured a mean luma of 0.50 to 0.57 with up to a third of pixels above 0.8. Nothing in the scene was darker than mid-grey, so cues had no contrast to work with. Opponents were built from 3 to 20 prisms and only bobbed. The courier's legs cycled on a clock, not on distance travelled.
