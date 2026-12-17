# Visual benchmarks

Five shipped games used as yardsticks. These notes come from general knowledge of the published games. No screenshots or assets from them were downloaded, stored or traced, and nothing here was measured from their frames.

| Game | What it does well | What this project takes | What it leaves |
| --- | --- | --- | --- |
| Signalis | Low-poly figures under hard, sparse light. Red is rationed so it always means something. | Rationed accents. Faceted forms that read by silhouette, not texture. | Its retro dithering and screen noise. |
| Darkwood | Top-down horror where darkness is the play space and light is information. | Light pools as navigation. The ground stays dark between them. | Vision-cone blackout. This game must keep the whole street readable. |
| Control | Brutalist civic architecture, one strong accent per scene, light that explains the room. | Institutional, bureaucratic menace in the opponent designs. | Volumetrics and ray tracing at its cost. |
| INSIDE | Near-monochrome frames in which a single colour steers the eye. Animation carries weight through anticipation and follow-through. | Desaturated world and a courier whose run has contact, push-off and coat lag. | Its side-on staging. |
| GTFO | Fog as depth. Cold ambient against warm practical lamps. | The cool-ambient, warm-practical split and distance fog. | Its near-total darkness. |

## Targets derived from them

- One dominant hue family per frame, cool. Warm light covers well under a quarter of the frame.
- Saturated colour only on things the player must act on.
- Every character readable as a black silhouette at gameplay size.
- Characters animate on distance travelled and on game state, never on a free-running clock alone.
