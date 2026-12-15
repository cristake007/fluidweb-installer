# 04 — Database and Persistence Platform

Status: **DECIDED**

## Decision summary

PostgreSQL is the first authoritative database and the only current production
support target. Database-specific behavior must have explicit ownership so future
portability is possible without pretending it already exists.

See [ADR-004](../decisions/ADR-004-postgresql-first-database-policy.md) and
[ADR-005](../decisions/ADR-005-versioned-platform-schema-migrations.md).

## Persistence categories

### Platform-owned schema

Users, teams, roles, settings, metadata catalogues, extension registry and
materialization ledgers are fixed application structures. Release versions own
their evolution through ordered migrations.

### Metadata-owned dynamic schema

Administrator and extension entity definitions may materialize runtime tables,
columns, indexes and constraints. The resolved metadata graph is their semantic
source of truth. The controlled schema layer owns validation, planning, mutation,
drift detection, repair and destructive approval.

### Record persistence

The future Generic Record Engine owns transactional record reads and writes. It
must consume resolved entity/field/relationship contracts and the Access Engine;
controllers, audit, workflow and integrations must not write around it.

## PostgreSQL-specific boundary

The initial implementation may use PostgreSQL JSONB, transactional DDL, indexes
and introspection where they provide required semantics. Syntax, physical type
names, casts and catalogue interpretation belong in PostgreSQL persistence or
schema services rather than semantic metadata contracts.

The initial schema boundary is `SchemaDialect`. Its PostgreSQL implementation
owns dynamic-column type changes and normalizes native column information for
metadata drift validation. Field metadata continues to express DBAL storage
intent and remains independent of PostgreSQL declaration syntax.

The initial JSON persistence boundary is `JsonValueCodec`. Covered metadata and
settings consumers select JSON columns without PostgreSQL text casts, normalize
encoded or already-decoded driver values through the codec, and bind settings
writes through Doctrine's JSON type. JSON `null` remains distinct from SQL
`NULL`. This is a value-conversion boundary, not a general repository or query
abstraction.

A behavior is not portable merely because Doctrine DBAL can issue its SQL. Each
future database implementation must declare and test the required capability.

## Transaction requirements

- metadata and its physical schema mutation remain coordinated;
- record writes and their synchronous lifecycle effects share an explicit transaction boundary;
- migrations use concurrency protection and fail visibly;
- destructive operations require the existing approval/version contracts;
- retries must not reinterpret a partially applied operation as success.

## Migration split

Release migrations evolve fixed platform schema. Runtime materialization evolves
dynamic entity schema. Neither mechanism may privately take ownership from the
other.

The initial migration implementation preserves existing installations, records a
validated baseline, proves fresh installation and legacy upgrade paths, and
removes incremental legacy DDL from ordinary bootstrap. It uses ordered migration
IDs, SHA-256 content checksums, a PostgreSQL ledger and an advisory lock. Failed
migrations are transactionally rolled back and never entered in the ledger.
Normal HTTP requests do not run migrations.

## Support-level rule

PostgreSQL support is authoritative only to the maturity recorded in
`governance/capabilities.json`. A second database is unsupported until it has:

- a named dialect/capability implementation;
- platform migration coverage;
- dynamic-schema lifecycle coverage;
- record/query/access integration coverage;
- an explicit production support declaration.

## Open questions

- richer migration generation/tooling beyond the current PHP contract;
- broader repository/query boundaries required by the future Generic Record Engine;
- backup/restore compatibility across major PostgreSQL upgrades;
- support policy for PostgreSQL major versions;
- trigger, full-text and generated-column policies.
