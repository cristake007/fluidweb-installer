# FluidWeb Engineering Harness

**Status: target design only for the new repository.** No harness scripts, governance files or CI exist yet. Paths and commands below are proposed conventions to validate during Foundation Stage 0, not runnable evidence. Start with zero inherited architecture debt and zero known dependency advisories; do not copy old exceptions or capability claims.

The harness turns repository engineering rules into executable constraints around coding agents. It does not replace `AGENTS.md`; it makes important parts of the contract machine-checkable.

## Control flow

Product request -> Planner -> validated Task Contract -> Implementer -> architecture/tests/CI -> independent reviewer -> exact-SHA merge decision.

The implementation agent is never the authority that decides whether its own work is valid.

## Components

### Capability registry

`governance/capabilities.json` records what the platform actually has, its maturity, and whether it is authoritative. A planner must check this before implementation. A consumer may not privately invent a blocked or provisional lower-layer capability.

`production_approved` is deliberately separate from feature existence. It may be true only for an available, production-maturity, authoritative capability.

### Task Contract

Every implementation PR contains a human-readable contract plus a JSON contract between the marker comments in the PR template. `tools/harness/validate_task_contract.py` checks:

- required fields;
- capability dependencies and maturity;
- authoritative dependency requirements;
- every changed file is covered by a repository-relative `scope.include` path pattern;
- no changed file matches a `scope.exclude` path pattern;
- acceptance evidence uses a verifiable `path:`, `command:`, `check:`, or `review:` type;
- risk declarations inferred from changed files.

The machine block is execution metadata, not a substitute for the readable PR explanation.

### Architecture ratchet

`governance/architecture-rules.json` contains machine-enforced patterns.

`governance/architecture-baseline.json` contains only debt that already existed at the baseline commit. CI permits a count to decrease. It rejects:

- a new violating path;
- an increase in an existing path;
- a new violation when no baseline exists.

Do not raise the baseline to make a feature pass. A baseline increase is an architecture exception and requires an explicitly amended Task Contract plus independent review.

Initial rules should cover manager ownership, controller persistence, runtime boundaries, immutable release references and fail-closed security behavior. Derive concrete patterns from the new architecture and test the rules themselves.

### Test discovery

Use Maven's native test discovery for Java unit and integration tests under `backend/src/test/java`, with exact Surefire/Failsafe conventions and versions to be validated in Stage 0. Adding a conventional test must not require editing a CI list. No smoke harness exists yet.

### Agent roles

Reusable role prompts live in `governance/prompts/`:

- `planner.md` creates the dependency/risk contract and never implements;
- `implementer.md` executes only a validated contract;
- `reviewer.md` challenges the exact diff independently and never fixes while reviewing.

A separate model/session should perform review. The repository can enforce contracts and CI, but it cannot prove that two AI calls are cognitively independent.

## Local/pre-flight commands

Run:

    python3 tools/harness/validate_governance.py
    python3 -m unittest discover -s tools/harness/tests -p 'test_*.py'
    python3 tools/harness/architecture_guard.py

For a local PR body:

    python3 tools/harness/validate_task_contract.py --body-file /path/to/pr-body.md --base origin/main

Application smoke tests run after the Docker development stack is up:

    mvn -f backend/pom.xml verify

The command is a target convention, executed inside the approved Development/CI environment after its Maven workspace and integration test configuration exist. No host Maven prerequisite.

## Repository settings still required

Repository files cannot themselves guarantee GitHub branch protection. Configure the `main` ruleset to:

- require pull requests;
- prevent direct pushes;
- require the Harness CI check;
- require relevant application/installer checks;
- dismiss or invalidate approval when the head changes;
- require independent review when a second reviewer identity is available;
- block force pushes and branch deletion.

Repository rulesets and required checks must be verified explicitly after CI is configured; this document does not claim that protection is already enabled.

## Adding a new architecture rule

Add the rule to `architecture-rules.json`. If the rule finds existing debt, inspect every match and record only the confirmed pre-existing counts in `architecture-baseline.json`.

A new rule should start at zero whenever possible. Baselines are debt records, not allow-lists for preferred architecture.

## Definition of done for agent work

An implementation is not done because Codex says it is done. It is eligible for review only when:

- the Task Contract validates;
- no architecture baseline increased;
- acceptance evidence exists;
- relevant tests pass;
- exact-HEAD GitHub checks were inspected;
- independent review has assessed the exact diff.
