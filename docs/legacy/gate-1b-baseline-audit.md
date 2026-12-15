# Gate 1B baseline audit

Issue: [#22 — Reconcile roadmap with current metadata implementation](https://github.com/cristake007/FluidWeb/issues/22)

Audited baseline: `08d28bf3a0c819f21e3036e16aefe988247c77f0`
(`origin/main` and the issue branch starting HEAD on 2026-09-28).

This is an implementation audit, not evidence that Gate 1B is closed. It does
not claim record, query, file, formula, workflow or UI runtime behavior where
only a metadata descriptor exists.

## Accepted source-of-truth model

The implementation agrees with the architecture fixed by Issue #22:

- `ResolvedMetadataModel` is semantic desired state composed from ordered core,
  extension, database and administrator sources.
- `metadata_materialization` is operational state only; it is not a metadata
  source.
- relationship topology is canonical. `RelationshipMetadataProjector` derives
  disposable `relation-one` / `relation-many` fields; no shadow link fields are
  persisted.
- namespace discovery and validation are open-ended. A namespace does not need
  to appear in a central allow-list, and capability-specific validators are
  optional, tagged services.
- an extension manifest identifies a package; resolved metadata and tagged
  extension points describe its capabilities.
- entity definitions are global; navigation is a separate presentation concern.
  FluidWeb follows EspoCRM-style global entity metadata rather than an
  App/Workspace ownership model.

The accepted relationship and entity-policy baselines are commits
`bae3135171d70eb234267051b05f204b7d264be1` and
`66a5d7ad57e0dc2b9e7451d2a1729e65399de928` respectively.

## Evidence index

The matrices below use these short evidence references while still naming the
source class/method, test and documentation explicitly.

| Ref | Source/class/method | Test evidence | Documentation |
|---|---|---|---|
| N | `MetadataNamespaceRegistry::{resolve,names,inspect,snapshot}`, `FileMetadataSource::load`, `ResolvedMetadataBuilder::build`, `ResolvedMetadataValidator::validate`, `MetadataRegistry::{namespace,inspectNamespace,snapshot}` | `metadata-overlay-smoke.php`, `resolved-metadata-model-smoke.php`, `extension-registry-navigation-smoke.php` | `docs/metadata-engine.md` (source identity, open namespace discovery), `docs/extensions.md` (open-ended namespaces) |
| F | `FieldTypeRegistry::{coreDefinitions,validateDefinition,normalizeOptions,validateHandlers,validatePresentation}`, `CapabilityMetadataSource::load` | `metadata-field-capability-smoke.php`, `metadata-advanced-lifecycle-smoke.php` | `docs/field-type-contract-v2.md` |
| S | `FieldStorageStrategyRegistry`, `ScalarColumnStorageStrategy`, `CompositeColumnStorageStrategy`, `VirtualStorageStrategy`, `DynamicSchemaManager`, `ResolvedSchemaMaterializer` | `metadata-field-capability-smoke.php`, `resolved-schema-materialization-smoke.php`, `metadata-rebuild-smoke.php`, `metadata-drift-detection-smoke.php` | `docs/field-type-contract-v2.md`, `docs/metadata-engine.md` (rebuild boundary) |
| R | `RelationshipMetadataProjector::{project,canonicalRelationships}`, `RelationshipManager::{create,update,delete}`, `RelationshipSchemaManager`, `EntitiesMetadataValidator::validateRelated` | `relationship-metadata-capability-smoke.php`, `metadata-relationship-smoke.php` | `docs/relationship-metadata-capability.md` |
| H | `FieldHandlerRegistry::{assertReference,definitions}`, `FieldHandlerProviderInterface`, Symfony tag `fluidweb.field_handler_provider` | `metadata-field-capability-smoke.php` (unknown handler rejection and tagged provider coverage) | `docs/field-type-contract-v2.md` (handlers and deferred invocation) |
| L | `MetadataManager::{createField,updateField,deleteField}` and field events; `RelationshipManager::{create,update,delete}` and relationship events; `ResolvedMetadataValidator::validate` | `metadata-field-capability-smoke.php` (event ordering/rollback), `relationship-metadata-capability-smoke.php` (event ordering/rollback), `extension-registry-navigation-smoke.php` (validator ordering) | `docs/field-type-contract-v2.md`, `docs/relationship-metadata-capability.md`, `docs/extensions.md` |
| P | `EntityRecordPolicy::{normalize,validateReferences}`, `DatabaseMetadataSource::adaptEntityRecordPolicy`, `MetadataRegistry::entities` | `entity-record-policy-smoke.php` | `docs/entity-record-policy-v1.md` |
| C | `MetadataValidator::validate`, `MetadataRebuilder::rebuildSafe`, `MaterializationStateStore`, field `_storage` / `_fieldTypeSource` compatibility in `MetadataManager` | all rebuild/drift/materialization smoke tests, especially `metadata-field-capability-smoke.php` and `resolved-schema-materialization-smoke.php` | `docs/metadata-engine.md`, `docs/field-type-contract-v2.md` |

`No implementation` below means repository searches found no typed contract,
validator or test for the named capability. A generic namespace can preserve
arbitrary JSON (the `queryDefs` fixture proves that), but arbitrary JSON is not
counted as a capability contract.

## 1B.1 Generic metadata namespace registry — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Entity definitions | DONE — evidenced | N; `DatabaseMetadataSource::load`; `EntitiesMetadataValidator::validate`; resolved-model tests | None at namespace level. | — |
| Record definitions as a mandatory named namespace | SUPERSEDED | N and P show behavior can live in the resolved entity graph; Issue #22 requires an open namespace set. | Track the actual record contract under 1B.10/1B.11, not by predeclaring a namespace. | 1B.10/1B.11 |
| Field type definitions | DONE — evidenced | F; `CapabilityMetadataSource::load`; field capability tests/docs | Exposed as `capabilities.fieldTypes`, not a hard-coded filename requirement. | — |
| Relationship/link definitions | DONE — evidenced | R; relationship capability test/doc | Canonical definitions are nested in the `entities` graph and projected for consumers. | — |
| UI/client presentation as a mandatory named namespace | SUPERSEDED | F exposes presentation keys; open-ended N architecture | Presentation contracts belong to 1B.16 and later component registries. | 1B.16, Gate 2 |
| Query/select as a mandatory named namespace | SUPERSEDED | N composes the fixture `queryDefs`, but no query contract is inferred from it. | Typed query semantics remain under 1B.12. | 1B.12 |
| Dynamic logic as a mandatory named namespace | SUPERSEDED | Open-ended N architecture; no dynamic-logic validator/model exists. | Define the capability under 1B.13 without adding it to a central allow-list. | 1B.13 |
| Access/permission as a mandatory named namespace | SUPERSEDED | Open-ended N architecture; no Gate 1B access contract exists. | Permission metadata belongs to its access capability/gate. | Gate 6 |
| Dashboard/dashlet as a mandatory named namespace | SUPERSEDED | Open-ended N architecture; no dashlet contract exists. | Dashboard registry belongs to Gate 9. | Gate 9 |
| Workflow as a mandatory named namespace | SUPERSEDED | Open-ended N architecture; no workflow contract exists. | Workflow capability belongs to Gate 10. | Gate 10 |
| Extension-contributed arbitrary namespaces | DONE — evidenced | N; `ExtensionMetadataSource::load`; extension registry test proves `portalWidgets` | None. | — |
| Deterministic core → extensions → custom precedence | DONE — evidenced | `ResolvedMetadataBuilder::build`; resolved-model and overlay tests; metadata-engine docs | None. | — |
| Stable merge semantics | DONE — evidenced | `MetadataMergeEngine`, `MetadataIdentityPolicyRegistry`; overlay/resolved-model tests | None. | — |
| Namespace schema/version support | DONE — evidenced | `FileMetadataSource::load`, `ResolvedMetadataModel::inspect`; overlay test | None. | — |
| Actionable validation errors | DONE — evidenced | `FileMetadataSource`, `ResolvedMetadataValidator`, namespace validators; overlay and extension tests | Capability schemas still need their own validators when introduced. | Per capability |
| No central switch for extension definitions | DONE — evidenced | N and Symfony validator/provider tags; extension tests/docs | Extension PHP service loading remains a later extension lifecycle concern, not a namespace blocker. | Extension lifecycle |
| Registry/debug snapshot by namespace | DONE — evidenced | `ResolvedMetadataModel::{inspect,snapshot}`, `MetadataRegistry::snapshot`; overlay and lifecycle tests | None. | — |
| Transaction-safe future cache invalidation | OPEN | `MetadataRegistry::resolvedModel` performs fresh resolution; metadata-engine docs explicitly state no cache exists. No cache transaction test. | Define a cache boundary invalidated only after successful manager/materializer transactions. | Finalized write/lifecycle boundaries |

Roadmap correction: the stale central list was replaced with open-ended
namespace criteria and links to capability-owned sections.

## 1B.2 Field Type Contract v2 — DONE — evidenced

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Stable name, label, category, description | DONE — evidenced | F (`validateDefinition`); field capability test/doc | None. | — |
| Storage kind vocabulary | DONE — evidenced | `FieldTypeRegistry::STORAGE_KINDS`; field capability test/doc | A declared kind is not evidence of a concrete field type/runtime; those are tracked below. | — |
| Physical storage definition | DONE — evidenced | F/S; field capability and materialization tests | None for the contract. | — |
| Composite child/actual attributes | DONE — evidenced | `validateCompositeAttributes`; composite strategy/test/doc | None. | — |
| Parameters and parameter schemas | DONE — evidenced | `validateParameters`, `normalizeParameter`; extension QR descriptor test | None. | — |
| Defaults and normalization rules | DONE — evidenced | `normalizeOptions`, `normalizeFieldDefault`; field capability test | Runtime record-value normalization remains Generic Record work. | Gate 4 |
| Boolean capability map | DONE — evidenced | `FieldTypeRegistry::CAPABILITIES`; snapshot/capability tests | Execution remains consumer work. | Gate 4+ |
| Validator references | DONE — evidenced | F/H; unknown-handler test/doc | Invocation is deferred. | Gate 4 |
| Sanitizer/normalizer references | DONE — evidenced | F/H; field capability test/doc | Invocation is deferred. | Gate 4 |
| Persistence handler reference | DONE — evidenced | `FieldHandlerRegistry::CATEGORIES`, `validateHandlers`; test/doc | Invocation is deferred. | Gate 4 |
| Query/filter handler reference | DONE — evidenced | Same H contract; test/doc | Invocation is deferred. | 1B.12 then Gate 4 |
| Serializer/deserializer/value hook | DONE — evidenced | H categories `serialization`/`deserialization`; field contract doc | No runtime serializer binding yet, as intended for this metadata criterion. | Gate 4 |
| Duplication hook | DONE — evidenced | H category `duplication`; field contract doc | Invocation is deferred. | Gate 4 |
| Lifecycle hook/event references | DONE — evidenced | H category `lifecycle` plus L field events; rollback/event test | Record lifecycle is separate and open in 1B.11. | 1B.11 |
| Presentation keys | DONE — evidenced | `PRESENTATION_KEYS`, `validatePresentation`; QR descriptor test | Resolution/config remains 1B.16/Gate 2. | 1B.16, Gate 2 |
| Extension owner/source | DONE — evidenced | `validateDefinition` assigns `source`/`owner`; provider tests and docs | None. | — |

## 1B.3 Storage strategies — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Scalar column | DONE — evidenced | S; field capability/lifecycle tests | None. | — |
| Composite multi-column | DONE — evidenced | `CompositeColumnStorageStrategy`; field capability test/doc | None. | — |
| JSONB structured storage | DONE — evidenced | core `json`/`multienum` in `coreDefinitions`; PostgreSQL type mapping and tests | No typed object-vs-array semantic schema (1B.4). | — |
| Virtual/non-storable | DONE — evidenced | `VirtualStorageStrategy`; virtual field test/doc | None at storage level. | — |
| Relationship-backed field storage strategy | SUPERSEDED | R proves canonical topology → derived zero-column projections; accepted commit `bae3135…` | Replacement criterion is DONE: derived relationship projections must never become independent persisted field storage. Query/runtime remains open. | 1B.12, Gate 4 |
| File-reference-backed | OPEN | `file` is accepted only as a kind vocabulary; no registered compatible strategy/type/test. Field contract docs defer it. | Define reference ownership/materialization contract. | 1B.15 |
| Computed/generated no-writable-column | PARTIAL | `VirtualStorageStrategy::supportedKinds` accepts `computed`/`generated`; no core type, expression contract or dedicated test. Docs defer runtime. | Bind validated computed/generated definitions to 1B.14 semantics and test lifecycle/rebuild. | 1B.14 |
| Strategy-specific create/update/delete/validate/rebuild | DONE — evidenced | `FieldStorageStrategyInterface`, S; field capability/rebuild tests | Only registered concrete strategies are covered. | — |
| Compatible cross-strategy migration rules | DONE — evidenced | `FieldStorageMigrationInterface`, deterministic `FieldStorageMigrationRegistry`, `LegacyCurrencyToMoneyStorageMigration`; `safe-field-storage-migration-smoke.php`; field contract doc | Only explicitly registered pairs are supported; all others remain refused rather than guessed. | — |
| Refuse ambiguous/destructive changes | DONE — evidenced | `DynamicSchemaManager::alterField`, composite strategy; lifecycle/capability tests | None. | — |

## 1B.4 Core field type catalogue — PARTIAL

All DONE scalar entries below are defined by
`FieldTypeRegistry::coreDefinitions`, materialized through S, covered by
`metadata-advanced-lifecycle-smoke.php` and/or
`metadata-field-capability-smoke.php`, and documented in
`docs/field-type-contract-v2.md`. OPEN entries have no core definition or
semantic contract/test.

| Category | Acceptance item | Status | Evidence / gap | Dependency |
|---|---|---|---|---|
| Text | varchar | DONE — evidenced | F/S/tests/docs | — |
| Text | text | DONE — evidenced | F/S/tests/docs | — |
| Text | richtext / wysiwyg | DONE — evidenced | F; storage descriptor exists; renderer deferred | Gate 2 renderer |
| Text | password | OPEN | No implementation/test/doc contract. | secret policy |
| Text | slug | OPEN | No implementation/test. | query/uniqueness semantics |
| Numeric | int | DONE — evidenced | F/S/tests/docs | — |
| Numeric | bigint | DONE — evidenced | F/S/tests/docs | — |
| Numeric | float | OPEN | No core definition. | catalogue slice |
| Numeric | decimal | DONE — evidenced | F/S/tests/docs | — |
| Numeric | percentage | OPEN | No semantic type. | catalogue slice |
| Numeric | numeric ranges | OPEN | `core.numeric_range` is only a validator descriptor, not a range field type. | query/range contract |
| Money | money amount | OPEN | Only legacy scalar `currency` exists. | 1B.5 |
| Money | currency code | OPEN | No definition. | 1B.5 |
| Money | composite currency/money | OPEN | No definition. | 1B.5 + composite |
| Money | converted/derived currency metadata | OPEN | No definition/hook. | 1B.5 + 1B.14 |
| Choice | bool | DONE — evidenced | F/S/tests/docs | — |
| Choice | enum | DONE — evidenced | F/S/tests/docs | — |
| Choice | enum-int | OPEN | No definition. | catalogue slice |
| Choice | enum-float | OPEN | No definition. | catalogue slice |
| Choice | multi-enum | DONE — evidenced | F/S JSONB definition/tests/docs | — |
| Choice | checklist | OPEN | No semantic type/presentation contract. | 1B.16/Gate 2 |
| Choice | radio/select variants | OPEN | No component configuration/variant contract. | 1B.16/Gate 2 |
| Date/time | date | DONE — evidenced | F/S/tests/docs | — |
| Date/time | datetime | DONE — evidenced | F/S/tests/docs | — |
| Date/time | time | OPEN | No definition. | catalogue slice |
| Date/time | duration | OPEN | No definition. | query/formula semantics |
| Date/time | date range | OPEN | No composite/range definition. | query/range contract |
| Date/time | datetime range | OPEN | No composite/range definition. | query/range contract |
| Contact/web | email | DONE — evidenced | F/H/tests/docs | — |
| Contact/web | email multiple | OPEN | No definition. | multi-value/query contract |
| Contact/web | phone | DONE — evidenced | F/S/H and `metadata-field-capability-smoke.php`; validation plus ordered trim/semantic normalization descriptors | Runtime invocation and instance numbering policy remain Gate 4. |
| Contact/web | phone multiple | OPEN | No definition. | multi-value/query contract |
| Contact/web | URL | DONE — evidenced | F/H/tests/docs | — |
| Contact/web | URL multiple | OPEN | No definition. | multi-value/query contract |
| Structured | JSON object | OPEN | Generic JSONB does not constrain object shape. | typed JSON schema |
| Structured | JSON array | OPEN | Generic JSONB does not constrain array shape. | typed JSON schema |
| Structured | key/value | OPEN | No definition. | typed JSON schema |
| Identity | autoincrement / sequence | OPEN | No definition/materialization policy. | identity/schema policy |
| Identity | UUID | OPEN | No definition. | identity policy |
| Identity | ULID | OPEN | Record table ids are strings, but no ULID field type exists. | identity policy |
| Composite | address | DONE — evidenced | F/S core `address`; `composite-field-contract-smoke.php`; field/query contract docs | UI components remain Gate 2. | Gate 2 |
| Composite | person name | DONE — evidenced | F/S; field capability test/doc | — |
| Composite | geo point | OPEN | No definition/query semantics. | spatial/query policy |
| Relationship | persisted link / link one / link multiple wording | SUPERSEDED | R and relationship doc establish canonical topology plus projections; use replacement rows below. | — |
| Relationship | singular `relation-one` projection | DONE — evidenced | R; relationship capability test/doc; query execution deferred. | 1B.12/Gate 4 |
| Relationship | plural `relation-many` projection | DONE — evidenced | R; relationship capability test/doc; query execution deferred. | 1B.12/Gate 4 |
| Relationship | parent/polymorphic | OPEN | Projector requires one concrete endpoint and schema manager has four fixed physical types. | polymorphic contract slice |
| Relationship | foreign/`related` projection | DONE — evidenced | `EntitiesMetadataValidator::validateRelated`; relationship capability test/doc; query execution deferred. | 1B.12/Gate 4 |
| Files | file | OPEN | No definition/strategy. | 1B.15 |
| Files | files / attachment multiple | OPEN | No definition/strategy. | 1B.15 |
| Files | image | OPEN | No definition/strategy. | 1B.15 |
| Files | images | OPEN | No definition/strategy. | 1B.15 |
| Visual | color | OPEN | No definition. | catalogue + 1B.16 |
| Visual | rating | OPEN | No definition. | catalogue + 1B.16 |
| Visual | progress | OPEN | No definition. | catalogue + 1B.16 |
| Codes | barcode | OPEN | No core definition. | catalogue + 1B.16 |
| Codes | QR code | OPEN | Test-only extension provider proves extensibility, not a core QR type/runtime. | extension/core catalogue decision |
| Codes | Data Matrix | OPEN | No definition. | extension candidate |
| Advanced | formula | OPEN | No definition. | 1B.14 |
| Advanced | computed | OPEN | Kind vocabulary alone is insufficient. | 1B.14 |
| Advanced | rollup/aggregate | OPEN | No definition/query dependency model. | 1B.12 + 1B.14 |
| Advanced | generated sequence | OPEN | No definition. | 1B.14 + schema policy |
| Advanced | encrypted/secret | OPEN | No definition/key/storage policy. | security design |
| Advanced | IP/MAC | OPEN | No definitions. | catalogue slice |
| Advanced | country/language/locale/timezone | OPEN | No semantic definitions. | catalogue/localization slice |

Roadmap correction: old `link`/`link one`/`link multiple` wording is explicitly
superseded by checked singular/plural projections, and the already tested
`related` projection is checked.

## 1B.5 Semantic currency — OPEN

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Amount + currency code | OPEN | F defines only legacy scalar `currency`; field capability test preserves it; field contract docs explain compatibility. | New distinct semantic money definition required. | Composite contract (done) |
| Configurable precision/scale | OPEN | Legacy amount supports it, but no amount+code semantic field exists. | Apply it to the new semantic type. | Money definition |
| Allowed/default currencies | OPEN | No contract/test. | Currency option schema. | Money definition |
| Min/max validation | OPEN | Generic handler key exists, but no money type binds/validates it. | Money parameters/handlers. | Money definition + H |
| Conversion hooks | OPEN | No contract/test. | Provider/rate/conversion hook metadata. | Money definition |
| Derived converted values | OPEN | No contract/test. | Computed dependency and currency conversion metadata. | 1B.14 + conversion hooks |
| List/filter/sort semantics | OPEN | No money query contract/doc. | Define amount/code operator and ordering behavior. | 1B.12 |

## 1B.6 Composite fields — DONE — evidenced

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Stable child naming | DONE — evidenced | `CompositeColumnStorageStrategy::childColumnName`; field capability test/doc | None. | — |
| Validation/rebuild of children | DONE — evidenced | S; field capability and drift/rebuild tests | None. | — |
| Transactional safe rename/delete | DONE — evidenced | `CompositeColumnStorageStrategy::{update,delete}` through `MetadataManager`; field capability test | None. | — |
| Layout reference plus query/search child resolution | DONE — evidenced | `LayoutManager` keeps the semantic field; `QuerySelectValidator` resolves normalized actual attributes; `composite-field-contract-smoke.php`; query contract doc | Query execution remains deferred. | Gate 4 |
| Extension-defined composite types | DONE — evidenced | F/S tagged provider contract and extension-owned composite materialization in `composite-field-contract-smoke.php`; field contract doc | Installed-package PHP service loading remains extension lifecycle work. | Extension lifecycle |

The combined layout/query and extension-defined criteria are now closed by one
end-to-end database-backed proof. Installed extension package lifecycle and
query execution remain later gates and do not weaken this metadata contract.

## 1B.7 Relationship metadata contract — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Both-side names/display semantics | DONE — evidenced | R; relationship capability test/doc | None. | — |
| Generated link-field definitions | DONE — evidenced | `RelationshipMetadataProjector::field`; relationship test | None at metadata projection level. | — |
| Relation-backed field metadata | DONE — evidenced | F/R; relationship test/doc | Runtime querying/linking deferred. | 1B.12/Gate 4 |
| Create/select/unlink hints | DONE — evidenced | projector endpoint normalization; relationship test/doc | ACL/runtime intersection deferred. | Gate 4/6 |
| Max-count/required semantics | DONE — evidenced | projector count validation; relationship test/doc | Runtime enforcement deferred and documented. | Gate 4 |
| On-delete/update metadata | DONE — evidenced | projector and `RelationshipSchemaManager`; relationship tests/docs | `onUpdate` is intentionally only `NO ACTION` today. | explicit future engine work |
| Relationship lifecycle events | DONE — evidenced | L/R; event rollback/order test/doc | Extension PHP loading is later. | Extension lifecycle |
| Self relations | DONE — evidenced | R; relationship test/doc | None. | — |
| Polymorphic parent representability | OPEN | `RelationshipMetadataProjector::normalize` requires concrete endpoints; `RelationshipSchemaManager::TYPES` has four non-polymorphic types; docs explicitly defer it. | Define target set/discriminator/projection/query contract without replacing canonical topology. | 1B.12 query semantics |

## 1B.8 Validators, sanitizers and processors — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Validator registry/contract | DONE — evidenced | H; unknown-handler test/doc | Runtime invocation deferred. | Gate 4 |
| Sanitizer registry/contract | DONE — evidenced | H; test/doc | Runtime invocation deferred. | Gate 4 |
| Persistence processor registry/contract | DONE — evidenced | H category `persistence`; test/doc | Runtime invocation deferred. | Gate 4 |
| Query/filter processor registry/contract | DONE — evidenced | H category `query`; test/doc | Runtime invocation deferred. | 1B.12/Gate 4 |
| Serializer/deserializer registry/contract | DONE — evidenced | H categories; test/doc | Runtime invocation deferred. | Gate 4 |
| Unknown keys fail during metadata validation | DONE — evidenced | `assertReference`/`validateHandlers`; field capability test | None. | — |
| Tagged extension contribution | PARTIAL | `FieldHandlerProviderInterface` and `services.yaml` define the tag, but no positive handler-provider test exists and extension package PHP services are not loaded. | Prove provider discovery/duplicate/category behavior and connect it to the approved extension service-loading boundary. | Extension lifecycle |
| Required/length/range/email/URL/enum/trim examples | DONE — evidenced | `FieldHandlerRegistry::$definitions`; core field bindings; field capability test/doc | None at descriptor level. | — |
| Basic phone normalization/validation example | DONE — evidenced | Core `phone` binds `core.phone` validation and ordered `core.trim`/`core.phone_normalize` sanitation; field capability test/doc | Runtime invocation and instance numbering policy remain deferred. | Gate 4 |

Handler contribution remains unchecked until positive tagged-provider and
installed-extension service-loading evidence exists.

## 1B.9 Lifecycle events and extension hooks — DONE — evidenced

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| App create/update/delete events | SUPERSEDED — Issue #29 complete | Entities are global and the App ownership runtime/schema/UI have been removed. | App lifecycle is not a platform contract. | — |
| Entity create/update/delete events | DONE — evidenced | `MetadataManager::{createEntity,updateEntity,deleteEntity}`; typed entity events; lifecycle-event smoke test/docs | None. Metadata, layouts and PostgreSQL transactional DDL share the existing manager boundary. | — |
| Field create/update/delete events | DONE — evidenced | L; field capability rollback/order test/doc | None. | — |
| Relationship create/update/delete events | DONE — evidenced | L/R; relationship rollback/order test/doc | None. | — |
| Layout save/delete events | DONE — evidenced | `LayoutManager::{save,delete}` and manager-owned save paths; typed layout events; lifecycle-event smoke test/docs | None. Delete requires the loaded version; save supports expected-version checks and always increments version. | — |
| Final-graph validation extension point | DONE — evidenced | `MetadataNamespaceValidatorInterface`, `ResolvedMetadataValidator`; extension validator ordering test/docs | None at metadata validation level. | — |
| Rebuild extension hooks | DONE — evidenced | `BeforeMetadataRebuild` and `AfterMetadataRebuild` in `MetadataRebuilder`; lifecycle-event smoke test proves zero-effect veto, failed-rebuild suppression, dry-run/commit distinction and idempotence; docs describe the deliberately narrow boundary | None for 1B.9. Post-commit notification failure is reported but cannot undo already committed per-object safe repairs. | — |
| Rule set: rollback, deterministic ordering, diagnosable ownership | DONE — evidenced | Field/relationship tests plus `metadata-lifecycle-events-smoke.php`; Symfony priority ordering and event-dispatcher diagnostics; metadata-engine event matrix | Extension package PHP service loading remains intentionally out of scope; it must later use these same typed Symfony events. | Extension lifecycle |

Roadmap correction: the former combined rebuild/validation line remains split;
validation and the deliberately narrow, transaction-safe rebuild seam are now
independently checked. The former App lifecycle requirement is superseded by
the EspoCRM-parity global-entity model implemented in Issue #29.

## 1B.10 Entity capability definitions — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Default sort | DONE — evidenced | P; policy test/doc | Runtime sorting deferred. | Gate 4 |
| Display/primary field | DONE — evidenced | P; policy test/doc | Runtime display deferred. | Gate 4/5 |
| Text-search fields | OPEN | No property in `EntityRecordPolicy`; no validator/test. | Typed field references. | 1B.12 |
| Full-text capability | OPEN | Field-type boolean exists, but entity column/config contract does not. | Entity policy and index/query semantics. | 1B.12 |
| Status semantics | OPEN | No property/validator/test. | Define field/state contract. | Entity policy |
| Duplicate-check | OPEN | No property/validator/test. | Define rules/field sets/processors. | 1B.11/1B.12 |
| Optimistic record concurrency capability | DONE — evidenced | P normalizes it; policy test/doc | No runtime version enforcement yet. | Gate 4 |
| Soft-delete policy | DONE — evidenced | P; policy test/doc | No columns/runtime yet. | Gate 4 |
| Audit capability | DONE — evidenced | P plus database legacy adaptation; policy test/doc | Audit consumer/runtime deferred. | Gate 4/11 |
| Stream capability | DONE — evidenced | P; policy test/doc | Stream consumer/runtime deferred. | Gate 4/11 |
| Entity audit/stream defaults | DONE — evidenced | `EntityRecordPolicy::normalize` defaults both to `enabled=false`; policy test/doc | None at representation level. | — |
| Independent field audit/stream flags | OPEN | Field definitions/capability map do not expose independent per-field policy. | Typed field policy and validation. | Audit/stream event contract |
| View modes | OPEN | No entity policy property/registry. | Capability keys and configuration contract. | Gate 2/5 |
| Record processors/hooks | OPEN | No entity record-processor property. | 1B.11 contract. | 1B.11 |
| Import/export hints | DONE — evidenced | P; policy test/doc | Executors deferred. | Later import/export |

Roadmap correction: the already normalized and tested entity-level
`audit.enabled` / `stream.enabled` defaults are checked.

## 1B.11 Record definitions and processors — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Create/update input filters | OPEN | No record processor model/class/test/doc. | Typed, open-ended processor references. | H/F foundation |
| Output filters | OPEN | No implementation. | Same. | H/F foundation |
| Before/after record CRUD hooks | OPEN | Field metadata events are not record events. | Deterministic record hook contract. | Generic Record transaction boundary |
| Read/list loaders | OPEN | No implementation. | Typed loader contract. | 1B.12 |
| Select/query appliers | OPEN | Field query handler keys do not define record-level appliers. | Typed applier contract. | 1B.12 |
| Duplication processors | OPEN | Field duplication handler category is not a record processor contract. | Record-level ordered processor model. | Record definition model |
| Mass-update descriptions | PARTIAL | Field type capability `massUpdatable` exists; no record-level operation/processor definition. | Define record operation policy and applicable fields/processors. | Record definition model |
| Event id/type | OPEN | Only ROADMAP prose; no record domain event class/test/doc. | Open-ended envelope contract. | Generic Record transaction decision |
| Occurred-at, actor, source | OPEN | No implementation. | Envelope actor/source types. | Authentication/user source model |
| Entity identity and record id | OPEN | No implementation. | Envelope identity contract. | Record identity decision |
| Payload/changed fields | OPEN | No implementation. | Safe payload/change contract. | Field serialization/personal-data policy |
| Correlation id | OPEN | No implementation. | Envelope tracing contract. | Event envelope |
| Extension-defined event types | OPEN | No implementation. | Open event-type registry/envelope; no central switch. | Event envelope + extension hooks |

The SQL/outbox schema correctly remains unfrozen until the Generic Record
transaction boundary is decided. That deliberate deferral does not count as a
completed metadata event contract.

## 1B.12 Query/select definitions — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Operators by field type | OPEN | No operator schema in F; arbitrary `queryDefs` overlay fixture has no validator/consumer. | Typed operator registry and field-type bindings. | F/H |
| Sortable/filterable/searchable declarations | DONE — evidenced | `FieldTypeRegistry::CAPABILITIES`; field capability/snapshot tests/docs | Execution deferred. | Gate 4 |
| Text-filter behavior | OPEN | No contract/test. | Define matching/case/locale behavior. | Operator registry |
| Foreign/relation query semantics | PARTIAL | R exposes target/cardinality and explicit `queryExecution=deferred`; no operators/handler/execution contract. | Define joins/traversal/operators and bounded related projections. | Operator registry + R |
| Full-text columns/capability | PARTIAL | Field types expose `fullTextSearchable`; no entity column/index/query definition. | Entity field set, indexing and query semantics. | 1B.10 search policy |
| Query processor references | DONE — evidenced | H category `query`, F `validateHandlers`; unknown-handler test/doc | Record/entity appliers remain 1B.11. | 1B.11 |
| Saved-search compatibility | OPEN | No normalized filter/query AST. | Define stable serializable query/filter model. | Operators + dynamic condition AST alignment |

Roadmap correction: declaration capabilities and query handler references are
checked; they are not described as executable querying.

## 1B.13 Dynamic logic — PARTIAL

Dynamic Logic contract v1 is normalized in the resolved field/layout graph,
validated through `DynamicLogicMetadataNormalizer` / `DynamicLogicValidator`,
and described in `docs/dynamic-logic-contract-v1.md`. Field rename/delete
preflight resolves the complete contribution stack; administrator-owned rename
references are updated transactionally, while surviving administrator delete
references and immutable file/extension references fail before DDL with
provenance diagnostics. Evaluation and the two explicitly deferred operator
families remain open.

| Acceptance item | Status | Gap | Dependency |
|---|---|---|---|
| `visibleIf` | DONE — evidenced | Versioned field and layout-node descriptors; focused smoke coverage. | Runtime evaluation deferred. |
| `requiredIf` | DONE — evidenced | Versioned field descriptor and resolved-reference validation. | Server-side enforcement belongs to the record runtime. |
| `readOnlyIf` | DONE — evidenced | Versioned field descriptor and resolved-reference validation. | Server-side/UI enforcement deferred. |
| `optionsIf` | DONE — evidenced | Ordered rule model validates choice compatibility and catalogue membership. | UI filtering deferred. |
| AND / OR / NOT | DONE — evidenced | Canonical group/not nodes with depth and node-count bounds. | Evaluation deferred. |
| equals / not-equals | DONE — evidenced | Delegates to query/select v1 operator and value validation. | Evaluation deferred. |
| greater/less | DONE — evidenced | Query/select field-family compatibility is authoritative. | Evaluation deferred. |
| contains / in / not-in | DONE — evidenced | Query/select field/operator/value-shape validation is reused. | Evaluation deferred. |
| empty / not-empty | DONE — evidenced | Value-free query/select semantics are reused. | Evaluation deferred. |
| changed / unchanged | DONE — evidenced | Value-free direct-field predicates describe record context without claiming tracking. | Previous/current record runtime deferred. |
| relative date | OPEN | Clock/timezone semantics. | AST + localization/time policy |
| relation-aware conditions | OPEN | Bounded relationship traversal. | R + 1B.12 |

## 1B.14 Formula/computed metadata — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Expression/AST | OPEN | No implementation; field contract docs defer formulas. | Safe declarative AST. | Field reference model |
| Function registry | OPEN | No interface/tag/validator. | Typed extension-friendly registry. | AST |
| Type/return type | OPEN | No formula definition. | Static type contract. | AST + field types |
| Dependencies | OPEN | No dependency metadata/validation. | Field/relation dependency graph. | AST + R |
| Read-only/generated semantics | PARTIAL | F has `readOnly` and computed/generated kind vocabulary; S can own zero columns. No computed field definition binds these semantics. | Define and validate computed/generated field descriptors. | AST/type contract |
| Validate fields/functions | OPEN | No validator. | Final-graph reference/function validation. | AST + function registry |
| Extension functions | OPEN | No provider interface/tag. | Extension function contract. | Function registry |

## 1B.15 File field metadata — PARTIAL

`FieldTypeRegistry::STORAGE_KINDS` contains `file`, which reserves vocabulary
only. `FieldStorageStrategyRegistry` has no compatible file strategy, no core
file/image type exists, and `docs/field-type-contract-v2.md` explicitly defers
files.

| Acceptance item | Status | Gap | Dependency |
|---|---|---|---|
| Single/multiple file/image semantic types | OPEN | Type/cardinality definitions and tests. | File metadata contract |
| MIME/extensions | OPEN | Typed allow-list parameters/validation. | File type definitions |
| Max file size | OPEN | Typed size policy. | File type definitions |
| Max count | OPEN | Cardinality policy. | Multiple-file definition |
| Preview capability | OPEN | Capability/presentation contract. | 1B.16 |
| Public/private/access hints | OPEN | Access policy vocabulary. | Gate 6 boundary |
| Storage-provider key | OPEN | Provider registry/reference validation. | Future file service seam |
| Relationship/reference strategy | OPEN | Reference ownership/materialization contract. | File types + storage strategy |

## 1B.16 Presentation component keys — PARTIAL

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| List key | DONE — evidenced | F `PRESENTATION_KEYS`/`validatePresentation`; QR test/doc | Resolver deferred. | Gate 2 |
| Detail key | DONE — evidenced | Same. | Resolver deferred. | Gate 2 |
| Edit key | DONE — evidenced | Same. | Resolver deferred. | Gate 2 |
| Search key | DONE — evidenced | Same. | Resolver deferred. | Gate 2 |
| Formatter key | DONE — evidenced | Same. | Resolver deferred. | Gate 2 |
| Optional component configuration | DONE — evidenced | F accepts legacy strings or deterministic `{component, options}` descriptors; field capability test and field contract doc cover compatibility and invalid data | Component resolution and component-specific schemas remain deferred. | Gate 2 |

## 1B.17 Compatibility, migration and introspection — DONE — evidenced

| Acceptance item | Status | Source / test / docs | Gap | Dependency |
|---|---|---|---|---|
| Existing 1A metadata readable | DONE — evidenced | F legacy adapter and `MetadataManager` storage fallback; field capability test/docs | None. | — |
| Scalar currency migration decision | DONE — evidenced | F keeps `currency`; the explicit legacy-currency → semantic-money handler and focused migration test preserve amounts and require a declared currency | Downgrade and other migration pairs require their own handlers. | — |
| Metadata/schema version inspectable | DONE — evidenced | N `inspect`; overlay test/docs | None. | — |
| Full field definitions in snapshots | DONE — evidenced | `MetadataRegistry::snapshot`; advanced lifecycle test/docs | None. | — |
| Unknown types/strategies/handlers/parameters explained | DONE — evidenced | F/H/S validation; field capability tests | None. | — |
| Strategy-aware safe rebuild | DONE — evidenced | C/S; rebuild/drift/capability tests/docs | Cross-strategy migration remains separately open. | — |
| Extension removal is diagnosable/non-silent | DONE — evidenced | materialization orphan states; extension and materialization tests/docs | Destructive uninstall remains later. | Extension lifecycle |
| Unknown extension type preserves data as orphan | DONE — evidenced | `MetadataValidator`, `_storage` ownership; field capability test/docs | None. | — |

## Gate 1 parity audit target — PARTIAL

`docs/field-type-contract-v2.md` and
`docs/relationship-metadata-capability.md` contain focused comparisons against
EspoCRM commit `4c2d735ea5b038245a0a9bf73a3718688b7b0d37`. They cover field descriptors,
composites, virtual fields, handler references, relationship links and related
projections. That is useful evidence, but it is not the required complete Gate
1 capability matrix.

The parity audit remains open for files/attachments, entity-manager hooks,
record processors, query/select definitions, dynamic logic, formula
extensibility, and the integrated rebuild/validation/upgrade conclusion. It
must classify every difference as equivalent-different,
deferred-but-representable, deliberate non-goal, or blocking. No current
document demonstrates that no remaining foundation gap would force redesign.

## Duplicated and overlapping criteria

- 1B.1's old named capability list duplicated 1B.10–1B.16 and later gates. The
  open-ended resolver is the namespace criterion; capability sections own
  schemas and validators.
- 1B.2 handler keys and 1B.8 handler registries are two halves of one contract:
  field types reference keys; the registry validates definitions. Runtime
  invocation is not implemented.
- 1B.2 query capability/handler fields overlap 1B.12. The former provides
  declarations and references; 1B.12 still needs operators and query semantics.
- 1B.3 relationship-backed storage and 1B.4 link types duplicated 1B.7. The
  accepted replacement is canonical relationship topology with derived
  projections, not persisted shadow fields.
- 1B.10 audit/stream capability bullets overlap its explicit default-policy
  bullet. Both are evidenced by one `EntityRecordPolicy` contract; field-level
  independence remains open.
- 1B.11 duplication/mass-update processor descriptions overlap field-level
  handler/capability declarations in 1B.2. Record-level orchestration remains
  open.
- 1B.14 computed/generated storage overlaps 1B.3. Zero-column storage vocabulary
  is present, but formula/dependency semantics are not.
- 1B.15 file storage kind overlaps 1B.3. Vocabulary is not a file metadata or
  file-reference strategy.
- 1B.16 keys overlap the presentation portion of 1B.2. Keys are done;
  component configuration and UI resolution are not.

## Dependency-ordered remaining slices

These are proposed issue boundaries, not implementation performed by this
audit. Each slice should keep execution explicitly deferred where its consumer
does not yet exist.

1. **Complete cross-cutting metadata behavior contracts.** Add the missing
   phone handler descriptors and app/entity/layout/rebuild lifecycle surfaces;
   retain manager transactions and schema safety as the only mutation path.
2. **Query/select capability model.** Define field-type operators, normalized
   filter/query AST, text/full-text/entity search configuration, relationship
   traversal semantics and saved-search compatibility. This is required before
   record list/query consumers and before composite/related query claims.
3. **Record definition and domain-event metadata contract.** Define ordered
   record processors/loaders/appliers and the open event envelope without
   freezing an event-store/outbox schema. Align entity search, status,
   duplicate-check, field audit/stream and record-operation policies.
4. **Dynamic-logic AST.** Define validated condition nodes and field/layout
   properties, reusing compatible operator/type semantics from slice 2 and
   record change context from slice 3.
5. **Formula/computed foundation.** Define expression AST, type/dependency
   validation and extension function registry, then bind computed/generated
   field types to the existing zero-column strategy. Do not add an evaluator.
6. **File metadata foundation.** Define single/multiple file/image types,
   validation/access/provider hints and reference ownership strategy. Do not
   implement upload/storage runtime.
7. **Semantic money and remaining foundational catalogue types.** Introduce a
   distinct amount+currency contract and conversion hooks without mutating
   legacy scalar `currency`; add only catalogue types whose semantics and
   query/presentation dependencies are now defined.
8. **Polymorphic-parent representation.** Extend canonical relationship
   topology with target-set/discriminator metadata and bounded query semantics;
   do not introduce persisted link shadows.
9. **Explicit compatible-strategy migration framework.** After strategy shapes
   are stable, define reviewed transitions, dry-run/data conversion, optimistic
   versioning, rollback and destructive approval. Ordinary edits must continue
   rejecting ambiguous transitions.
10. **Transaction-aware metadata caching, if needed.** Add it only behind the
    resolved registry after all write/rebuild commit boundaries are explicit;
    prove rollback cannot publish stale/new cache state.
11. **Gate 1 integration, upgrade and EspoCRM parity audit.** Run fresh and
    upgrade coverage across all strategy families and extension definitions,
    then produce the complete parity matrix. Only independent review of that
    evidence can decide whether Gate 1B closes.

The Generic Record Engine is deliberately not in this list until slices 2 and
3 provide the query, record and event foundations it must consume.

## Architectural contradictions found

No implementation was found that contradicts the accepted semantic source of
truth, materialization-ledger boundary or canonical relationship topology.
The contradictions were in tracking/wording:

1. the old 1B.1 named-namespace checklist implied a central capability list;
2. 1B.3/1B.4 implied independently persisted relationship-backed fields;
3. the checked 1B.6 layout/query statement exceeded its evidence;
4. generic handler/storage vocabularies could be misread as runtime support for
   record processing, querying, computed fields or files;
5. the parity target had focused notes but no complete Gate 1 matrix.

The ROADMAP changes reconcile only those tracking contradictions. Gate 1B
remains in progress.
