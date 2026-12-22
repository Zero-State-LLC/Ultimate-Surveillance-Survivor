# Creator Studio 0.1

Open **CreatorStudio.exe** from the extracted Windows folder. Keep **CivicPulse.exe** and both matching PCK files beside it. Studio runs offline with a keyboard and mouse. The six starters work without Godot, Blender or an account.

**Save** writes an editable `.json` project, even if an edit needs repair. **Export kit** writes a validated `.usskit` for the game. Keep your projects and versions in a separate working folder. **Open** accepts either format. Opening a package gives you an editable copy.

## First city · East Wharf

1. Choose **Rain Harbor**. In **Package**, set the name to **East Wharf**, the ID to `harbor.east-wharf` and the version to `1.0.0`. Enter your creator credit and a short, accurate source statement. Choose the rights status that applies to your material.
2. Select district **07** in the plan or the district list. Change its name to **Pier Seven**. This district carries primary extraction.
3. Choose **Grid**. Click the empty cell **3,0** east of district 06. You can also set **Grid X** to 3 and **Grid Z** to 0. The second method takes two edits, so a temporary link warning after the first edit is normal.
4. Set **Height** to 3, **Cover X** to 13, **Spawn X** to −8, **Camera Z** to −13 and **Relay Z** to 7. Choose the **Glass** facade and the **Moss** city palette. A seeded offset lets the world generator choose the position instead.
5. Enter seed `117`, choose **Standard**, then **Route**. Use **Detail** to see the ground, cover, arrival point, Camera pair, Relay and objective in the selected district. Toggle layers to separate overlapping symbols. Hover over a marker or a ramp for its role or gate.
6. Select **Validate**, then **Save as** and choose `East Wharf.json`. **Playtest** opens this kit in a separate game process. Check the ramp and extraction approach at street level. Close that window and choose **Export kit** to write `East Wharf-1.0.0.usskit`.

Try an intentional error by moving district 07 one cell farther east. A broken ramp pauses the gameplay preview and blocks export and playtest. Select **Fix** to focus the affected district or field. **Undo** restores the last valid arrangement.

### Reading the plan

The city has seven distinct grid cells, each 64 m across, with X increasing right and Z increasing down. A linked pair must share an edge. A diagonal or a two-cell gap breaks its ramp. Use **Rotate city** or **Mirror** to rearrange all seven centers together. Local offsets still follow the world X and Z axes. The role and objective group travel with the district.

| District | Purpose |
|---|---|
| 01 | Start and cache |
| 02 | Token and alternate Transit exit |
| 03 | Pulse and rescue |
| 04 | Restore, refuge and alternate Service exit |
| 05 | Disrupt and Daemon |
| 06 | Moderate |
| 07 | Primary extraction |

The preview uses the selected mode and seed. Quick and Standard switch the shortcut gated by Restore. In Detail, a gold triangle marks a Camera, a ring marks a Relay, a cross marks an arrival, and a diamond marks an objective. Solid rectangles show blocked ground. The overview uses the compiled geometry. Grid is a placement aid. Playtest shows the facade, street dressing and encounter cues.

Seed and mode are workspace choices. They do not become defaults in the package. Use a decimal seed from `0` to `18446744073709551615` without leading zeroes. A failed seed never chooses another seed for you.

## First character · Night Staff

1. Choose **Templates** and **Breakwater Courier**. Give the kit a new name and ID such as `harbor.night-staff`. Enter its version, creator and source. Choose **Moss** and **Guard**.
2. Choose **Run** and press **Play**. Drag the slider to inspect foot contact. Try **Dodge** and **Fire**, then **Turn 45°**. Compare **Close up** with **Gameplay**. The grid lines are 1 m apart. The preview starts still. Idle and Run loop, while brief actions stop at the last pose.
3. Optionally add a rigid accessory. First replace the default source with accurate credit and set the rights status. Choose the intended socket, confirm that you have permission for that GLB, then select **Import GLB**. The Breakwater example fits **head**. A successful import shows 64 vertices and 116 triangles for that example. Replacing or removing a part can be undone.
4. Save `Night Staff.json`, validate, playtest and export `Night Staff-1.0.0.usskit`. Keep the original mesh and your permission records separately.

The courier uses a 17-bone rig. One rigid part can attach to the head, chest or either upper arm. The input ceiling is 256 KiB, 384 vertices and 128 indexed triangles. The mesh must fit the selected socket after millimetre rounding. The [character guide](characters.md) describes the supported GLB subset, exact bounds and Blender export helper.

**Tide Vendor** and **Harbor Magistrate** edit the Vendor and Moderate appearances. Inspect **Warning**, **Attack** and **Recovery**. For the Vendor, toggle **Distant mesh** to see the simplified model at the same angle. Test the timing and silhouette in play. Changing role replaces the rig and removes the accessory. Undo reverses the change. These kits leave the game rules and combat statistics unchanged.

## Play together and keep revisions

- In the game, open **Content → Import → Choose a local file**. Inspect the first package and choose **Install**. New kits start disabled. Under **Installed**, select **Enable**. Repeat for the second kit. Under **Play**, check the selected city and player before choosing **Custom Quick** or **Custom Standard**.
- For a kit that must always load with a particular companion, choose **Pin companion** in Studio and select the companion's exported file. The project remembers its ID, version and SHA-256. Up to three companions can be pinned. **Clear** removes all pins. Undo restores them. The game permits one city, player, enemy and boss at a time. Studio catches duplicate roles in files it has inspected. After reopening a saved project, use **Pin companion** with each existing file to check its role before adding more. The game checks exact installed versions and their combined requirements.
- Studio playtest starts the current project with its required companions from the game's installed library. The regular selection is ignored. Install the exact companion versions before testing. A missing or incompatible kit produces a game diagnostic. A playtest leaves the project uninstalled and does not create a Custom history record.
- Give each changed release a new version such as `1.0.1`. Use lowercase dotted IDs, three numeric version components and a distinct filename per revision. Preserve exact old packages to restore recordings. Enable the earlier version to roll back. Choose **Use all stock kits** to clear the Custom selection.
- Private packages are limited to 256 KiB including metadata. The package panel shows the project SHA-256. Hover to see the full value. A digest identifies content. It cannot grant rights. Keep private paths, credentials and personal contact details out of the source field.

## Shortcuts and recovery

| Action | Keys |
|---|---|
| Templates / open | Ctrl+N / Ctrl+O |
| Save / save as | Ctrl+S / Ctrl+Shift+S |
| Undo / redo | Ctrl+Z / Ctrl+Y or Ctrl+Shift+Z |
| Validate / playtest | F6 / F5 |
| Export kit | Ctrl+E |
| Move between controls | Tab / Shift+Tab |

Up to 64 edits can be undone. A typing session counts as one edit. Studio keeps the last local draft and a previous copy under its own `uss-creator-001` app-data folder. The draft saves about half a second after editing stops. On restart, choose **Recover** and use **Save as**. If the latest draft is unreadable, Studio reports when it uses the previous one. A named project changes only when you save it. Use **Back to project** to leave the template screen with current edits intact.

If the kit cannot launch, check the sibling game files and the companion list. If a file cannot open, keep the original and recover a draft or reopen a known project. SDK 0.1 uses private `uss-kit-001` packages and `uss-rules-001`. Unsupported project versions require a compatible editor.

## Reading a playtest result

F5 packages the current draft into a temporary file and launches the adjacent game. The launcher pins the exact project and checks a unique return ticket. Finish, or pause and return with Home or LB. Studio displays the outcome, elapsed ticks and digest prefixes for the compiled recipe and observed events. An early exit before the first command can report Started. Failure to admit content is distinct from a missing result. A digest identifies the test. Use the engineering checks for state and cue comparisons.
