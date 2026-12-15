# Field Type Contract v2

This is the first Gate 1B capability slice. It replaces the architectural equation “field type = DBAL type” with a validated descriptor plus a storage strategy. It does not implement the Generic Record Engine, UI component resolution, formulas, files, or relationship-backed field runtime.

## Descriptor

Every registered field type has a normalized definition containing:

- identity: `name`, `label`, `category`, `description`, `source`, `owner`, and `contractVersion`;
- storage: a semantic `kind`, a strategy key, and physical attributes where applicable;
- typed parameter schemas, including defaults and constraints;
- the complete boolean capability map (`sortable`, `filterable`, text/full-text search, import/export, mass update, audit, personal data, and read-only);
- validated handler references for validation, sanitation, persistence, query, serialization/deserialization, duplication, and lifecycle behavior;
- stable presentation component keys for list, detail, edit, search, and formatting, with optional deterministic JSON-compatible component configuration.
- a versioned query descriptor with supported operators, value shapes,
  composite actual attributes, and validated extension query-handler keys.

Definitions are UI-independent. Gate 2 may resolve presentation keys, but metadata core does not know about Twig templates or client component classes.

Each presentation context accepts its legacy component-key string unchanged. A
context that requires configuration uses `{component, options}` instead, where
`options` is an open-ended JSON-compatible object normalized by key. Lists and
nested objects are supported, but unknown descriptor properties, non-finite
numbers, non-JSON values and excessive nesting fail during registry
construction. Empty options normalize back to the legacy string shape. These
values are inert data: Gate 2 owns component resolution and may later add
component-specific schemas without introducing UI classes into metadata core.

Core and extension definitions use the same contract. `FieldTypeProviderInterface` services are discovered through `fluidweb.field_type_provider`. Providers cannot replace an existing type; duplicate extension names and attempts to replace core types fail during registry construction. A definition records its provider class as its source. Gate 1A's former extension scalar shape (`dbal`, `family`, and `options`) is adapted to v2 for compatibility, but new providers should publish v2 directly.

A future QR field can therefore be an extension descriptor using scalar or generated storage, extension parameters, registered validator/sanitizer keys, and presentation keys without changing Entity Manager, `DynamicSchemaManager`, or core forms. The integration test contains a `qr_code` example; it deliberately does not generate or render QR images.

## Storage strategies and ownership

`FieldStorageStrategyInterface` is registered through `fluidweb.field_storage_strategy`. `DynamicSchemaManager` resolves the type's strategy and delegates create, update, delete, expected-attribute, repair, and destructive-impact behavior. `MetadataManager` remains the operation boundary: it performs version locks and data-loss approval, opens the transaction, dispatches lifecycle events, invokes schema work, and persists metadata.

Implemented now:

- `scalar`: one column with the existing DBAL mapping, dimensions, default, nullability, unique/index behavior, and safe type-widening rules;
- `composite`: multiple deterministically named `<field>_<child>` columns; core `person_name`, `address`, and semantic `money` definitions own stable actual attributes;
- `virtual`: no physical attribute and therefore no false missing-column drift;
- `file_reference`: no physical attribute; it describes references managed by
  a later file/record runtime and never stores binary content in entity columns.

The existing `json` type proves PostgreSQL JSONB column storage through the scalar strategy. Composite child descriptors can generically bind validated field-option paths to physical length, precision, scale, or default dimensions; semantic `money` uses this without a money-specific storage service. Core `address` owns street, city, state, postal-code and country attributes without assuming a business entity or adding geocoding behavior. The contract accepts semantic kinds `relation`, `file`, `computed`, and `generated`; a type must have a compatible registered strategy before it is usable. Core formula/computed/generated types now use the existing virtual strategy and own no writable SQL attributes. File-backed runtime remains deferred.

Layouts reference a composite by its semantic field name. They never persist its
physical child columns as shadow fields. Query/select metadata resolves a child
path such as `office_address.city` through the field type's normalized
`query.attributes`; undeclared children fail validation. Composite rename and
delete remain `MetadataManager` operations, so all owned child columns and
layout references move or roll back together.

Extension field-type providers use the same contract. A tagged provider may
declare `storage.kind=composite`, the registered `composite` strategy, stable
child descriptors, presentation keys and per-child query behavior. The type is
validated, materialized and diagnosed with extension source ownership without
a core type-name switch. Loading executable services from installed extension
packages remains a later extension-lifecycle responsibility.

Newly created/updated fields persist a reserved `_storage` ownership descriptor in `metadata_field.settings`, along with `_fieldTypeSource` and `_fieldTypeContractVersion`. Existing Gate 1A rows without these keys are interpreted using their unchanged scalar definitions. Ownership descriptors let validation preserve the known columns of a removed extension type while reporting it as an orphan. Rebuild never deletes or guesses orphan storage.

Strategy transitions are refused by the general update path because scalar/composite/relation/file transitions can be destructive or ambiguous. Existing safe scalar widening remains supported. A future explicit migration service can add reviewed cross-strategy migrations without making ordinary field edits unsafe. Physical deletion is centrally approval-gated even when the strategy is extension-contributed; composite deletion drops only attributes recorded as owned.

## Compatibility decisions

All Gate 1A scalar machine names and PostgreSQL representations remain unchanged: `varchar`, `text`, `richtext`, `int`, `bigint`, `decimal`, `currency`, `bool`, `date`, `datetime`, `enum`, `multienum`, `url`, `email`, `phone`, and `json`.

In particular, `currency` remains a legacy semantic amount stored as one `NUMERIC(18,2)` column by default. It is not silently converted to amount-plus-code storage. The distinct `money_amount`, `currency_code`, and composite `money` contracts are defined by the [semantic money and foundational catalogue contract](semantic-money-catalogue-v1.md); moving legacy data requires a future explicit migration.

## Handlers and lifecycle

`FieldHandlerRegistry` validates stable handler descriptors contributed through `FieldHandlerProviderInterface` / `fluidweb.field_handler_provider`. Core supplies descriptor keys for required, length, numeric range, enum membership, email, URL, trim, phone validation, and phone normalization behavior. The `phone` type applies trimming before semantic normalization and declares validation separately. Neither descriptor fixes a country, numbering plan, regular expression, or storage format; that instance-aware policy and all runtime invocation belong to later record/query gates.

Typed Symfony events exist for before/after field create, update, and delete. They are dispatched inside the same transaction as metadata and PostgreSQL DDL. A listener failure rolls the coordinated operation back. Events expose immutable operation context; listeners extend the operation but do not receive an alternate unguarded schema path.

## EspoCRM capability benchmark

EspoCRM upstream commit `4c2d735ea5b038245a0a9bf73a3718688b7b0d37` (inspected 2026-09-27) was used as an AGPL reference only; no application code was copied. Its field metadata separates actual/non-actual attributes, declares composite child fields, converters/value factories, validators/sanitizers, link definitions, and presentation behavior. Representative references include its `address`, `personName`, `currency`, `attachmentMultiple`, `link`, `linkMultiple`, `file`, `barcode`, and `base` definitions under `application/Espo/Resources/metadata/fields`, plus the field validation/sanitation and ORM converter infrastructure.

The v2 contract can represent equivalent concepts without CRM assumptions:

| Benchmark concept | FluidWeb representation |
| --- | --- |
| address / person name | composite kind plus typed child attributes and presentation/handler keys |
| amount + currency code | a future composite type; legacy `currency` remains scalar |
| attachment multiple / file | file or relation kind plus persistence, duplication, validation, and presentation handlers |
| link / link multiple | relation kind plus relationship/query/persistence handlers |
| virtual/non-storable | virtual kind with zero physical attributes |
| barcode / QR | scalar or generated kind plus parameters and formatter/component keys |
| validators / sanitizers | typed, validated handler descriptor registry |
| field manager hooks | typed transactional Symfony lifecycle events |
| custom extension field | provider plus optional handler and storage-strategy services |

Runtime file storage and dedicated structured JSON types remain deferred. The
file-reference metadata/storage boundary is defined by the
[File field metadata contract v1](file-field-metadata-contract-v1.md). Handler
execution, formula evaluation, binary file storage, QR rendering, record
CRUD/query behavior, and UI component resolution are also deferred. These gaps
require implementations against the present contracts, not another
field-contract redesign.

## Cross-strategy storage migrations

Ordinary field updates continue to delegate to one storage strategy when the
old and new kinds/strategies match. A change between strategies is never
implemented as an implicit delete plus create. `DynamicSchemaManager` resolves
exactly one `FieldStorageMigrationInterface` from the deterministic
`FieldStorageMigrationRegistry`; no match and multiple matches are both hard
failures before metadata is persisted. Extension handlers use the
`fluidweb.field_storage_migration` Symfony tag, so new reviewed migration pairs
do not require a central type switch.

The first core migration is intentionally narrow: legacy scalar `currency` to
semantic composite `money`. It preserves the amount column through a PostgreSQL
rename/type widening, adds the currency attribute, and requires an explicit
canonical `money.currency.default`. It refuses precision/scale narrowing,
legacy amount defaults, managed or drifted physical indexes, existing target
columns, and required conversion while NULL amounts exist. It does not infer a
currency from locale or instance settings.

`MetadataManager` remains the optimistic-concurrency, lifecycle-event and
transaction boundary. PostgreSQL DDL, existing record data, the persisted
storage descriptor and field metadata therefore commit together; a migration
or later event-listener failure rolls all of them back. Other strategy pairs,
including semantic-money downgrade, remain unsupported until an explicit
handler defines and proves their preservation rules.

## Relationship-backed types

`relation-one`, `relation-many`, and `relation-parent` are Contract v2 definitions with
`storage.kind=relation`. They reuse the `virtual` physical strategy only to
declare that they own no SQL attributes. All are `derivedOnly`: ordinary field
create/update APIs and final source-graph validation reject them. Canonical
relationship topology is their only producer through
`RelationshipMetadataProjector`.

`relation-parent` is the singular typed-reference projection. Unlike the
concrete relation types it exposes a finite normalized `targets` list and
relationship-local discriminator map instead of one `targetEntity`. Its
discriminator/id SQL pair belongs to the canonical relationship descriptor,
not to the projected field or a shadow `metadata_field` row.

Their `filterable` capability now resolves to the bounded relation operators in
the [query/select contract](query-select-contract-v1.md);
`queryExecution=deferred` still records that no executable relationship query
runtime exists. The `related` type is separately
persistable metadata for a read-only virtual target-field projection, but its
query contract delegates to the validated target field through one canonical
relationship hop while execution remains deferred. See
[relationship-metadata-capability.md](relationship-metadata-capability.md).

## Formula/computed/generated types

The core `formula` and `computed` types use `storage.kind=computed`; `generated`
uses `storage.kind=generated`. All use the existing `virtual` strategy, publish
explicit read-only/non-writable capabilities, and own no PostgreSQL attributes.
Their canonical resolved expression and dependency semantics are defined by the
[Formula/computed metadata contract v1](formula-computed-contract-v1.md).
