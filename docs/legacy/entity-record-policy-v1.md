# Entity Record Policy v1

Gate 1B.10 defines one resolved entity-level contract for behavior that a future
Generic Record Engine may implement:

```json
{
  "record": {
    "displayField": "name",
    "defaultSort": {"field": "name", "direction": "asc"},
    "query": {
      "contractVersion": 1,
      "textSearch": {"fields": ["name"], "operator": "contains", "caseSensitive": false},
      "fullTextSearch": {"enabled": true, "fields": ["name"], "language": "simple", "mode": "plain", "execution": "deferred"}
    },
    "processing": {
      "contractVersion": 1,
      "execution": "deferred",
      "processors": [],
      "massUpdate": {"enabled": false, "processorIds": [], "execution": "deferred"}
    },
    "status": {"field": "state", "locked": false},
    "duplicateCheck": {
      "contractVersion": 1,
      "enabled": true,
      "onCreate": true,
      "onUpdate": false,
      "outcome": "warn",
      "fieldSets": [["email"], ["first_name", "last_name"]],
      "execution": "deferred"
    },
    "viewModes": {
      "table": {"enabled": true},
      "kanban": {"enabled": true},
      "calendar": {"enabled": false}
    },
    "optimisticConcurrency": {"enabled": true},
    "softDelete": {"enabled": false},
    "audit": {"enabled": true},
    "stream": {"enabled": true},
    "import": {"enabled": true},
    "export": {"enabled": true}
  }
}
```

`displayField` and `defaultSort` may be `null`. Every omitted capability is
resolved to `{"enabled": false}`. Extension entities declare this object
directly. For database-owned entities, non-audit values are persisted under
`metadata_entity.settings.record`; `metadata_entity.audited` remains the
persistence authority for the base `record.audit.enabled` value. The database
adapter removes both legacy representations from the semantic payload and emits
only `record`. An administrator overlay can then override that canonical value
with normal metadata precedence. Consumers therefore use
`MetadataRegistry::resolvedEntity($name)['record']` without knowing the source.

The final resolved policy is closed and typed. Unknown policy/capability keys,
non-object structures, and non-boolean `enabled` values are rejected.
`displayField`, when non-null, must resolve to a field and cannot use
`relation-many`. A non-null `defaultSort` must reference a field whose field
type declares `sortable=true`, and its direction is exactly `asc` or `desc`.

The normalized `query` section always exists. It owns the versioned entity
text/full-text field sets and matching configuration described in
[query-select-contract-v1.md](query-select-contract-v1.md). Search fields must
resolve to field types with the corresponding searchable capability. Full-text
execution remains explicitly deferred.

The normalized `processing` section also always exists. It owns the versioned
entity-level processor descriptors and mass-update hints described in
[record-processing-and-domain-event-v1.md](record-processing-and-domain-event-v1.md).
These declarations are validated registry references and do not execute record
behavior.

`status` is either `null` or a reference to one single-choice field plus a
`locked` capability hint. The reference must resolve in the final entity graph;
the field type must expose configured choice values and cannot be a
multiple-choice JSON field. Enabling the `kanban` view mode requires this
status descriptor. The lock is declarative only: authorization and transition
enforcement belong to later record/access consumers.

`duplicateCheck` is a versioned, execution-deferred descriptor. Every inner
`fieldSets` list is an AND-match and the outer list is an OR-match. Names in a
set and the sets themselves are canonicalized so equivalent definitions have
one deterministic resolved form. Referenced fields must be filterable and
support the core equality operator. An enabled definition requires at least one
field set and at least one of `onCreate` or `onUpdate`. `outcome` describes a
future `warn` or `reject` decision. This is conceptually compatible with
EspoCRM duplicate-check fields and update checks; `reject` deliberately leaves
room for stronger prevention without implementing it in the metadata layer.

`viewModes` is an object with stable `table`, `kanban`, and `calendar`
capability keys, each containing only boolean `enabled`. Omission enables
`table` and disables the other modes. At least one mode must remain enabled.
The keyed shape composes deterministically across extension and administrator
overlays. It describes consumer availability only; it does not provide
renderers or calendar/Kanban configuration.

These values are capability declarations only. This contract does not implement
record CRUD/query execution, version checks, soft-delete columns, audit tables,
stream entries, events/outbox, duplicate lookup/enforcement, status workflows,
view rendering, or import/export executors. Record policies are intentionally
excluded from schema materialization inputs, so changing them does not create
or alter PostgreSQL structures.
