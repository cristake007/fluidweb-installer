# Metadata Engine policies

## Stable names and destructive changes

Entity machine names are immutable after creation. Entity table names are derived once from the entity machine name and are not renamed implicitly. Field names may be renamed through `MetadataManager::updateField`; PostgreSQL performs the rename transactionally and layout references are updated in the same transaction.

Dropping an entity table, field column, relationship foreign key, or junction table always requires explicit data-loss approval and the current metadata `version`. A stale version aborts the operation. Relationships must be removed before an entity can be deleted.

## Source identity and ordering

All consumers read a `ResolvedMetadataModel` built from `MetadataSourceInterface` contributors. Every source supplies semantic properties explicitly:

- a stable source `id`;
- a stable `provider` id (`fluidweb`, extension id, or instance);
- a diagnostic `kind`: `core`, `extension`, `instance_file`, `database_definition`, or `administrator_customization`;
- an explicit numeric `priority`;
- a default operation: `base`, `contribution`, or `customization`.

Filesystem paths are diagnostics only. They are not extension identity and do not set business precedence. Static core/instance file sources remain explicitly configured; enabled packages are discovered through the operational Extension Registry, which provides `MetadataSourceInterface` instances with manifest ids and dependency-derived ordering. Two sources contributing to the same namespace may not use the same priority, because that would make value precedence ambiguous. See [Extension package and navigation contract](extensions.md).

An extension source may override its default operation for an individual stable definition with the reserved `_source.operation` directive. This lets one extension base-own `Course` while explicitly contributing to another extension's `Contact`. The directive is removed before the resolved runtime payload is exposed.

Current ordering is explicitly configured as core, registered extension sources, instance file customizations, database-owned definitions, and administrator database overlays. The same `MetadataMergeEngine` and identity policy registry apply to every source. `MetadataRegistry` is the public semantic contract; its namespace, entity, field, relationship, layout, capability, snapshot, and resolved-entity views all come from that model.

## Semantic identity, ownership, and provenance

List identity is context-dependent rather than globally `id`-first:

- Administration sections/items use `id`;
- entities use machine `name`;
- fields use field `name` within the entity;
- relationships use relationship `name` within the entity;
- layouts use the composite `(type, name)` within the entity;
- field-type capabilities use `name`;
- record processor descriptors use stable `id` within an entity's `record.processing` list;
- navigation groups and items each use stable `id`;
- generic namespaces retain the compatible `id`, then `name`, fallback.

`MetadataIdentityPolicyRegistry` owns these rules and can accept additional policies without hard-coding business entity names. It also declares immutable compatibility properties such as field/relationship type. Duplicate semantic identities inside one source and incompatible cross-source collisions fail before a model is returned.

Semantic ownership is a separate sidecar from path provenance. `inspectNamespace()` exposes:

- `semantics[path].owner`: the source that introduced/base-owns the definition;
- `semantics[path].contributors`: extension sources explicitly augmenting an existing definition;
- `semantics[path].customizations`: administrator/instance overlays touching it;
- `provenance[path].winner`: the last explicitly ordered source that supplied that particular value;
- `provenance[path].contributors`: all sources that supplied that path.

The last writer is therefore not treated as semantic owner. Two base owners for the same semantic entity—including extension-owned plus DB-owned—are rejected. A contribution/customization targeting a missing entity is rejected instead of creating a phantom entity. A new field/relationship/layout inside an existing contributed/customized entity is owned by the source that introduces that child definition.

`metadata_customization` stores one JSON object overlay per namespace with optimistic versioning. It deliberately stores only administrator changes. For example, adding `department` to an extension-owned `Contact` stores a `Contact`/`department` overlay and does not copy or update the extension's `name`, `email`, and `phone` definitions. Deleting the overlay therefore reveals the current extension definition, including changes delivered by an extension upgrade.

Database-created definitions use source kind `database_definition`; administrator overlays use `administrator_customization`. They are not inferred from source-id strings and are distinct in diagnostics and semantic ownership.

The registry intentionally performs fresh reads and has no process-local metadata cache at this stage. This is the invalidation strategy for the current synchronous runtime: committed manager operations are visible immediately and cannot leave stale cached definitions. A future cache must be added behind the registry and invalidated only after the surrounding metadata/schema transaction commits.

File metadata is adapted by `MetadataNamespaceRegistry`, not by a fixed filename switch. Any valid `<namespace>.json` file in an explicitly registered source directory is discoverable. A document may declare `_meta.namespace` and a positive `_meta.schemaVersion`; omitted metadata means schema version 1 for compatibility. `MetadataRegistry::inspectNamespace()` and the registry snapshot expose the resolved document, effective version, ordered sources, semantic ownership, and provenance. The resolved `capabilities` namespace includes normalized field-type definitions, the versioned query/select vocabulary, and record-processor registry definitions with provider provenance; entity `record.query` and `record.processing` configuration remains inside the resolved `entities` graph. Invalid JSON, mismatched namespace declarations, invalid versions, ambiguous source priorities, and duplicate semantic identities fail with actionable source/namespace/path diagnostics.

`administration` and `settings` use this generic resolver and retain their existing filtering/sorting behavior. Database entity/field/relationship/layout metadata remains authoritative for administrator-created definitions.

Entity definitions are global. Navigation is a separate presentation/navigation concern. FluidWeb follows EspoCRM-style global entity metadata rather than an App/Workspace ownership model.

The manager API reflects that boundary: `createEntity(string $name, string $label, string $pluralLabel)` and `updateEntity(string $id, string $label, string $pluralLabel, bool $enabled, bool $audited, array $settings = [])` have no owner/container argument.

### Semantic and physical-state boundary

The desired-state flow is now:

```text
metadata sources
    -> ResolvedMetadataModel (desired semantic state)
    -> ResolvedSchemaMaterializer (safe plan/apply)
    -> DynamicSchemaManager / field storage strategies / RelationshipSchemaManager
    -> PostgreSQL (actual physical state)
```

`MetadataRebuilder` no longer queries `metadata_entity`, `metadata_field`, or `metadata_relationship` to construct desired schema state. `DatabaseMetadataSource` adapts UI-created definitions into the resolved model, so DB-owned and extension-owned entities enter the same materialization pipeline. Gate 1A managers remain the only DDL implementation; there is no extension-specific schema engine.

The four state categories must not be conflated:

- extension/core/database sources define semantic base state;
- `metadata_customization` contains administrator deltas only;
- `metadata_materialization` records operational last-applied physical state;
- PostgreSQL catalog introspection reports what actually exists.

`metadata_materialization` is deliberately not a `MetadataSourceInterface`. It cannot override or contribute semantic metadata. For externally owned entities and relationships it records semantic identity, source owner/provider diagnostics, physical name, the last successfully applied normalized definition and fingerprint, status, diagnostic detail, timestamps, and an internal row id. That snapshot allows safe detection of removed fields and changed relationship definitions without inventing a `metadata_entity.id`. Extension definitions are never copied to `metadata_entity`, `metadata_field`, or `metadata_relationship`.

Layouts remain semantic/UI definitions and receive no physical materialization record. DB-owned default-layout repair remains a compatibility operation for Gate 1A, not PostgreSQL entity-schema materialization.

## Metadata lifecycle events

Metadata extension points are typed Symfony events dispatched by the existing authoritative managers. Event payloads are immutable (`readonly`) and contain semantic ids plus normalized previous/current definitions. They do not contain mutable DBAL rows, DDL callbacks, actor placeholders, or PHP implementation class names in resolved metadata. No actor/source value is fabricated because the current manager APIs do not yet carry authoritative request context.

Symfony listener priorities define deterministic ordering. Listener service ids and priorities remain inspectable through normal Symfony event-dispatcher diagnostics; future extension PHP service loading must use the same dispatcher rather than introducing a second hook list. Event payloads are snapshots: listeners may inspect or veto by throwing, but cannot silently rewrite canonical identity or definitions.

| Surface | Before event | Authoritative operation | After event | Failure / transaction semantics |
|---|---|---|---|---|
| Entity create/update/delete | `BeforeEntityCreate`, `BeforeEntityUpdate`, `BeforeEntityDelete` | `MetadataManager` coordinates metadata, `DynamicSchemaManager`, and default layouts | `AfterEntityCreate`, `AfterEntityUpdate`, `AfterEntityDelete` | Both events run inside the coordinated PostgreSQL transaction. A throwing listener rolls back metadata, layouts, and transactional DDL. Existing destructive approval/version checks run before destructive effects. |
| Field create/update/delete | `BeforeFieldCreate`, `BeforeFieldUpdate`, `BeforeFieldDelete` | `MetadataManager` plus the selected field storage strategy | `AfterFieldCreate`, `AfterFieldUpdate`, `AfterFieldDelete` | Both events are transactional; listener failure rolls back metadata, layout-reference maintenance, and DDL. |
| Relationship create/update/delete | `BeforeRelationshipCreate`, `BeforeRelationshipUpdate`, `BeforeRelationshipDelete` | `RelationshipManager` plus `RelationshipSchemaManager` | `AfterRelationshipCreate`, `AfterRelationshipUpdate`, `AfterRelationshipDelete` | Both events are transactional; listener failure rolls back topology metadata, layout-reference maintenance, and DDL. |
| Layout save/delete | `BeforeLayoutSave`, `BeforeLayoutDelete` | `LayoutManager` only | `AfterLayoutSave`, `AfterLayoutDelete` | Both events are transactional. Saves increment `version`; callers may provide the loaded version. Delete requires it and rejects stale callers. Default seeding and manager-owned reference maintenance use the same save event path. |
| Resolved rebuild plan/apply | `BeforeMetadataRebuild` | `MetadataRebuilder` resolves once, then delegates exclusively to `ResolvedSchemaMaterializer` and existing managers | `AfterMetadataRebuild` | Before runs after semantic resolution and before any physical/ledger mutation; throwing is a zero-effect veto. After runs only when materialization and validation have no failures. `committed=false` identifies a dry-run plan and `committed=true` a successful apply. Because rebuild currently consists of conservative per-object transactions rather than one global transaction, a throwing after listener is reported as a post-notification failure and cannot undo already committed safe repairs. |

`AfterMetadataRebuild` is notification-only and exposes action/report snapshots, not the materializer or ledger writer. Failed/vetoed rebuilds never emit it. This deliberately narrow seam keeps `ResolvedMetadataModel` semantic, keeps `metadata_materialization` operational, and leaves all schema ownership in `ResolvedSchemaMaterializer`, `DynamicSchemaManager`, and `RelationshipSchemaManager`.

Entity lifecycle snapshots contain entity identity, labels, table, enabled/audited state, settings and version. They do not contain `appId`; navigation and ACL remain independent capabilities.

## Rebuild boundary

`fluidweb:metadata:rebuild` is a dry run unless `--apply` is passed. It resolves metadata once, plans against PostgreSQL and the operational ledger, and may create missing entity tables, field attributes, managed indexes, DB-owned default layouts, and completely absent relationship storage. Dry-run does not mutate PostgreSQL or materialization state. Repeated apply is idempotent.

Field rebuild is storage-strategy-aware. A scalar field expects one attribute, a composite field may expect several, and a virtual field expects none. Completely absent known storage can be recreated; partial composite storage and unavailable extension-owned types are diagnostics, never deletion or guessed repair.

The safe materializer intentionally refuses table renames, removed field storage, incompatible type/nullability/dimension changes, changed relationship endpoints/types, partial/corrupt structures, and all implicit drops. When an externally owned definition disappears, its ledger state becomes `orphaned`; tables, columns, relationship storage, and data remain untouched for a future explicit extension-uninstall lifecycle. A blocked destructive change keeps the previous successful fingerprint/snapshot and is reported as pending rather than pretending the new desired definition was applied.

Relationship materialization is included because `RelationshipSchemaManager` accepts stable semantic/materialization identity plus resolved endpoint table names; it does not fundamentally require `metadata_entity.id`. DB-owned relationships retain their existing ids and persisted descriptors, while extension-owned descriptors live only in the operational materialization ledger.

This slice is a materialization foundation and does **not** declare Gate 1B complete. Remaining lifecycle work includes explicit uninstall/destructive migration approval, package enable/disable coordination, richer plan presentation, and reconciliation when an administrator overlay survives a temporarily unavailable base source (the semantic resolver currently rejects that overlay as a phantom before a resolved model can be produced; physical data is still left untouched).

The two-sided semantic relationship capability and its derived Field Type Contract v2 projections are documented in [relationship-metadata-capability.md](relationship-metadata-capability.md). Generated relation fields are runtime views, never shadow `metadata_field` definitions or independent materialization inputs.

See [Field Type Contract v2](field-type-contract-v2.md) for the capability and storage model introduced in Gate 1B.

See [Entity Record Policy v1](entity-record-policy-v1.md) for the resolved entity-level capability contract consumed by future generic-record services.

See [Query/select contract v1](query-select-contract-v1.md) for operator,
filter-tree, ordering, search-field, relationship-path, and stable serialized
query semantics. It is metadata validation only and introduces no SQL runtime.

See [Record processing and Record Domain Event contract v1](record-processing-and-domain-event-v1.md)
for entity-level processing phases, provider-key validation, deterministic
ordering, and the immutable consumer-neutral event envelope. It introduces no
record runtime, SQL execution, outbox, or event persistence.
