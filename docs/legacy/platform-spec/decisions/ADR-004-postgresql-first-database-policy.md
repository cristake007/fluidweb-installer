# ADR-004 — PostgreSQL-First Database Policy

Status: **Accepted; initial persistence boundaries provided by Issues #53 and #55 / PRs #54 and #56**

## Context

The current implementation and production installer use PostgreSQL. The metadata
schema engine also contains PostgreSQL-specific DDL, JSONB, timestamp types,
casts and introspection rules.

Supporting several database systems immediately would multiply the most difficult
test matrix before FluidWeb has a usable Generic Record Engine. Declaring the
current code portable would be inaccurate, while declaring PostgreSQL details to
be universal platform semantics would make future portability unnecessarily hard.

## Options considered

### Option A — Require multiple production databases now

Advantages:

- broad deployment choice from the first release.

Disadvantages:

- requires dialect implementations and integration matrices immediately;
- slows delivery of record, access and UI capabilities;
- risks lowest-common-denominator schema semantics.

### Option B — Make PostgreSQL a permanent unrestricted assumption

Advantages:

- simplest implementation and test matrix.

Disadvantages:

- database-specific behavior can leak through every platform contract;
- adding another database later becomes an application-wide rewrite.

### Option C — PostgreSQL first, with explicit persistence boundaries

Advantages:

- truthful support policy and focused testing;
- preserves PostgreSQL capabilities where they are valuable;
- keeps future dialect work localized and measurable.

Disadvantages:

- another database is not automatically supported;
- boundaries must be designed and enforced before more SQL spreads.

## Decision

PostgreSQL is FluidWeb's authoritative initial database and the only database
currently supported for production.

Semantic metadata contracts must not expose incidental PostgreSQL syntax as
portable business meaning. Database-specific DDL, type mapping, introspection and
query behavior must live behind explicit persistence/schema capability boundaries.

FluidWeb does not claim multi-database support until a second database has a named
support level and passes the required integration suite.

## Why

This keeps the current working foundation and narrows the delivery target without
turning existing PostgreSQL coupling into a permanent unbounded dependency.

## Consequences

- PostgreSQL remains the canonical CI and production database;
- raw PostgreSQL expressions outside persistence/schema adapters are debt;
- capability checks must reject unsupported database behavior explicitly;
- portable DBAL types may be used where semantics truly match;
- a future second database requires its own dialect, migrations and integration tests;
- business-level metadata must remain stable across dialect implementations where support is claimed.

## Initial schema and JSON boundaries

Dynamic-field physical type changes and native column introspection now consume
the `SchemaDialect` contract. `PostgreSqlSchemaDialect` owns PostgreSQL type
declarations, `ALTER COLUMN ... USING` behavior and interpretation of
`information_schema.columns`.

The semantic Field Type Registry continues to describe DBAL storage intent and
does not expose PostgreSQL declarations. This is a localization boundary, not a
multi-database claim: PostgreSQL remains the only implementation and the only
supported production database.

Metadata, layout, relationship and settings persistence now read JSON columns
without PostgreSQL `::text` expressions. `JsonValueCodec` normalizes both encoded
driver values and already-decoded PHP values. Settings writes use Doctrine's JSON
parameter type and preserve the distinction between JSON `null` and SQL `NULL`.

This JSON boundary removes incidental query casts from the covered consumers. It
does not create a generic query abstraction, change metadata semantics or claim
support for another database.

## Revisit conditions

Reconsider when a funded product requirement names a second database and its
required support level, or when deployment evidence shows PostgreSQL prevents a
necessary adoption scenario.

## References

- `compose.yaml`
- `app/src/Platform/PlatformBootstrapper.php`
- `app/src/Platform/Metadata/ScalarColumnStorageStrategy.php`
- `app/src/Platform/Metadata/MetadataValidator.php`
- `app/src/Platform/Database/JsonValueCodec.php`
