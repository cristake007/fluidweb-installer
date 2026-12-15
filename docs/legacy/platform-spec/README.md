# FluidWeb Platform Specification

## Purpose

This directory is a fresh platform-design workspace.

It does **not** inherit the current FluidWeb roadmap as truth. Existing FluidWeb code, documentation and roadmap items may be reused later, but only after the target platform has been understood and deliberately specified.

EspoCRM is a major reference implementation because it exposes many mature business-platform concepts. It is not the specification and it is not automatically the preferred design.

## Authority

Use this order when sources disagree:

1. Product-owner decisions recorded in this specification.
2. Accepted architecture decisions in `decisions/`.
3. Accepted section specifications in `sections/`.
4. External references such as EspoCRM documentation and source.
5. Existing FluidWeb implementation and legacy roadmap.

The existing implementation is evidence of work already done, not a constraint on the new design.

## Working method

Every substantial topic is handled in small steps:

1. **Discover** — inventory the concept using official documentation and source where needed.
2. **Explain** — describe the concept in plain English, including why it exists.
3. **Options** — identify realistic design choices for FluidWeb.
4. **Consequences** — explain what each choice enables, restricts or makes harder.
5. **Decide** — the product owner accepts, rejects, modifies or defers the choice.
6. **Record** — update the relevant specification and, where architectural, create a decision record.
7. **Implement later** — coding tasks are created only after the relevant design is accepted.

Do not turn an unfamiliar technical term into a requirement merely because another product uses it.

## Status vocabulary

- **UNREVIEWED** — inventoried but not yet discussed.
- **EXPLAINED** — concept has been explained, but no decision is recorded.
- **DECIDED** — accepted FluidWeb requirement/design.
- **DEFERRED** — understood, intentionally postponed.
- **REJECTED** — understood and intentionally excluded.
- **OPEN QUESTION** — more evidence or discussion is required.

## Reference baseline

Primary reference:

- EspoCRM documentation: https://docs.espocrm.com/
- EspoCRM source: https://github.com/espocrm/espocrm

Additional products and standards may be studied when a section requires them.

## Accepted direction and remaining discovery

The architecture reset does not imply a full rewrite. Existing code is classified
explicitly before it is retained, refactored or removed. The current reconciliation
is recorded in [CURRENT-STATE-REUSE.md](CURRENT-STATE-REUSE.md).

- FluidWeb must support Docker/containerized deployment.
- Symfony remains the backend application framework.
- PostgreSQL is the authoritative initial database and the only database currently supported in production.
- Persistence boundaries must make database-specific behavior explicit; future support for another database is a deliberate capability, not a present claim.
- Platform-owned schema changes use versioned migrations. Runtime metadata materialization remains a separate controlled schema capability.
- The platform specification must be detailed and separated by subsystem.
- Major choices must be explained in plain English before they are accepted.
- The specification must inventory platform concerns broadly enough that important capabilities such as API/service users are not lost inside generic labels such as "automation" or "API".

The generic HTTP boundary is versioned, resource-oriented JSON over Symfony
application services. Server-rendered setup/administration remains reusable, and
the future generic record workspace is a replaceable metadata/API consumer. Its
client framework and physical deployment remain intentionally deferred.

Authorization uses one default-deny Access Engine with direct and team roles,
owner/team record constraints and field restrictions. Symfony and frontend
visibility delegate to that server-side authority; implementation evidence is
still pending.

## Documents

- [INDEX.md](INDEX.md) — complete platform-area inventory.
- [CURRENT-STATE-REUSE.md](CURRENT-STATE-REUSE.md) — evidence-based keep/refactor/drop classification and next implementation order.
- [ESPOCRM-REFERENCE-MAP.md](ESPOCRM-REFERENCE-MAP.md) — mapping from EspoCRM documentation concepts to our investigation areas.
- [sections/01-infrastructure-runtime.md](sections/01-infrastructure-runtime.md) — first section under active discussion.
- [sections/02-application-runtime-framework.md](sections/02-application-runtime-framework.md) — accepted Symfony runtime boundary.
- [sections/04-database-persistence.md](sections/04-database-persistence.md) — accepted PostgreSQL-first persistence boundary.
- [sections/14-authorization-access.md](sections/14-authorization-access.md) — decided Access Engine semantics awaiting implementation.
- [sections/15-api-architecture.md](sections/15-api-architecture.md) — accepted versioned JSON/application-service boundary.
- [sections/25-frontend-architecture.md](sections/25-frontend-architecture.md) — accepted replaceable frontend-consumer boundary.
- [decisions/ADR-006-api-frontend-boundaries.md](decisions/ADR-006-api-frontend-boundaries.md) — API/frontend dependency decision.
- [decisions/ADR-007-authoritative-access-engine.md](decisions/ADR-007-authoritative-access-engine.md) — authoritative authorization semantics.
- [decisions/README.md](decisions/README.md) — architecture-decision format.

## Rule for implementation

No new implementation slice should treat an **UNREVIEWED** or **OPEN QUESTION** item as settled architecture unless the task is explicitly exploratory.
