# 09 — Generic Record Engine

Status: **IMPLEMENTED EXPERIMENTAL VERTICAL SLICE**

## Decision summary

The Generic Record Engine is the single application boundary for runtime records
of metadata-defined entities. It resolves entity, field, table, storage and
record-policy behavior from the final metadata graph, delegates authorization to
the Access Engine and delegates physical persistence to a registered record
store. Core never switches on a business entity name.

The initial executable subset supports scalar-field create, read, update, delete
and bounded list behavior through `GenericRecordService`. Thin `/api/v1` adapters
and the same-origin generic workspace now consume that boundary. The slice is
experimental and not production-approved; advanced queries, relationships and
record lifecycle capabilities remain deferred.

## Canonical record facts

Every materialized dynamic entity table owns these platform system columns:

- `id`: opaque 26-character record identity;
- `created_at` and `updated_at`: timezone-aware lifecycle timestamps;
- `owner_user_id`: nullable canonical owner identity;
- `team_ids`: canonical JSON array of team identities;
- `record_version`: monotonically increasing optimistic-concurrency token.

Owner and team facts are not administrator fields and cannot be written through
ordinary generic field input. `DynamicSchemaManager` creates them for new entity
tables. `ResolvedSchemaMaterializer` safely adds the three record-runtime columns
to existing managed tables; existing rows become unowned, teamless, version 1.
Missing legacy identity/timestamp columns still indicate corruption rather than
being guessed or silently rebuilt.

## Metadata and storage projection

`RecordDefinition` projects one resolved entity at execution time. It accepts
only validated scalar storage descriptors and preserves physical column names
from those descriptors. Unknown fields, system fields and unsupported storage
kinds fail explicitly on write. Read projections omit unsupported or inaccessible
fields rather than inventing computed, relationship, file or composite behavior.

The initial adapter rejects entities that enable soft delete, audit, stream or
runtime record processors because those capabilities do not yet have executable
lower-layer contracts. Import/export flags do not alter ordinary CRUD semantics.

## Access enforcement

`ResolvedAccess` remains the sole authorization authority:

- create checks entity create and every submitted field;
- read checks canonical owner/team facts and projects readable fields;
- update requires read plus edit, checks every submitted field and preserves
  field restrictions;
- delete checks the shared delete constraint;
- list compiles the same normalized Access constraint into SQL before ordering
  and limiting rows.

A denied record read is exposed as not found to avoid confirming an inaccessible
record identity. Create-only access returns identity/version without a record
representation when the caller cannot read the created record.

## Persistence boundary

`RecordStore` is the application-facing persistence contract.
`PostgreSqlRecordStore` is the first adapter. It uses resolved physical storage,
parameterized values, bounded limits and the database dialect for JSON team-array
overlap. This is a PostgreSQL-first implementation, not a multi-database claim.

The list subset currently supports metadata default sorting plus an identity
tie-breaker and a maximum of 100 rows. Arbitrary client filters, pagination
cursors, totals and full-text search remain deferred; future query work must keep
Access predicates ahead of every page/count/aggregate operation.

## Concurrency and transactions

Entities with `record.optimisticConcurrency.enabled=true` require the caller's
expected integer `record_version` on update. The adapter changes values, update
timestamp and version in one conditional SQL statement. A missing or stale token
fails with a conflict and never becomes a last-write-wins update.

Application consumers call `GenericRecordService`; they do not combine metadata,
Access and DBAL privately. Multi-step processors and domain-event transaction
semantics remain deferred until their lower-layer contracts are executable.

## Verified experimental acceptance

The PostgreSQL-backed `generic-record-engine-smoke.php` suite proves:

- safe system-column planning and repair for an existing managed entity table;
- metadata-driven scalar create/read/update/delete/list behavior;
- centralized administrator bypass and default denial;
- owner and team constraints for both record and SQL list paths;
- Access filtering before `LIMIT`;
- field create/read/edit restrictions;
- unknown/system-field rejection;
- optimistic-concurrency conflict behavior.

## Explicitly deferred

- `/api/v1` adapters, response envelopes and frontend consumers;
- relationship link/unlink and composite/file writes;
- arbitrary filters, cursor pagination, totals, search and bulk operations;
- soft delete, processors, domain-event dispatch, audit and stream execution;
- import/export execution and service identities.
