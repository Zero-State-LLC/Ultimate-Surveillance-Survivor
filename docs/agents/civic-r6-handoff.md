# Civic Seam R6 engineering handoff

This handoff carries the playable Civic Seam R6 presentation and its required source dependencies into the public source repository. The private Windows candidate and review materials remain in the owner's local workspace. The PR contains no benchmark plate pixels, private review captures, executables or archives.

## What changed

- Shared immutable vehicle geometry and prepared principal actors reduce repeated scene construction.
- Districts, crossings, hardware and character silhouettes received camera-aware refinements. The crossing separates alignment, locking and shutter state.
- Attack warnings retain their source and timing during protection. The report distinguishes origins from deliveries and explains the last Sync result.
- Practice verifies the local command prefix before opening a rehearsal. The player can review the result and return to verified history.
- The rules, accepted commands and storage boundaries remain frozen between R5 and R6.

## Run and verify

Use the locked Godot archives listed in `contracts/build-lock.json`. On a Windows or Linux x86_64 host, choose a fresh output directory outside the repository.

```sh
python -B scripts/validate_plan.py
python -B scripts/check_candidate_001.py
python -B scripts/audit_package.py --repo .
python -B -m unittest discover -s tests
python -B scripts/verify_encounter.py --engine <locked-archive-directory> --out <fresh-output-directory> --jobs 4
```

The Windows export is produced by `scripts/private_desktop.py` from the verified encounter record and locked engine inputs. Run its `--help` for arguments. Use the Civic Seam launcher or start the executable with `-- --civic-seam`.

## Evidence and scope

The tested private runtime was `38a9aa3` with 187 staged inputs. On a Windows checkout with `core.autocrlf=true`, the public handoff stages those same inputs, verified by digest. The source and both exported packs previously matched 205 encounter checks each. The private Windows ZIP has SHA-256 `656101cdb82fbb098efe069817e51f25945ee728d93a155a77815c8584b4de4d`.

A clean byte-preserving checkout also passed all 615 encounter checks. Its 182 differing input hashes were traced to line endings, and its pack SHA-256 was `54c20af76da37de16a012441eb28687f602a6fbe7bd9c11151e0e6398dc46f79`. Use the recorded private build for byte matching. A fresh public-source build requires its own release qualification.

The repository rights audit and plan checks passed locally. The Windows Python suite ran 90 tests with three symlink privilege errors and two skips. The three errors require a host with symlink privileges. Timing included five paired 1080p launches, three paired 1440p launches and two 30-minute soaks. Recorded 1080p misses remain open. The timing runs used offscreen Vulkan and dummy audio.

Independent play, visual scoring, physical controllers, real audio, foreground performance, other devices, asset rights, signing and release decisions remain open. The twelve benchmark images remain quarantined under the repository media register. The private candidate has no public distribution clearance.
