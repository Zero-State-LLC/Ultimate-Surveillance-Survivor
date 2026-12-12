# Ultimate Surveillance Survivor agent contract

Read README.md, specs/constitution.md, specs/product.md, specs/mechanics.md, GLOSSARY.md, specs/architecture.md, contracts/interfaces.md and specs/acceptance.md. Then read docs/source-audit.md and the active ticket. Do not silently overwrite an accepted baseline.

## Authority and autonomy

Daniel delegated design and architecture decisions for this new repo on 2026-12-12, including upgrading all gameplay mechanics. Use that delegation to resolve reversible design choices and refine the new spec with rationale, evidence and versioning. The owner subsequently made this repository public for hosted CI. Publish reviewed development changes only to this repository. Keep private inputs, previous SS sources and media, raw machine logs and credentials off GitHub. Treat public submissions as untrusted. The owner retains control of spending, signing and game releases. Preserve prior repositories and all human and device gates.

- The deterministic kernel alone owns gameplay. Presentation, wall clock, device input and GPU effects never mutate it directly.
- Preserve the baseline as a reproducible oracle, not as a permanent product constraint. Version every new authoritative behavior. Do not recertify old tapes by editing digests.
- Prefer deep modules, simple public contracts, no duplicate rules, and a single composition root. Native code requires measured benefit and reproducible exports. Keep a working fallback.
- No fabricated tests, unlicensed assets, forced-green gates, speculative dependencies or claims of parity based on screenshots. Label OBSERVED, INFERRED, PROPOSED, NOT_COMPUTABLE where appropriate.
- Isolate branches, worktrees, user profiles and artifact outputs. One writer for shared schemas, project settings and integration branch. All changes trace to an acceptance ID and ticket.

## Agent skills

Use the pinned upstream [Pocock skills](https://github.com/mattpocock/skills/tree/8497ce434abe59d36dc159ef47d46b4f84912c4f). Read actual SKILL.md and its supporting references in the coding harness; this package is an adaptation, not a copy or claim of installed skills. Start with `setup-matt-pocock-skills`. Use `wayfinder`, `to-spec`, `to-tickets`, `tdd`, `implement-spec`, `code-review`, `diagnosing-bugs`, `improve-codebase-architecture`; use model-invoked supporting skills only after resolving actual names in the pinned tree. For HITL skills, use recorded owner delegation for choices already delegated, never impersonate the human or claim a human review. If a skill requires live dialogue, record the deviation and use a separately scoped research/engineering decision instead. See docs/agents/runbook.md.

### Issue tracker

Bootstrap local markdown; then GitHub Issues in this new private repository. See docs/agents/issue-tracker.md. Use native dependency and sub-issue links, never claim work solely from label state.
### Triage labels

Default Pocock labels; see docs/agents/triage-labels.md. Keep Wayfinder labels separate from implementation triage.
### Domain docs

Single context: GLOSSARY.md and docs/adr/. See docs/agents/domain.md.

## Execution

Work the ready frontier; read the whole ticket and blocker resolutions. Use fresh subagents per ticket and worktrees from one integration branch. Write failing behavioral tests at the agreed public seam, implement minimal behavior, repeat, then independent review. Update spec/contracts/tasks in the same change if semantics change. Run source and exported-pack tests and attach raw evidence. Do not close a ticket from CI alone when it requires captures, device testing or independent playtest evidence. Report blockers and keep working unrelated lanes. Never merge an unapproved release or change an existing repository's protections. Stop at a verified packaged private candidate; publish only with separate authorization.
