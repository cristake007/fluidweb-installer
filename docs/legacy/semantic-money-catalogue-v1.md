# Semantic money and foundational catalogue contract v1

This Gate 1B contract adds semantic money metadata and a bounded scalar catalogue without adding record CRUD, conversion execution, formatting, or UI behavior. Resolved metadata remains the semantic source of truth.

## Compatibility and type identities

`currency` is the unchanged Gate 1A scalar numeric amount. It remains one `NUMERIC(precision, scale)` column and carries no currency code. Existing metadata and data are not reinterpreted or migrated.

The distinct semantic types are `money_amount` (a fixed-precision scalar amount without a code), `currency_code` (an uppercase three-letter scalar code), and `money` (a composite amount and code).

Database-owned `money` definitions persist reserved metadata in `metadata_field.settings.money`. Resolution removes that reserved copy and exposes one canonical descriptor at `entities[].fields[].money`. File and extension sources use that same resolved location. Declaring both locations, or declaring money metadata on another type, is rejected.

## Canonical `field.money` descriptor

The descriptor has `contractVersion: 1` and contains:

- `amount.precision` (1–30) and `amount.scale` (0–12, not greater than precision);
- optional `amount.min` and `amount.max` canonical decimal strings;
- `currency.allowed`, a sorted, duplicate-free list of uppercase three-letter codes; an empty list means syntactically valid codes are unrestricted;
- optional `currency.default`, which must belong to a non-empty allow-list;
- optional `conversion.provider`, `conversion.targets`, and `conversion.derived` intent.

Unknown properties fail. Semantic decimal inputs are strings or integers in plain decimal notation; floats and exponent notation are rejected. Bounds are canonicalized without binary floating point, checked against precision/scale, and compared as decimal strings.

Conversion providers are metadata-only definitions contributed through `MoneyConversionProviderInterface`. References must resolve in the registry. Provider definitions expose identity, description, and capability names only; resolved conversion metadata always declares `execution: deferred`. Administrator metadata cannot supply adapter classes, PHP, JavaScript, SQL, network behavior, or rate data.

`conversion.targets` plus `conversion.derived` records the intent to expose converted values later. Formula-backed converted values remain deferred because Formula contract v1 cannot address composite actual attributes. This contract adds no money expression language or evaluator.

## Storage and lifecycle

`money` reuses the generic composite strategy:

| Actual attribute | Physical representation | Required behavior |
| --- | --- | --- |
| `amount` | `<field>_amount NUMERIC(precision, scale)` | inherits field requiredness |
| `currency` | `<field>_currency VARCHAR(3)` | inherits field requiredness; optional configured default |

Composite child definitions may bind physical `length`, `precision`, `scale`, or `default` dimensions to validated field-option paths. This generic capability is available to extension composite types and leaves `person_name` unchanged. Persisted child descriptors must agree with declared names, DBAL types, and dimensions.

Same-type dimension widening follows existing safe-update rules. Narrowing requires explicit unsafe-conversion approval. Cross-strategy changes remain refused. Create, rename, delete, validation, materialization, rebuild, and drift detection continue through `MetadataManager` and the registered composite strategy.

## Query/select semantics

Whole-money sorting is disabled because ordering values in different currencies is ambiguous. Whole-money empty/not-empty filtering remains available.

- `<field>.amount` supports equality, membership, empty, ordered numeric filtering, and attribute sorting.
- `<field>.currency` supports equality, membership, empty filtering, and attribute sorting.

The Query/select descriptor now records `sortable` per composite actual attribute. SQL query execution remains deferred.

## Foundational scalar catalogue

- `float` uses PostgreSQL `DOUBLE PRECISION` and ordered numeric query operators.
- `percentage` stores percentage points as fixed decimal values: `125` means 125%. Values are not clamped to 0–100; optional bounds are decimal-string metadata.
- `enum-int` stores typed integer choices and defaults.
- `enum-float` stores typed floating choices and defaults.
- `time` stores a time of day and uses canonical `HH:MM:SS` defaults plus ordered query operators.

Typed list-item schemas are generic Field Type Contract metadata. Existing `enum` and `multienum` string semantics are unchanged.

No value object, record validation execution, exchange-rate acquisition/storage, conversion, formula evaluation, SQL query execution, locale formatter, or money widget is implemented here.
