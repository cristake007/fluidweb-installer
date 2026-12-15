# Dynamic Logic metadata contract v1

Gate 1B.13 defines a declarative, JSON-safe contract for future field and
layout behavior. Resolved entity metadata is the semantic source of truth.
This slice does not evaluate conditions, compare record values, mutate forms,
filter choices in a browser, load or persist records, generate SQL, or execute
formulas. Every normalized descriptor therefore states `execution=deferred`.

## Canonical placement

Field behavior is stored on the resolved field as `dynamicLogic`:

```json
{
  "name": "status",
  "type": "enum",
  "settings": {"values": ["open", "pending", "closed"]},
  "dynamicLogic": {
    "contractVersion": 1,
    "execution": "deferred",
    "visibleIf": {"kind": "predicate", "field": "enabled", "operator": "equals", "value": true},
    "requiredIf": {"kind": "predicate", "field": "stage", "operator": "equals", "value": "active"},
    "readOnlyIf": {"kind": "predicate", "field": "status", "operator": "unchanged"}
  }
}
```

Database-owned field definitions may persist the same descriptor in the
reserved `settings.dynamicLogic` slot. `DatabaseMetadataSource` adapts that
storage detail to the single canonical resolved `field.dynamicLogic` location.
Declaring both locations is rejected.

`MetadataManager` treats `settings.dynamicLogic` as reserved metadata rather
than a field-type parameter. Ordinary field updates preserve it unless the
caller explicitly supplies a replacement (or `null` to remove it), and the
prospective resolved Dynamic Logic graph is validated while the entity
metadata is locked and before schema alteration. The prospective graph uses
the normal registry stack—platform/custom files, extension sources, capability
metadata, database definitions, and `AdministratorMetadataSource`—rather than
a database-only field/layout projection.

Renaming a field rewrites exact direct-field and composite-attribute prefixes
in database definitions and in the administrator-owned `entities` overlay
within the same transaction. Administrator overlay identity and layout field
placements are renamed with their Dynamic Logic references, and the overlay's
optimistic version advances. Dependent database field/layout definitions keep
their existing lifecycle/version behavior. File and extension contributions
are immutable at this boundary: when their surviving reference would be
invalid in the prospective graph, the operation is refused before DDL and the
diagnostic identifies the condition path, source id, kind, provider, and
file/storage provenance. Foreign source material is never modified.

Deleting a field is refused before DDL when any surviving resolved condition
still references it. Deletion does not guess how to replace an
administrator-owned predicate, so an administrator reference must first be
removed or repointed explicitly. A database layout item removed together with
the field is not treated as a surviving reference. All accepted metadata
rewrites and DDL remain in the existing transaction; any failure rolls them
back together.

Layout visibility uses the same descriptor on existing object nodes inside
`layout.definition`: object-form list/search field items, detail/edit sections,
object-form fields inside those sections, and object-form related panels. A
string field item remains valid but cannot carry behavior. Layout nodes support
only `visibleIf`; field-only behaviors are rejected. This extends the existing
layout representation rather than introducing another layout tree.

## Condition AST and query/select alignment

Conditions use the same three canonical node shapes as query/select v1:

```json
{"kind": "group", "operator": "and", "children": []}
{"kind": "not", "child": {}}
{"kind": "predicate", "field": "quantity", "operator": "greater-than", "value": 2}
```

Groups require a non-empty child list and `and` or `or`. `not` has exactly one
child. Unknown kinds and properties are rejected. A condition may contain at
most 256 nodes and has a maximum nesting depth of 32.

Static predicates are normalized by `QuerySelectValidator`. Operator names,
field-type support, extension query handlers, value shapes and scalar-family
checks therefore come directly from query/select contract v1. This includes
equality, membership, ordered comparisons for compatible families, literal
contains behavior, and empty checks. Dynamic Logic adds no competing static
operator registry.

Dynamic Logic narrows paths to direct fields and actual composite attributes
already exposed by a field type's query contract. Relation fields, related
projections and relation traversal are rejected in v1. Date-relative operators
are also deferred.

`changed` and `unchanged` use the predicate shape without `value` and require a
direct field:

```json
{"kind": "predicate", "field": "status", "operator": "changed"}
```

They describe a future need for previous/current record context. Their presence
does not claim that record-change tracking or a condition evaluator exists.
They remain separate from query operators and from the Record Domain Event
envelope, whose `changedFields` payload is a future runtime input rather than a
Dynamic Logic execution implementation.

## Filtered choices

`optionsIf` is a non-empty list of rules on a field type that declares the
`values` catalogue parameter (currently `enum` and `multienum`, plus compatible
extension types):

```json
[
  {
    "id": "active-state",
    "priority": 10,
    "condition": {"kind": "predicate", "field": "enabled", "operator": "equals", "value": true},
    "allowedValues": ["open", "pending"]
  }
]
```

Rule ids are stable machine keys. Rules normalize by ascending `priority`, then
ascending `id`. Duplicate ids and allowed values are rejected. Every allowed
value must occur in the target field's configured non-empty `settings.values`
catalogue. The metadata describes candidate filtering only; it does not define
browser behavior, fallback selection, or record validation runtime.

## Introspection and extension boundary

`capabilities.dynamicLogic` publishes contract version 1, AST node kinds,
query/select v1 as the static-operator authority, record-context operators,
limits, ordering and deferred features. Extensions can contribute field types
and query operators through the existing validated field-type/query-handler
contracts. Dynamic Logic accepts those operators only when the referenced field
type exposes them. Missing providers or handlers fail during registry
construction or condition validation; no executable PHP or JavaScript is stored
in administrator metadata. This does not claim that an extension package can
load arbitrary services beyond the lifecycle already supported by the current
extension infrastructure.

The current EspoCRM
[field Dynamic Logic](https://docs.espocrm.com/administration/fields/#dynamic-logic)
and [layout panel visibility](https://docs.espocrm.com/administration/layout-manager/)
capabilities were inspected as a conceptual UX baseline on 2026-09-28.
FluidWeb keeps the useful concepts of conditional visibility,
required/read-only state, filtered choices and panel visibility, but uses its
own resolved metadata graph and query/select semantics. No EspoCRM application
code was copied.
