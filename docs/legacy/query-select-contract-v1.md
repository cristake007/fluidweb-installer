# Query/select contract v1

Gate 1B.12 defines one declarative query vocabulary for future Generic Record
consumers. The resolved metadata graph remains the source of truth. This slice
does not load records, build SQL, create full-text indexes, apply ACL, or persist
saved searches.

## Introspection and field-type semantics

The resolved `capabilities` namespace exposes `querySelect` with
`contractVersion=1`, the canonical boolean/filter node kinds, sort directions,
the maximum relationship depth, core operator descriptors, and stable
serialization information. Its `execution` value is `deferred`.

Every resolved field-type descriptor also contains a normalized `query` object:

- its supported operator descriptors;
- actual queryable attributes for composite storage;
- validated extension handler keys for extension-owned operators;
- `contractVersion=1` and `execution=deferred`.

Core scalar operators are derived from storage semantics rather than from an
entity-name or business-domain switch. Strings support equality, membership,
literal contains/prefix matching, and empty checks. Ordered numeric/date types
also support greater/less comparisons. Boolean fields support equality and
empty checks. Collection/JSON metadata additionally describes contains-any and
contains-all. Operator values are checked for both structural shape and the
resolved storage family (for example, integer comparisons require integers).

`filterable`, `sortable`, `textSearchable`, and `fullTextSearchable` remain
authoritative. A non-filterable field has no generic operators. The sole
exception is an extension operator with an explicit registered `query` handler;
the handler key and category are validated by the existing
`FieldHandlerRegistry`. Removing that handler makes metadata construction fail
diagnostically rather than falling back to core behavior.

## Canonical serialized query

`NormalizedQuery` has this stable JSON shape:

```json
{
  "version": 1,
  "filter": {
    "kind": "group",
    "operator": "and",
    "children": [
      {"kind": "predicate", "field": "title", "operator": "contains", "value": "north"},
      {
        "kind": "not",
        "child": {"kind": "predicate", "field": "quantity", "operator": "less-than", "value": 5}
      }
    ]
  },
  "order": [{"field": "title", "direction": "asc"}]
}
```

Groups are non-empty `and`/`or` nodes; `not` has exactly one child; predicates
have a field path, operator, and exactly the value shape required by that
operator. Unknown properties, versions, fields, operators, directions, empty
membership lists, type mismatches, and excessive nesting are rejected.
`filter` may be null and `order` may be empty. Order entries are deterministic,
cannot repeat a field, and accept only `asc`/`desc` on direct fields whose type
declares `sortable=true`.

This form is sufficient for a later saved-search payload, but there is no saved
search table, manager, API, or UI in this slice. Consumers must retain and check
`version`; they must not infer a newer grammar from arbitrary JSON.

## Entity text and full-text search

Entity search configuration is canonicalized under `record.query`:

```json
{
  "contractVersion": 1,
  "textSearch": {
    "fields": ["title", "contact_name"],
    "operator": "contains",
    "caseSensitive": false
  },
  "fullTextSearch": {
    "enabled": true,
    "fields": ["title", "contact_name"],
    "language": "simple",
    "mode": "websearch",
    "execution": "deferred"
  }
}
```

Text search fields must exist and declare `textSearchable=true`. Its matching
operator is `contains` or `starts-with`; matching is literal and
case-insensitive by default, with an explicit case-sensitive flag. Full-text
fields must declare `fullTextSearchable=true`; enabled full-text search requires
at least one field. Language is a stable metadata key and mode is `plain`,
`phrase`, or `websearch`. These are field/column-selection and future indexing
semantics only. `execution=deferred` prevents the metadata from claiming a
PostgreSQL full-text executor or index that does not yet exist.

## Bounded relationship and composite paths

Canonical relationship topology remains authoritative. Its derived
`relation-one` and `relation-many` fields support existence and stable identity
predicates: `exists`, `not-exists`, `has-id`, `not-has-id`, `id-in`, and
`id-not-in`. They do not become persisted fields.

The derived `relation-parent` typed reference supports `exists`, `not-exists`,
`has-type`, `has-id`, and `has-reference`. `has-reference` requires exactly a
`{"type": "<discriminator>", "id": "<stable-id>"}` object so identity never
collapses to record id alone across heterogeneous target tables. These are
generic typed-reference operators; execution remains deferred.

A predicate may use one canonical relationship hop, such as `company.name`.
The target must be an actual scalar/composite field. A named `related` field is
the equivalent predeclared one-hop projection and delegates to its validated
target field contract. A second relationship/related hop is rejected. ACL and
join execution remain later runtime responsibilities.
Polymorphic target-field traversal such as `parent.name` is also rejected:
there is no unambiguous target field contract without a future explicitly
type-constrained traversal model. Whole-parent ordering remains unsupported.

Composite fields expose their actual storage attributes through the field-type
contract. For example, `contact_name.first` uses the `first` attribute's string
operators, while `office_address.city` and `office_address.postal_code` resolve
through the neutral core address contract. Unknown attributes fail validation.
Each actual attribute declares its own `sortable` flag. Semantic money permits
ordering by `price.amount` or `price.currency`, but whole-composite sorting
remains disallowed while the type has `sortable=false`. Layouts continue to
reference `office_address`, not its query paths or physical child columns.

## Extension boundary

An extension field type may add an operator object with `name`, `valueShape`,
`handler`, and optional `description`. Custom operator names cannot replace core
names, and the handler must already be registered in the `query` category.
Metadata stores keys and descriptors only—never PHP/JavaScript source or class
names to execute. Runtime dispatch is deliberately deferred to the Generic
Record/query implementation.
