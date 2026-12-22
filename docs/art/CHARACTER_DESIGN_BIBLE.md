# Character design bible

For the staged **Civic Seam R3** encounter, see [Courier and street cast](R3_CAST.md). Plates 08 and 09 guide that candidate. The Vendor uses a uniform and ticket reel, the Correlator follows its committed heading on articulated legs and the Warden and Drone remain independent actors. The table below records the original corridor study.

All cast geometry is authored as code in [hostiles.gd](../../lab/corridor/hostiles.gd) and [courier.gd](../../lab/corridor/courier.gd), on the builder in [parts.gd](../../lab/corridor/parts.gd), and generated when the lab loads. There are no model files. Colour is per vertex. There are no textures. Each model has a matte surface and one emissive "glow" surface.

## Rules

1. Civic navy-grey, charcoal and brass bodies. One accent colour per character, on the glow surface only.
2. Readable as a silhouette from the gameplay camera, which looks down at about 58 degrees from 30 m.
3. Each opponent is a city fixture turned watcher. The joke must be visible in the shape.
4. At least two independently moving parts per opponent, as named child nodes of the body.
5. Height encodes threat: fodder under 1.9 m, specialists up to 2.5 m, elite and boss taller and wider.

## Cast

| Character | Role | Silhouette | Moving parts | Height | Triangles |
| --- | --- | --- | --- | --- | --- |
| Courier | Player | Hooded long coat, satchel, one knee pad, ochre lining | 17-bone skeleton | 1.8 m | 992 |
| Autonomous Informant | Fast pursuer | Screen-headed biped with a whip antenna | legs, shins, antenna | 1.84 m | 456 |
| Fog Analytics Cloud | Pulse | Ring of six vapour pods round a core | six pods, ring | 1.46 m | 716 |
| Cable-Car Correlator | Charger | Cable car body on legs, roof bell | legs, shins, bell | 1.53 m | 628 |
| Sutro Signal Witch | Ranged, keeps distance | Cloaked cone under a red-and-white lattice mast | mast, dish, head | 2.49 m | 1,508 |
| Victorian Vendor | Mine layer | Walking kiosk with striped awning | legs, shins, awning, drawer | 1.50 m | 624 |
| Improper Search Daemon | Elite | Tall column, brass collar, orbiting probe ring | ring, crown | 2.29 m | 712 |
| Algorithmic Moderate | Boss | Octagonal podium, four pylons, balance scales | pylons, scales | 2.47 m | 1,192 |

Counts are printed by [the asset test](../../tests/corridor/assets.gd).

## Material response

One shader serves the cast ([models.gd](../../lab/corridor/models.gd)). Vertex colour is albedo. A view-dependent rim and a small self-lift keep hulls from sinking into unlit asphalt. The glow surface scales with awareness and telegraph state. A hit flashes the whole figure towards white for 0.12 s.

## References

Concept images were generated locally with ComfyUI. They are quarantined outside the repository; see [provenance](ASSET_PROVENANCE.md). They guided proportion and motif. No generated geometry or texture is in the game.
