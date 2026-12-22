# Play a local operation

## Install and select kits

1. Extract the Windows folder to a new location. Keep each program beside its matching PCK. The game and Studio run offline. Only open the programs from this verified build. Never run code from a downloaded kit.
2. Start **CivicPulse.exe**. On the title screen click **Content**, press **C** or use **X** on a gamepad. Use the arrows or D-pad to switch tabs and browse rows. Enter or A activates the highlighted item. Escape or B goes back.
3. Open **Import**. Select **Rain Harbor** from the Kits folder, inspect the details, then choose **Install**. A new kit starts disabled. Choose **Enable** on Installed. Repeat for **Breakwater Courier**, **Tide Vendor** and **Harbor Magistrate**, or keep any stock appearance. To install a new file, use the file browser or put it in the Kits folder and reopen Import.
4. Open **Play** and check the selected names. Choose **Custom Quick** or **Custom Standard**. In the loadout screen use left and right for a kit, up and down for difficulty. Press Enter or A to start. **Chorus** on **Assist** is a useful first run. Movement starts the clock.
5. Follow the active objective, survive the Pulse waves, disrupt the marked Relay and defeat both bosses. Optional contracts unlock alternate exits. Missing one still allows primary extraction. Follow the exit guide into the marked zone and stay for the countdown.

**Quick keys.** Use the movement controls shown in-game. Escape or Start pauses. R or Y retries with the same selection. Press Home or LB while paused or after a result to return to the title. Open the loadout picker with P or R3, then K or Back to edit controls. Custom control changes apply to the session. Save permanent preferences from a stock session. Text, motion, contrast, captions and feedback options remain in Settings. Studio is designed for keyboard and mouse.

**Inspect a selection.** Press I or X, or click the preview, to read full Details. Page with the arrows, D-pad, Page Up and Page Down, the wheel or the on-screen buttons. Escape, B, Enter or A closes Details. Enlarged text shows three rows per page. Opening an enabled file again keeps it enabled. Removal and multi-kit disable show consequences before applying the change.

## Versions and recovery

- To change a kit, keep a copy of the first project, increment its version and export a new file. Import the new revision and enable it. The other version stays installed for replay. Return to Installed and enable the older revision to roll back.
- Two files with the same ID and version must have exactly the same project digest. Rename the project ID for an independent fork. A display-name change alone does not create a new revision.
- A companion pin identifies one exact project. Install required versions locally. Activation follows the pins, even if a companion is disabled on its own. Choose the exact files or remove the pins in a new version. The game never fetches replacements.
- **History** lists recent Custom runs. Select one to replay it. Press Space or Start to pause or resume. Home or Escape, or B on the controller, exits replay. The game checks the actual terminal state and ordered events before reporting verification.
- To uninstall, choose the revision under Installed. Use **Remove** or Delete or Y, review the affected selections and recordings, then confirm. Keep the original file. Removing an exact dependency makes the associated replay unavailable. Reinstall the same bytes to play it again. No substitute version is used.
- The local library stores at most 32 revisions and 50 summaries. Older tapes expire when their combined text exceeds 6 MiB. A summary without a retained tape can no longer be replayed. An interrupted commit leaves the previous verified generation available. If two windows edit the same library, reopen Content before retrying.
- If recovery fails, exit both programs, back up the full application data directory and keep both generations. The Windows game uses `%APPDATA%\ultimate-encounter-test\uss-custom-v1`. The official profile is separately stored at `ultimate-v3` there. Studio drafts live under `%APPDATA%\uss-creator-001`. To start fresh, rename only the backed-up Custom folder while the apps are closed. Never move the official folder into it.
- To roll back the entire SDK, close the apps and launch your previous build from its original folder. No registry installation, file associations, network service or account are required.

## Supported scope

| Content | Operation | Progress and replay |
|---|---|---|
| Original game | Stock Quick, Standard and Daily | Existing 001 rules, history and awards |
| Density experiment | Original opt-in only | 002 remains separate from official 001 history eligibility |
| Custom selection, including cosmetic-only | Quick and Standard on 001 mechanics | Exact local lock. No Daily, awards, official bests or official ghosts |
| Studio test | Chosen seed and mode, Chorus on Assist | Disposable result returned to Studio. No history writes |

This engineering package is unsigned and intended for private Windows x64 review. The score module is omitted. Gameplay effects and captions remain. Music controls have no audio output in this build. Physical controller, independent usability and creative review, distribution rights and frame-budget qualification remain separate gates.
