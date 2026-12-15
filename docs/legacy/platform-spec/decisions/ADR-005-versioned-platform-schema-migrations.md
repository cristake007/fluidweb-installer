# ADR-005 — Versioned Platform Schema Migrations

Status: **Accepted; initial implementation provided by Issue #51 / PR #52**

## Context

FluidWeb owns two different kinds of schema change:

1. fixed platform tables for users, roles, settings, metadata and extensions;
2. runtime tables and columns materialized from administrator or extension metadata.

The current `PlatformBootstrapper` combines fresh installation with incremental
platform upgrades through repeated `CREATE IF NOT EXISTS`, `ALTER` and `DROP`
statements. This does not provide an ordered, auditable history or a precise
upgrade state.

Dynamic entity materialization cannot be replaced by static release migrations,
because administrators create and change those definitions at runtime.

## Options considered

### Option A — Keep one idempotent bootstrap script for everything

Advantages:

- simple fresh installation path.

Disadvantages:

- no explicit upgrade order or applied-version history;
- destructive legacy cleanup remains mixed with normal startup;
- rollback and compatibility reasoning becomes increasingly difficult.

### Option B — Use release migrations for every dynamic metadata change

Advantages:

- one migration mechanism in name.

Disadvantages:

- cannot represent administrator-authored runtime schema safely;
- makes instance metadata changes dependent on application releases.

### Option C — Separate platform migrations from dynamic materialization

Advantages:

- each schema owner has an explicit lifecycle;
- platform upgrades are ordered and auditable;
- dynamic changes retain destructive safety, drift detection and optimistic concurrency.

Disadvantages:

- two coordinated schema mechanisms must be documented and tested.

## Decision

Fixed platform-owned schema uses ordered, versioned migrations with an applied
migration ledger.

Metadata-owned dynamic schema continues through the controlled Metadata Manager,
materialization ledger, validation/rebuild and destructive-safety contracts.
Dynamic entity or field changes must not be encoded as release migrations.

Fresh installation may invoke the same migration runner from an empty database.
Normal HTTP requests must not own platform migration execution. Container startup
may run an explicit, failure-visible upgrade command only after its operational
and concurrency contract is defined.

## Why

Platform releases and administrator-authored schema have different owners and
timelines. Separating them produces truthful upgrade history without weakening
runtime metadata safety.

## Consequences

- `PlatformBootstrapper::statements()` is a migration target, not the long-term upgrade authority;
- legacy installations need a baseline migration path that preserves identifiers and data;
- installer/upgrade workflows must fail visibly when a platform migration fails;
- migration execution requires concurrency protection;
- schema validation continues to compare dynamic metadata with physical storage;
- rollback policy is specified per migration and must not imply unsafe automatic data restoration.

## Initial implementation

The first implementation uses a small FluidWeb-owned migration contract on top
of Doctrine DBAL rather than adding another dependency. Migrations have ordered,
stable identifiers and content checksums. PostgreSQL stores the applied ledger in
`platform_migration` and serializes runners with a database advisory lock.

Each migration runs in its own PostgreSQL transaction and is recorded only after
its postcondition validation succeeds. Unknown ledger entries and checksum drift
fail explicitly. The same ordered migrations handle empty databases and validated
pre-ledger installations; an incompatible partial schema is not silently marked
as migrated.

The console command `fluidweb:platform:migrate` is the execution authority. The
old `fluidweb:platform:bootstrap` name remains only as a compatibility alias.
The HTTP setup controller no longer creates or upgrades schema.

## Revisit conditions

Reconsider only if a versioned migration mechanism cannot support the official
container upgrade model or if a stronger immutable-schema deployment model is adopted.

## References

- `app/src/Platform/PlatformBootstrapper.php`
- `app/src/Platform/Metadata/MetadataManager.php`
- `app/src/Platform/Metadata/ResolvedSchemaMaterializer.php`
- `governance/architecture-rules.json`
