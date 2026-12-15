# Formula/computed metadata contract v1

Formula metadata is a representation and validation contract. It does not execute expressions during record reads or writes, emit SQL, or provide a Workflow/UI evaluator.

## Canonical resolved shape

The resolved entity field is the semantic source of truth. A `formula`, `computed`, or `generated` field carries one `formula` object directly on the field:

```json
{
  "contractVersion": 1,
  "execution": "deferred",
  "returnType": "decimal",
  "expression": {
    "kind": "call",
    "function": "core.add",
    "arguments": [
      {"kind": "field", "field": "quantity"},
      {"kind": "field", "field": "unit_price"}
    ]
  },
  "dependencies": {
    "fields": ["quantity", "unit_price"],
    "functions": ["core.add"]
  }
}
```

Database-owned fields persist the administrator input in `metadata_field.settings.formula`; `DatabaseMetadataSource` lifts it to `field.formula`, and the resolver removes the storage detail. Dependencies and `execution` are derived rather than independent inputs. Object property order and dependency ordering are canonical, so resolved metadata round-trips deterministically through JSON.

## Expression and type model

Version 1 deliberately has three expression nodes:

- `literal`: a typed JSON-safe value. Types are `null`, `boolean`, `integer`, `decimal`, `string`, `date`, `datetime`, and `json`. Decimal values use canonical decimal strings rather than floating-point JSON numbers.
- `field`: a direct same-entity field machine name. Relationship traversal and composite child paths are not accepted.
- `call`: a stable formula function key plus an ordered list of child expressions.

Expressions are bounded to 32 levels and 256 nodes. Unknown node kinds/properties, malformed literals, self references, missing fields/functions, arity errors, incompatible argument types, and an expression type incompatible with the declared `returnType` fail resolution with a metadata path. Integer expressions may widen to decimal both for function arguments and declared return types; no other implicit conversion exists.

The v1 core catalogue is intentionally small: `core.add`, `core.concat`, `core.lower`, and `core.not`. It proves numeric, string, boolean, fixed-arity, and variadic signatures without anticipating a business-specific function library.

## Declarative function registry

`FormulaFunctionRegistry` publishes stable keys, labels, ordered argument names/accepted types, variadic/minimum constraints, return types, and provider sources through `capabilities.formula.functions`. Extensions can contribute the same descriptors through `FormulaFunctionProviderInterface` and the `fluidweb.formula_function_provider` service tag.

Definitions cannot replace an existing key. Unknown properties—including implementation, source-code, callable, PHP, JavaScript, or SQL hooks—are rejected. The registry is metadata only and contains no evaluator callback.

## Field and lifecycle semantics

The core `formula` and `computed` field types use `storage.kind=computed`; `generated` uses `storage.kind=generated`. All three reuse the existing `virtual` storage strategy, own zero SQL attributes, and explicitly publish `readOnly=true` and `writable=false`. They cannot be required and do not create PostgreSQL generated columns.

`MetadataManager` validates database-owned formula metadata before schema or metadata mutation. Field rename rewrites direct references transactionally in database and administrator-owned contributions. Delete is refused when the prospective resolved graph would orphan a formula reference; immutable file/extension contributions retain provenance in the diagnostic. No generic refactoring engine or relationship traversal is introduced.

## Deferred work

Evaluation, record create/update/read integration, SQL or PostgreSQL generated columns, aggregates/rollups, relationship lookup, money semantics, Workflow actions, and browser editing/autocomplete remain deferred to their owning gates.
