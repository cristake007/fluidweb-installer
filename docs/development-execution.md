# FluidWeb development execution model

**Status: target workflow for the fresh repository.** AGENTS.md, Task Contract templates, roadmap/gates, CI and executable harness must be initialized and validated before feature implementation. The initial gate is [Foundation Stage 0](foundation-plan.md). Use dev as the integration branch; main remains the release baseline. Do not claim existing capabilities from FluidWeb-old.

This document is the human/repository workflow reference. Permanent engineering rules live in `AGENTS.md`; current implementation instructions live in the active PR Task Contract. Codex does not need to read this file for every feature task unless the Task Contract references it or the task changes development/CI governance.

## Sources of truth

Use each source for one job:

1. `AGENTS.md` / nearest `AGENTS.md` — permanent engineering rules.
2. `ROADMAP.md` — gate architecture and acceptance criteria.
3. GitHub Issue — why a concrete slice exists, dependency position and acceptance target.
4. PR **Task Contract** — executable instructions for the current slice.
5. Code/tests/architecture docs — implementation evidence.

The normal handoff remains short after planner/pre-flight has produced a valid Task Contract:

```text
Work on PR #<number> in cristake007/FluidWeb. Follow the Task Contract. Do not merge.
```

## Progressive disclosure

Do not preload repository context unnecessarily.

### Always read

- root `AGENTS.md`;
- nearest applicable `AGENTS.md`;
- active PR Task Contract.

### Read when referenced or required by evidence

- linked issue;
- architecture docs named by the Task Contract;
- other source/tests/docs reached through direct dependencies, failing tests or an architecture contradiction.

Do not read unrelated docs or recursively inspect subsystems "for completeness". The discovery budget in `AGENTS.md` applies.

## One active implementation slice

Default: one implementation slice at a time.

The workflow is:

```text
Product request
  -> planner/pre-flight against capability registry
  -> validated dependency-bounded Task Contract
  -> Gate / milestone
  -> dependency-bounded Issue
  -> issue branch
  -> Draft PR with Task Contract
  -> Codex implementation + tests
  -> commit/push + Final Report
  -> exact-SHA CI
  -> independent source/architecture review
  -> corrections on the same PR if required
  -> merge
  -> close issue
  -> choose the next slice
```

Parallel work is allowed only when deliberately chosen and dependency-independent.

## Issue readiness

Before implementation, the issue/Task Contract together must make clear:

- parent gate and dependencies;
- goal and why it belongs now;
- in scope / explicitly out of scope;
- slice-specific architecture invariants;
- acceptance criteria;
- verification expectations;
- allowed roadmap impact.

If a required dependency is unresolved, report the blocker rather than coding around it.

## Pull Request Task Contract

Create the branch and Draft PR before Codex implementation when practical.

The Task Contract should contain only task-specific information:

- goal / why now;
- required scope;
- slice-specific architecture decisions/invariants;
- explicit out-of-scope items;
- exit criteria;
- regression/verification requirements;
- allowed roadmap impact.

Do not repeat pages of permanent rules already present in `AGENTS.md`.

## Scope guard

Every discovery is classified as:

- **BLOCKER** — required for the current PR to be correct/safe/testable; resolve and document it.
- **RELATED / NON-BLOCKING** — real follow-up; capture but do not implement now.
- **IDEA / IMPROVEMENT** — optional future work; park it.

A nearby problem does not become in-scope merely because it is easy to fix.

## Verification and Final Report

Tests are evidence, not architecture approval. Before handoff, Codex reports:

1. starting base branch HEAD and working branch;
2. final branch SHA and push state;
3. changed files;
4. final semantic/source-of-truth model;
5. acceptance criteria demonstrated;
6. tests/validation actually run;
7. DDL/data/runtime effects;
8. compatibility/migration impact;
9. roadmap/docs changes with evidence;
10. remaining gaps/follow-ups;
11. exact GitHub Actions/check state for the final HEAD.

Never report CI as green without inspecting the actual final-SHA result.

## Review and merge

A Codex Final Report is not acceptance.

Independent review checks the exact PR diff, architecture/source-of-truth model, regression coverage and exact-SHA CI. Required corrections stay on the same PR when they are part of the existing Task Contract. Non-blocking discoveries remain parked.

Merge only after required checks and independent review are satisfactory. A child issue never closes its parent gate automatically.

## Roadmap reconciliation

Before creating work from a long-lived roadmap section, compare it to the current integration branch and classify relevant criteria as:

- `DONE — evidenced`
- `PARTIAL`
- `OPEN`
- `SUPERSEDED` by an approved architecture.

`ROADMAP.md` is not the work queue, and checkboxes must not be changed without implementation evidence.

## CI lifecycle

CI remains regression evidence after a capability is completed. Narrow expensive triggers when safe; do not remove coverage merely because a gate is closed. Caches are performance aids only and must never become correctness requirements.

## Process-only maintenance

Deliberate repository/process documentation maintenance may be performed outside a product implementation slice when it changes no product/runtime behavior. Keep such changes small and reviewable. Product implementation work still follows the issue/branch/PR workflow above.


## Harness pre-flight

Before implementation, the planner must reconcile the request with `governance/capabilities.json` and produce the machine-readable contract embedded in the PR body. Harness CI rejects undeclared risk and unavailable/non-authoritative required capabilities.

Architecture rules are enforced by `tools/harness/architecture_guard.py`. Existing violations are explicitly recorded in `governance/architecture-baseline.json` and may only ratchet downward unless an intentional exception is approved.

See `docs/engineering-harness.md` for the complete control model.
