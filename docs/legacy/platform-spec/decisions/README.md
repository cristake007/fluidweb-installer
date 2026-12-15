# FluidWeb Architecture Decisions

Architecture decisions record **why** FluidWeb chose a direction.

They are not implementation tickets.

## When to create a decision record

Create one when a choice:

- affects multiple subsystems;
- establishes a long-lived platform boundary;
- removes a realistic alternative;
- creates compatibility obligations;
- would be expensive or dangerous to reverse later.

Small implementation details do not need a decision record.

## Decision format

```markdown
# ADR-XXX — Short decision title

Status: Proposed | Accepted | Superseded | Rejected

## Context

Explain the problem in plain English.

## Options considered

### Option A

What it means.

Advantages:
- ...

Disadvantages:
- ...

### Option B

What it means.

Advantages:
- ...

Disadvantages:
- ...

## Decision

What FluidWeb chooses.

## Why

Why this option was selected.

## Consequences

What becomes easier, harder, required or impossible because of this decision.

## Revisit conditions

What new evidence would justify reopening this decision.

## References

Relevant official documentation, standards, source evidence or experiments.
```

## Principle

An architecture decision should be understandable later without relying on memory of the conversation in which it was made.

## Accepted decisions

- [ADR-001 — Container-Only Production Deployment](ADR-001-container-only-deployment.md)
- [ADR-002 — Docker Compose Single-Server Baseline](ADR-002-docker-compose-single-server.md)
- [ADR-003 — Symfony Backend Runtime](ADR-003-symfony-backend-runtime.md)
- [ADR-004 — PostgreSQL-First Database Policy](ADR-004-postgresql-first-database-policy.md)
- [ADR-005 — Versioned Platform Schema Migrations](ADR-005-versioned-platform-schema-migrations.md)
- [ADR-006 — Versioned JSON API and Replaceable Frontend Boundary](ADR-006-api-frontend-boundaries.md)
- [ADR-007 — Authoritative RBAC, Team and Ownership Access Engine](ADR-007-authoritative-access-engine.md)
