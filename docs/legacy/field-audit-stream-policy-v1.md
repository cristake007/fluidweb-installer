# Field Audit and Stream Policy v1

Gate 1B.10 defines two independent resolved booleans on every stored/custom
field:

```json
{
  "name": "priority",
  "type": "enum",
  "audit": true,
  "stream": false
}
```

`audit` describes future technical change-history intent. `stream` describes
future user-facing activity-feed intent. They are deliberately independent:
technical traceability does not require a noisy feed entry, and a future
consumer may publish selected activity without enabling the complete technical
audit policy for that field.

When a field omits a property, the resolved value inherits from the entity's
canonical `record.audit.enabled` or `record.stream.enabled` default. An explicit
field boolean overrides only that property. Extension, database and
administrator layers contribute the same top-level keys; consumers never read
database `settings` or source-specific representations.

Only field types whose registry definition declares `auditable=true` may enable
either flag. Derived relationship projections always resolve both properties to
`false`; relationship link/unlink auditing belongs to canonical relationship
lifecycle behavior rather than an independently persisted link-field policy.

Database-owned explicit overrides are stored inside `metadata_field.settings`
as operational source data and are adapted to the canonical top-level field
shape before resolved composition. `MetadataManager` is the only write path and
preserves omitted overrides during optimistic-concurrency updates. These
properties do not participate in physical schema descriptors, so changing them
does not request DDL.

This contract is representation only. It does not create audit tables, retain
history, emit record events, add Stream/feed entries, notify users or expose
administration controls. Those consumers must later use the resolved booleans
at their own platform transaction boundaries.
