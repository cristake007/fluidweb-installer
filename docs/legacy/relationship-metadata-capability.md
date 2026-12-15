# Relationship metadata capability model

Gate 1B.7 keeps `RelationshipSchemaManager` as the physical PostgreSQL engine and adds a separate semantic projection stage. The canonical relationship definition owns topology. Runtime link fields are derived views; they are not additional definitions that an administrator or extension must keep synchronized.

```text
resolved canonical relationship
    +-- RelationshipSchemaManager -> FK / unique FK / junction / typed reference pair
    `-- RelationshipMetadataProjector -> typed consumer links
```

`RelationshipMetadataProjector` does not mutate source metadata or `ResolvedMetadataModel`. `MetadataRegistry::entities()` asks it for disposable runtime entity copies. `ResolvedSchemaMaterializer` continues to consume the resolved source graph, so generated fields never enter ordinary field materialization.

## Canonical model and identity

A relationship is identified by `<leftEntity>.<name>`. This is independent of a database ULID, labels, filesystem location, source order, physical FK column, and junction-table name. Database definitions may additionally retain their ULID solely as physical materialization identity. Extension definitions require no `metadata_relationship` row.

The normalized semantic shape is:

```json
{
  "identity": "contact.company",
  "name": "company",
  "type": "many_to_one",
  "leftEntity": "contact",
  "rightEntity": "company",
  "left": {
    "linkName": "company",
    "label": "Company",
    "pluralLabel": "Companies",
    "cardinality": "one",
    "required": false,
    "minCount": 0,
    "maxCount": 1,
    "operations": {"select": true, "link": true, "unlink": true, "createRelated": true},
    "presentation": {}
  },
  "right": {
    "linkName": "contacts",
    "label": "Contacts",
    "pluralLabel": "Contacts",
    "cardinality": "many",
    "required": false,
    "minCount": 0,
    "maxCount": null,
    "operations": {"select": true, "link": true, "unlink": true, "createRelated": true},
    "presentation": {}
  },
  "onDelete": "SET NULL",
  "onUpdate": "NO ACTION"
}
```

Hyphenated source types remain compatible and normalize to the existing physical underscore convention. The exact left/right cardinality rule is:

| Relationship type | Left link | Right link | Physical convention |
|---|---:|---:|---|
| `many_to_one` | one | many | nullable FK on left |
| `one_to_many` | many | one | nullable FK on right |
| `one_to_one` | one | one | unique nullable FK on left |
| `many_to_many` | many | many | junction with `left_id` / `right_id` |
| `polymorphic_parent` | one | no generated inverse | discriminator + record-id columns on left |

Extensions cannot override these cardinalities. The endpoint machine link names are mandatory after normalization. Legacy definitions without endpoint objects receive deterministic compatibility names; new definitions should specify both names, especially for multiple relationships between the same entity pair.

Self relationships use the same model and require different endpoint names, for example `manager` and `subordinates`. Identity never derives from the entity pair, so multiple relationships between the same entities remain distinct.

## Derived Field Type Contract v2 fields

Each concrete endpoint produces one field with type `relation-one` or `relation-many`. A polymorphic parent produces one source field with type `relation-parent`; it never fabricates N independent target relationships or inverse links. All three have `storage.kind=relation` and reuse the virtual physical strategy only in its narrow sense: the projected field owns no SQL attributes. A projection carries the relationship identity, `side`, derived cardinality, target entity or target/discriminator set, capability hints, count semantics, and presentation hints.

These three types are marked `derivedOnly`. `MetadataManager` rejects their creation or use as an update target, and final-graph validation rejects them if they appear in any source `fields` list. The only supported flow is:

```text
canonical relationship -> RelationshipMetadataProjector -> relation-one / relation-many / relation-parent
```

It is never `metadata_field -> implicit relationship`. The projector neither inserts `metadata_field` rows nor materializes columns. Only the canonical relationship reaches `RelationshipSchemaManager`.

`filterable=true` exposes bounded existence and identity predicates through the
versioned query/select contract: `exists`, `not-exists`, `has-id`,
`not-has-id`, `id-in`, and `id-not-in`. Both the type definition and projected
fields retain `queryExecution=deferred`; the current runtime does not claim SQL
or record-query execution.

## Related/foreign projections

The ordinary `related` Field Type Contract v2 type represents a named, read-only virtual projection:

```json
{
  "name": "company_name",
  "type": "related",
  "relationship": "contact.company",
  "targetField": "name"
}
```

It owns no column. Final-graph validation resolves the relationship from the containing entity, verifies the target field exists, and permits scalar or composite stored targets. The query contract delegates this named projection to the target field semantics. It also permits an explicit one-hop foreign path such as `company.name`; chaining through another relation or related projection is rejected. Metadata resolution and validation are implemented; query execution is intentionally outside this slice.

## Capabilities, counts, and ACL

Endpoint operations (`select`, `link`, `unlink`, `createRelated`) are UI/runtime capability hints, not permissions. A future record runtime must intersect them with ACL. `required=true` is accepted only on a singular endpoint and implies `minCount=1`; a singular endpoint always has `maxCount=1`. Required/count values are metadata contracts in this slice and do not change the existing nullable FK or provide record-runtime enforcement yet. Plural `required=true` is rejected rather than pretending cheap universal enforcement exists.

`onDelete` supports the physical engine's existing `SET NULL`, `CASCADE`, and `RESTRICT` behavior. `onUpdate` is represented and validated but is currently restricted to PostgreSQL's effective `NO ACTION`; other values require an explicit physical-engine implementation. Referential-action changes after materialization are protected as structural migrations.

## Ownership, overlays, and safety

The relationship owner is the source that contributes its base definition. Endpoint entities retain their independent owners. Thus an extension C can contribute a relationship between entities owned by extensions A and B. Database/admin-created relationships and extension relationships enter the same resolved graph and projector.

Labels, plural labels, descriptions, operation defaults, count hints, and presentation hints are non-physical semantic properties. Administrator overlays may customize them. Relationship name/identity, type, endpoints, and endpoint machine link names are structural. Merge compatibility rejects structural overlays; the database manager also rejects machine-name and referential-action changes after materialization. The materialization ledger compares physical/structural shape while ignoring cosmetic label changes.

Missing extension relationships remain orphaned in the ledger and keep their FK/junction storage and data. Type changes, endpoint changes, machine-link renames, incompatible descriptors, implicit drops, and removals remain blocked.

## Lifecycle

Database-coordinated create, update, and delete dispatch stable Symfony event classes before and after the operation. Events carry relationship id, semantic identity, previous/current snapshots, and execute in normal deterministic Symfony listener order. Before-events run inside the transaction before DDL or metadata writes; exceptions abort the operation. After-event failures also roll back PostgreSQL transactional DDL and metadata where PostgreSQL permits.

Events participate in the manager operation and cannot replace version locks, data-loss approval, immutable topology checks, or schema safety.

## EspoCRM parity note

EspoCRM baseline `espocrm/espocrm@4c2d735ea5b038245a0a9bf73a3718688b7b0d37` was inspected conceptually. Its Link Manager writes paired `entityDefs.links`, selects belongs-to/has-many/has-one shapes from relationship type, optionally adds link-multiple fields, swaps junction mid-keys for self many-to-many relationships, rejects link/field name collisions, and validates foreign-field targets. No AGPL application code was copied.

FluidWeb retains two-sided semantic links, opposite projections, self/multiple-pair relationships, and related fields, but stores one canonical topology and derives typed relation-backed fields. This removes the synchronization failure mode where a relationship and two persistent link-field definitions disagree. The tradeoff is that endpoint projection rules and validation are centralized: specialized link behavior must extend the relationship/projector contract rather than patch an independently persisted field.

- Kept: named links from both entity perspectives, singular/plural field semantics, explicit foreign target projections, self-link disambiguation, capability hints, and collision validation.
- Simplified: every endpoint has a cheap derived runtime field descriptor; there is no separately persisted optional link-multiple field to synchronize, and no eager related-record loading is implied by that descriptor.
- Changed deliberately: physical topology is canonical and endpoint fields are projections. EspoCRM's paired link metadata remains a useful consumer contract benchmark, while FluidWeb avoids treating all three artifacts as independently editable state.
- Deferred: generated foreign links on selected parent targets, query execution, panels, record operations, target-record existence validation, referential actions, and ACL.

## Polymorphic parent foundation

`polymorphic_parent` keeps the ordinary `<sourceEntity>.<name>` relationship identity and one concrete `leftEntity`, but has no `rightEntity`. Its non-empty `targets` list contains `{entity, discriminator}` objects. Entity and discriminator values are relationship-locally unique; discriminators use `^[a-z][a-z0-9_]{0,63}$`; resolution sorts by discriminator then entity. A source entity may be a target only with `allowSelfParent=true`.

Database definitions remain rows in `metadata_relationship`. Their nullable `right_entity_id` is null only for this topology, while `metadata_relationship_target` stores relationship-owned target rows with stable entity foreign keys. Existing concrete rows retain their original meaning. File and extension definitions use machine entity names and resolve to the identical canonical shape. `targets`, discriminators, topology type, source, and machine link name are immutable through overlays and ordinary manager updates.

Physical record storage is a relationship-owned `polymorphic_reference` descriptor with a bounded discriminator column, a 26-character record-id column, and one pair index on the source table. There is intentionally no target-record FK: PostgreSQL cannot enforce one FK across heterogeneous tables. The canonical relationship therefore exposes record referential execution and delete/update behavior as `deferred`. Removing a source definition leaves tracked storage orphaned under the existing materialization rules; losing a target makes resolved validation/materialization fail diagnostically instead of silently shrinking the set.

The derived `relation-parent` projection contains the normalized target list and discriminator map, is `derivedOnly`, and cannot be persisted as `metadata_field`. Query metadata supports `exists`, `not-exists`, `has-type`, `has-id`, and exact `has-reference` `{type,id}` predicates. Whole-parent ordering and heterogeneous target-field traversal are rejected. SQL execution, target-record validation, inverse links, assignment runtime, and compatible target-set migrations remain deferred.
