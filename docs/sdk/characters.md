# Character kits for Creator Studio 0.1

**Quick start.** Open the player starter, choose **Harbor** and **Pilot**, then select the **head** socket. In Package, replace the default **Source or attribution** text with a specific credit such as `Zero State LLC • Breakwater cap 001 • private SDK example`. If you have rights to use the provided example, check the GLB rights box and import `Breakwater.glb`. The budget should read **64 vertices and 116 triangles**. Turn the courier through one revolution in Close up. Scrub the dodge and look for a gap around the brow. Switch to Gameplay and check the silhouette against the ground grid. The material comes from your palette.

Give your copy a unique lowercase dotted ID, version and author. Record the source or attribution and rights in the project, save it, validate, playtest and export. Keep the editable Blender file for later changes. Replace the GLB on a new version to update the part. An imported part replaces the previous one. Remove or Undo reverses the change. Changing role selects its rig and drops any existing part.

To make a **Vendor**, choose Enemy and try Moss with Guard. Two brass guards flank the striped awning. The mine drawer slides on its cast track. Scrub Warning and Recovery. Use Distant to inspect the simplified kiosk at the same magnification. To make a **Moderate**, choose Boss and try Slate with Pilot. Inspect the scales and lamp during Warning and Recovery. These two roles use stock mechanical rigs and need no imported file. Neither a skin nor its animation changes attacks, statistics, targeting, movement or collision. Custom kits are private, offline and use the 001 rules. Official choices and recordings stay separate.

## Binding contract

Each declaration has exactly six fields. The selected `role` determines `binding` and `rig`. The `shape` is one of `standard`, `pilot`, `guard`. The `palette` is one of `slate`, `harbor`, `moss`. The `parts` array is empty unless a player wears one rigid accessory. A role selects one stock species. Unselected slots keep their existing encounter presenters.

| Role | Binding | Rig | What the game draws |
|---|---|---|---|
| player | courier | courier-1 | Individually skinned corridor courier plus the encounter ground ring and occlusion reveal |
| enemy | victorianVendor | vendor-1 | Instanced walking kiosk with a striped awning, amber sign, moving drawer and red slots |
| boss | algorithmicModerate | moderate-1 | Individual Court scales with stock phase rays, shutters and lamp |

The courier uses metres with X right, Y up and forward along −Z. The Vendor faces +Z in its local batch. The player root sits on the committed street with the street normal supplying local up. At rest each bone has identity rotation and unit scale. The following absolute bone heads are in **millimetres**. A child's local rest translation is its head minus its parent's. The paired rows give L first. The exact bone index order is hips, spine, chest, head, coat_L, coat_R, satchel, then the two arms and three leg bones for L, followed by the corresponding five for R.

| Bone | Parent | Rest head XYZ |
|---|---|---|
| hips | root | 0, 900, 0 |
| spine | hips | 0, 1020, 0 |
| chest | spine | 0, 1220, 0 |
| head | chest | 0, 1500, 0 |
| coat_L and coat_R | hips | ±100, 900, 100 with L negative |
| satchel | hips | −200, 980, 60 |
| upper_arm_L and upper_arm_R | chest | ±245, 1420, 0 with L negative |
| forearm_L and forearm_R | same-side upper arm | ±260, 1140, 0 with L negative |
| thigh_L and thigh_R | hips | ±100, 880, 0 with L negative |
| shin_L and shin_R | same-side thigh | ±100, 470, 0 with L negative |
| foot_L and foot_R | same-side shin | ±100, 90, 0 with L negative |

### Rigid sockets

Origin is the selected bone head. All three axes below are inclusive, signed, bone-local integer millimetres. A part is rigidly weighted 1.0 to its socket. A part outside its bounds fails admission. A part within bounds can still float or disappear inside the coat. Check contact through the whole motion in Close up. A different socket moves the same local coordinates to the new pivot.

| Socket | X | Y | Z |
|---|---|---|---|
| head | −220 to 220 | 0 to 420 | −270 to 220 |
| chest | −225 to 225 | −200 to 240 | −230 to 310 |
| upper_arm_L | −145 to 120 | −270 to 95 | −140 to 140 |
| upper_arm_R | −120 to 145 | −270 to 95 | −140 to 140 |

## Make or edit a part in Blender

The example is original procedural geometry. Blender is optional and only needed to edit a source mesh. The tested helper uses Blender 5.3.0 for Windows x64, build `02f0899d78e3`. The executable SHA-256 was `739a8167f81fc3dbcabaa448bb5335923b04c91f9a2408fd979c778e14d3d642`. Use your own local files. Never import an unfamiliar Blender project as a downloaded kit.

1. Open a copy of `Breakwater.blend` or create a scene containing just one mesh. In Edit Mode change its vertices. The supplied fin has about 43 mm of room above its highest point. Use metres. In Blender, +Z is up and +Y points towards the courier's face. Keep the object origin at the intended socket. Remove all other scene objects and apply transforms and modifiers. Remove shape keys and animation.
2. Save the copy as `MyCap.blend`. From the folder with `harbor_cap.py`, use PowerShell to export to a fresh directory. The first command regenerates an original sample. The second exports your edit. You can run either command on its own.

```powershell
$blender = "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"
& $blender --background --factory-startup --disable-autoexec --offline-mode --python-exit-code 1 --python .\harbor_cap.py -- sample .\Original
& $blender --background --factory-startup --disable-autoexec --offline-mode --python-exit-code 1 --python .\harbor_cap.py -- export .\MyCap.blend .\Revision2
```

3. Check the exit code and `roundtrip.json`. The helper compares millimetre positions and oriented triangles after reopening and reimport. It leaves your edited source untouched. In Studio select the matching socket and import the output `Breakwater.glb`. Studio checks the final quantized bounds and rejects unsupported files. A failed export or import is a reason to fix the source before packaging.

### Supported GLB subset

Use one binary glTF 2.0 file up to 256 KiB with one JSON chunk up to 16 KiB and one embedded binary chunk. One scene selects one untransformed node with one mesh and one indexed triangle primitive. Give positions and indices separate, tightly packed and four-byte-aligned views. Use FLOAT VEC3 POSITION in metres with matching minimum and maximum coordinates and unsigned 16- or 32-bit SCALAR indices. Use at most 384 points and 128 triangles. Remove unused points and triangles that become flat after millimetre rounding. Front faces use glTF counter-clockwise winding. Studio computes face normals and applies the selected trim.

The helper omits normals, UVs, vertex colors, textures, materials, animations, skins, morphs, extensions and extra scene data. Studio rejects additional streams, scene transforms, linked buffers and unsupported records. Bind a rigid attachment using the socket picker. Version 001 has no external skeleton, imported clip, flexible skin, executable, foreign scene or custom shader support. Any tool that writes this subset works. The [Lamplighter lantern](../../sdk/examples/lamplighter/lantern.py) is written by a short Python script without Blender.

The package carries only `bone`, flat XYZ `vertices`, flat triangle `indices` and the original GLB `sha256` in a single part. Coordinates are signed integers rounded to the nearest millimetre. Indices start at 0 and must refer to existing points. The game validates the cooked record again. Only the selected authoring file is read by the converter. The source digest identifies that input. It cannot prove permission or verify the original without the source file. Keep source, attribution and permission records separately.

## Time, appearance and performance

The original 17-bone corridor recipe provides seven 60 Hz clips. The encounter samples the same pose functions. Moving 2.25 m advances one run cycle. A seven-tick blend connects idle and run. The stationary idle loops over 180 ticks. A 12-frame lab dodge is scrubbed over the encounter's 18 accepted ticks with recovery during the final six. The shot uses a 15-tick right-arm gesture on launch or node hit. Player damage triggers an 18-tick upper-body gesture. Reduced motion holds the base pose and uses a shallow brace. Studio can inspect all 66 defeat frames and 60 completion frames. The live game displays the settled terminal pose because the operation clock stops. Only the kernel decides invulnerability.

Vendors use 16 samples per track with idle, pursuit and cast tracks in a vertex animation texture. A live forecast shows the cast. Its confirmed resolution drives a six-tick release and twelve-tick recovery. An interruption cannot manufacture an attack. The Moderate follows the current policy and phase. In its third phase the exposure lamp starts on the tick after resolution. The Studio timeline demonstrates representative states. Spawn displays the initial idle pose and defeat displays the existing grounded fragment burst. Actual attack area and damage always come from the game's forecast and result.

Custom meshes stay inside the existing character budgets. The default Pilot player has 1,068 triangles, plus up to 128 for an accessory. The Guard Vendor has 464 triangles and uses the shared horde path. The Pilot Moderate has 1,048 triangles. The game culls mass actors beyond 140 m and limits High shadows by chunk distance. Performance drops those shadows. Guard and Pilot Vendors shed optional body and roof trim when the nearest edge of a 64 m chunk is over 42 m from the camera on High or 26 m on Performance. The 368-triangle distant model keeps the same body, lamps, palette and animation data. Player and boss keep their full meshes. Studio uses a neutral light rig for inspection. Check the actual dusk-to-night operation in playtest before judging the result.

## Provenance and engineering checks

The source recipe for `uss-breakwater-cap-001` is `sdk/blender/harbor_cap.py` with SHA-256 `6c0b63f10d442784f4925e7d3467d2b0d169dded81f82c03f222551d944ebed0`. The included native example has SHA-256 `065d81467504ff831c252594d113595ee6293d1e39eda55ea1965a59c2386b80`. The GLB has SHA-256 `d83530275beeec20b3a57b2e7ee3efa85c8513a87a4f20aff785c50c7d7b099c`. The helper records the exact files it generates. Newly saved Blender files can have different bytes.

The cap, Breakwater Courier, Tide Vendor and Harbor Magistrate are original code-authored adaptations created by Codex for Zero State LLC from the Civic Seam cast at b60d198f8c51e2ad16599a15e87cdcbc0f0ace9d and the corridor courier at `2b17f66050889179a2fbdebe1ff167b9847b7011`. The cap has no upstream asset. No external art, model service, weights, concepts or textures are included. These files are for private engineering review under the project owner's existing controls. No public license has been granted. Keep unknown sources out of exports. The owner retains commercial clearance and distribution decisions.

Engine checks run through `tests/sdk/actor*.gd` against the staged game. The player test measures planted contact on a ramp and checks the real rest transforms and event poses. The horde test examines the uploaded instance buffer and a 1,000-unit projection. The authority test compares a complete operation against the existing Standard archive state and event digests. The GLB and authority tests accept an optional absolute path to a head accessory after `--`. These checks do not establish native performance, human readability or rights clearance.
