# Record processing and Record Domain Event contract v1

Gate 1B.11 defines representation and validation contracts for a future Generic
Record Engine. Nothing in this contract loads, writes, queries, duplicates, or
mass-updates a record. No hook has transaction, after-commit, retry, or delivery
semantics yet.

## Resolved record-processing metadata

Processing metadata belongs to the canonical `record` object on each resolved
entity:

```json
{
  "record": {
    "processing": {
      "contractVersion": 1,
      "execution": "deferred",
      "processors": [
        {
          "id": "normalize-create-input",
          "phase": "create-input",
          "processor": "extension.normalize_input",
          "priority": 10,
          "options": {"mode": "strict"}
        },
        {
          "id": "apply-record-scope",
          "phase": "select-query",
          "processor": "extension.record_scope",
          "priority": 0,
          "options": {}
        }
      ],
      "massUpdate": {
        "enabled": true,
        "processorIds": ["mass-update-policy"],
        "description": "Applies the declared per-record policy.",
        "execution": "deferred"
      }
    }
  }
}
```

The supported phase/category pairs are fixed by v1:

| Category | Phases |
|---|---|
| `input-filter` | `create-input`, `update-input` |
| `output-filter` | `read-output`, `list-output` |
| `lifecycle-hook` | `before-create`, `after-create`, `before-update`, `after-update`, `before-delete`, `after-delete` |
| `loader` | `read-loader`, `list-loader` |
| `query-applier` | `select-query` |
| `duplication` | `duplicate` |
| `mass-update` | `mass-update` |

Phase says when a future engine may invoke a descriptor. Priority says where it
runs within that phase: lower priorities run first and descriptor `id` ascending
is the stable tie-break. The resolved list is canonicalized in phase, priority,
and id order. A descriptor id is unique within an entity. Metadata overlays
merge processor descriptors by `id`; `id`, `phase`, and `processor` cannot be
changed by an overlay, while priority and JSON-safe provider options can be
customized.

`processor` is a stable key registered by a
`RecordProcessorProviderInterface` Symfony service. Its registered category
must match the chosen phase. Registry introspection in
`capabilities.recordProcessing.processors` includes category, description,
optional service id, and provider source. Missing extension services therefore
leave an actionable unknown-key failure during resolved-metadata validation;
there is no silent fallback. The dedicated registry is separate from
`FieldHandlerRegistry` because an entity operation phase and a field-type value
handler have different identity, ordering, and invocation contracts.

Provider `options` are declarative JSON objects. They never contain executable
PHP or JavaScript. The engine does not interpret them in this slice.

`select-query` declares a future applier around the canonical
`NormalizedQuery` v1 contract. It does not carry a second filter tree, saved
search grammar, SQL fragment, or query executor. The introspection descriptor
publishes `queryContractVersion=1` to make that dependency explicit.

`massUpdate` is a capability description, not a bulk executor. Its processor
ids must reference descriptors in the `mass-update` phase. All execution values
are permanently normalized to `deferred` in this version so metadata cannot be
mistaken for implemented runtime behavior.

## Record Domain Event envelope

`RecordDomainEvent` is an immutable, consumer-neutral value object with this
stable serialized shape:

```json
{
  "contractVersion": 1,
  "eventId": "01K6A1DOMAIN00000000000000",
  "eventType": "extension.inventory.record-adjusted",
  "occurredAt": "2026-09-28T14:05:06.123456+03:00",
  "actor": {"type": "external.service", "id": "warehouse/7", "metadata": {}},
  "source": {"type": "extension.inventory", "id": null, "metadata": {}},
  "entityName": "stock_item",
  "recordId": "01K6A1RECORD0000000000000",
  "payload": {"quantity": 7},
  "changedFields": {"quantity": {"before": 4, "after": 7}},
  "correlationId": "operation:01K6A1"
}
```

Event and context types are validated machine keys, not values from a central
catalogue. An actor may be a user, system, integration, automation, or
extension-defined type; no FluidWeb User id is assumed. Source is equally
open-ended. Context `metadata`, payload, and before/after values must be
JSON-safe. Associative keys are recursively sorted, field changes are sorted by
field name, and the envelope uses a fixed property order and timezone-aware
microsecond format. `toJson()`, `toArray()`, and `fromArray()` therefore round
trip deterministically while rejecting unknown properties and unsupported
versions.

The envelope has no Audit, Stream, Workflow, Notification, Webhook, or n8n
fields. Those are future consumers, not authorities for record changes.
Metadata lifecycle events remain separate Symfony contracts for administration
and schema mutations. This class is not emitted or persisted in Gate 1B.11;
transaction boundaries, durable outbox/event storage, after-commit dispatch,
retry, and idempotency belong to later Generic Record Engine work.

The design uses EspoCRM-style record processing responsibilities as a
capability benchmark, but this implementation was written for FluidWeb's
resolved metadata and provider registries. No EspoCRM application code was
copied.
