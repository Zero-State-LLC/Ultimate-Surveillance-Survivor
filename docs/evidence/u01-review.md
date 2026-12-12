# U-01 independent reviews

Two separate code review agents inspected the first staged change against `a5039a11fc99bf401afe0d3104e56c22d2a3c47c` and the original WF-01 findings. These are engineering reviews. Human playtests and release review remain open.

## Standards

1. **High.** The original recursive staging operation followed links and admitted untracked resources under `game`. Asset provenance and A17 require controlled input.
2. **Medium.** The asset policy requires a verified Python pin. A version range and a recorded interpreter version did not identify the toolchain.
3. **Medium.** A timeout raised before the run receipt was written. Preserve evidence of process failures and hangs as required by the runbook.

The reviewer also suggested using one diagnostic policy for both output streams and verifying the actual content of all four historical traces.

## Spec

1. **High.** WF-01 required both shutdown paths and combined output inspection. Synthetic Enter and Escape alone missed the original forced-exit defect.
2. **Medium.** U-01 requires preservation of historical fixture digests. Checking four filenames would accept truncated traces.

The first reviewer reported three documented violations and two judgment calls, including uncontrolled export inputs. The second reported two findings, led by shutdown coverage.

## Recheck

Both independent reviewers found their original implementation concerns addressed on 12 December 2026. The integration owner separately reproduced the updated pack, compared the three independent builds and verified the replay and complete legacy traces against the original digests. See [the run guide](../u01-oracle-and-shell.md) and the [private redacted evidence](u01.zip), SHA-256 `ef7fa4447ca49cb77672043c95c84167af756f5f090fd5d7eccf38ed099804bd`.

Fourteen admission and evidence tests passed. This Windows sandbox denied creation of real junction and hard-link fixtures, so two tests skipped. Simulated metadata and the actual stray scene test passed. The old Windows pack and executable repeated their forced-exit audio leak. The separate Ultimate shell passed all five shutdown probes. A real graceful standalone close still requires a desktop session. No Linux qualification or gameplay approval is implied.
