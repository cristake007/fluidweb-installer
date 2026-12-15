# FluidWeb Roadmap

This roadmap is the working product plan for FluidWeb. It is intentionally **gate-based**: we finish and harden one core capability before moving to the next dependent capability.

The goal is not to accumulate screens. The goal is an EspoCRM-style customizable business platform where an administrator can define substantial business behavior without writing PHP, Twig, JavaScript or SQL.

`AGENTS.md` remains the architecture contract. This file tracks implementation order, maturity, parity targets and exit criteria.

## Product north star

FluidWeb should reach **functional capability comparable to EspoCRM's platform/customization layer and then exceed it where useful**, without becoming a generic low-code application builder or a CRM-specific product.

EspoCRM is a permanent benchmark for architecture, metadata capabilities, Entity Manager, relationships, layouts, record behavior, access control, dashboards, workflows and extensions. We do not declare a FluidWeb subsystem mature merely because a minimal version works; before closing a gate we compare the relevant capability against EspoCRM and document deliberate gaps.

Parity does **not** require copying EspoCRM's internal architecture or naming. FluidWeb should use the best fit for Symfony, PostgreSQL, Doctrine DBAL and its own extension model.

Direct reuse of third-party code is allowed only when its license is compatible with FluidWeb's chosen licensing/distribution model and attribution obligations are satisfied. EspoCRM's main application is AGPL and remains reference-only under the current engineering contract. If we ever decide to incorporate AGPL application code directly, that must be an explicit project-level licensing decision, not an incidental implementation shortcut.

## Status legend

- ✅ **Done** — mature foundation with tests and parity audit; normal maintenance only.
- 🟡 **In progress** — working subset exists but important platform capabilities are missing.
- ⬜ **Planned** — not started or only schema/placeholders exist.
- 🔒 **Blocked** — intentionally waits for an earlier gate.

## Product decisions

- FluidWeb core contains no default business application.
- Entity definitions are global. Navigation is a separate presentation/navigation concern.
- FluidWeb follows EspoCRM-style global entity metadata rather than an App/Workspace ownership model.
- Entity Manager should provide at least the useful generic capabilities of EspoCRM's Entity Manager, without CRM-specific entity assumptions.
- Field types are platform capabilities, not merely SQL column aliases.
- Complex field types must be possible without modifying Entity Manager or hard-coding one-off behavior in core.
- Extensions must be able to contribute metadata, field types, handlers, UI components, dashboards, workflow capabilities and optional services without editing core.
- Complex business orchestration belongs in n8n. FluidWeb will provide strong native record automation plus a first-class n8n/webhook bridge rather than recreating a general integration engine.
- Dashboards are built from reusable dashlets/widgets and are configurable per user/team where appropriate.
- `/__ui__/` is an internal component gallery, not an end-user builder. All platform screens reuse the same central UI component layer.
- Normal application updates use the installed `command.sh upgrade`; the installer is for initial installation and infrastructure changes.
- No gate is closed only because tests pass. Tests, source review, runtime verification and parity review are all required where relevant.

---

# 0. Runtime and installation foundation — ✅ Done

Current foundation:

- Symfony runtime on PHP 8.4 container runtime.
- PostgreSQL.
- Docker runtime.
- Installer-managed Nginx and external-webserver modes.
- HTTP, Let's Encrypt and own-certificate modes.
- Initial administrator setup.
- Generated runtime command script and health checks.
- Image-based upgrade flow with configuration/data preservation and PostgreSQL backup.
- CI smoke-tests the real Symfony/PostgreSQL stack.

This section is not feature-complete forever, but it is mature enough not to block platform-core work.

---

# Gate 0B — Repository, Release & Installer Maturity — 🟡 In progress — CURRENT HARDENING GATE

FluidWeb uses an image-based production architecture: GitHub Actions builds the
application image, publishes it to `ghcr.io/cristake007/fluidweb`, and the
official Espo-derived installer deploys it with PostgreSQL 18. Production hosts
do not require a Git checkout. Repository Compose files remain available for
source-building local development and metadata integration tests.

## 0B.1 Image/repository reproducibility and runtime operations — current infrastructure task

- [x] Keep the Symfony application deliberately under `app/` and keep repository/deployment concerns at the root.
- [x] Commit `app/composer.lock`, validate it strictly and install dependencies reproducibly with PHP 8.4.
- [x] Never run `composer update` during runtime startup.
- [x] Build and publish the production application image through GitHub Actions.
- [x] Select the Espo-derived installer as FluidWeb's single official installer.
- [x] Deploy PostgreSQL 18, FluidWeb and the selected HTTP frontend mode without requiring a production Git checkout.
- [x] Preserve installer-managed configuration, persistent data and database backups across reruns and image upgrades.
- [x] Refresh the image-owned public volume so obsolete assets do not survive image upgrades.
- [x] Cover dependency locking, image construction, installer reruns, runtime readiness and supported Compose modes in CI.
- [x] Retain repository Compose and development Docker tooling for local source builds without coupling them to production deployment.

## 0B.2 Update/restore/rollback/release distribution — 🟡 In progress

- [x] Use image pull and Compose recreation through the generated `command.sh` for production updates.
- [x] Retain the Espo-derived installer backup/restore and PostgreSQL import/export operations.
- [x] Publish the production container image through the GHCR workflow.
- [ ] Publish versioned installer release bundles alongside versioned container images.
- [ ] Add checksums and signatures where applicable to the selected release artifacts.
- [ ] Document migration of any remaining legacy installations to the official image-based installer.

Gate 0B is not complete. Gate 0B.2B still owns versioned installer bundles,
versioned image release policy, checksums/signatures, legacy-installation
migration guidance and the final Gate 0 parity/architecture audit. The selected
production architecture itself is no longer provisional.

---

# 1. Metadata Engine — 🟡 In progress

The Metadata Engine is the permanent capability model underneath Entity Manager, Generic Record Engine, Layouts, Access, Dashboards, Workflows and Extensions. It must be expressive enough that later layers do not require redesigning metadata storage every time a richer feature appears.

## 1A. Metadata Storage & Schema Engine — ✅ Done

The first maturity slice is complete and remains the stable base for Gate 1B.

Implemented foundation:

- Metadata registry service.
- Core → extensions → custom metadata source precedence.
- Stable `id` / `name` merge semantics for declarative overrides.
- Database metadata tables for entities, fields, relationships and layouts.
- Global entity lifecycle with no App/Workspace ownership; the legacy App model was removed by Issue #29.
- Physical PostgreSQL table creation for dynamic entities.
- Field create/update/rename/delete with coordinated metadata + DDL behavior.
- Required/nullability/default/unique/index behavior.
- Controlled type, length, precision and scale changes.
- Explicit approval + metadata version protection for destructive changes.
- Optimistic concurrency on destructive field/entity/relationship operations.
- Registry-driven scalar field types.
- Relationship storage for many-to-one, one-to-many, one-to-one and many-to-many, including self relationships.
- Foreign keys, indexes, uniqueness and on-delete behavior.
- Base layout metadata for list/detail/edit/search/related.
- Resolved entity definition containing fields, relationships and layouts.
- Metadata validation.
- Metadata/schema drift detection.
- Safe dry-run rebuild and idempotent safe repair.
- Integration coverage against PostgreSQL.

This means FluidWeb has a reliable **schema engine**, but not yet the final metadata capability model.

## 1B. Metadata Capability Model — 🟡 In progress

### Why Gate 1 remains open

The current Field Type Registry still assumes that most fields map directly to one DBAL/PostgreSQL column. That is insufficient for EspoCRM-level or better customization.

FluidWeb must support field types that are:

- scalar/stored;
- composite/multi-attribute;
- virtual/non-storable;
- relationship-backed;
- file-backed;
- computed/derived;
- generated;
- externally handled by an extension.

The Metadata Engine does not need to execute every future behavior now, but it must be able to **describe it declaratively and bind it to typed handlers** without redesigning the schema later.

### 1B.1 Generic metadata namespace registry

Create a generic namespace/domain system so metadata is not limited to `administration.json` and `settings.json`.

The namespace set is intentionally open-ended; capability sections own their
schemas/contracts and do not need a name added to a central allow-list before
they can resolve. Current namespace-level criteria are:

- [x] arbitrary core, extension and custom namespaces are discoverable and composable without a central allow-list;
- [x] entity definitions resolve through the `entities` namespace;
- [x] field type definitions are exposed as resolved capability metadata;
- [x] relationship/link definitions resolve from canonical topology inside the entity graph.

Record behavior, presentation, query/select, dynamic logic, access,
dashboards and workflow remain capability criteria in their corresponding
sections; creating empty/predeclared namespaces is not completion evidence.

Requirements:

- [x] deterministic core → extensions → custom precedence;
- [x] stable merge semantics;
- [x] namespace schema/version support;
- [x] validation with actionable errors;
- [x] extensions can contribute new definitions without changing a central switch statement;
- [x] registry/debug snapshot exposes resolved metadata by namespace;
- [ ] future caching can invalidate only after successful metadata/schema transactions.

### 1B.2 Field Type Contract v2

Replace the current “field type = DBAL mapping” assumption with a richer contract.

Every field type must be able to declare:

- [x] stable machine name, label, category and description;
- [x] storage kind: scalar / composite / virtual / relation / file / computed / generated;
- [x] physical storage definition when applicable;
- [x] child/actual attributes for composite fields;
- [x] field parameters and parameter schemas;
- [x] default values and normalization rules;
- [x] capabilities: sortable, filterable, text-searchable, full-text-searchable, importable, exportable, mass-updatable, auditable, personal-data, read-only;
- [x] validators;
- [x] sanitizers/normalizers;
- [x] persistence handler key/class where special handling is required;
- [x] query/filter handler key/class where special handling is required;
- [x] value serializer/deserializer/value-object hook where useful;
- [x] duplication behavior hook where useful;
- [x] lifecycle hooks/events;
- [x] presentation component keys for detail/edit/list/search without coupling the metadata layer to Twig implementation;
- [x] extension ownership/source information.

Field types contributed by extensions must use the same contract as core field types.

### 1B.3 Storage strategies

The schema layer must support more than one-column materialization.

- [x] Scalar column storage.
- [x] Composite multi-column storage.
- [x] JSONB-backed structured storage.
- [x] Virtual/non-storable fields.
- [x] Relationship-backed fields are derived projections of canonical relationship topology; they are not a separate persisted field-storage strategy.
- [x] File-reference-backed fields.
- [x] Computed/generated fields that may have no writable physical column.
- [x] Strategy-specific create/update/delete/validate/rebuild behavior.
- [x] Safe migration rules when a field changes between compatible strategies.
- [x] Explicit refusal for ambiguous/destructive strategy changes.

No special field type may bypass Metadata Manager safety/versioning merely because it has custom storage.

### 1B.4 Core field type catalogue

The long-term core catalogue should reach at least EspoCRM parity and include useful additions. Not every runtime renderer/executor is required to close Gate 1, but the Metadata Engine must support these categories cleanly.

#### Text

- [x] varchar
- [x] text
- [x] richtext / wysiwyg
- [ ] password
- [ ] slug

#### Numeric

- [x] int
- [x] bigint
- [x] float
- [x] decimal
- [x] percentage
- [ ] numeric ranges

#### Money

- [x] money amount
- [x] currency code
- [x] composite currency/money field
- [x] converted/derived currency value metadata (declarative intent only; execution deferred)

#### Boolean / choice

- [x] bool
- [x] enum
- [x] enum-int
- [x] enum-float
- [x] multi-enum
- [ ] checklist
- [ ] radio/select presentation variants

#### Date / time

- [x] date
- [x] datetime
- [x] time
- [ ] duration
- [ ] date range
- [ ] datetime range

#### Contact / web

- [x] email
- [ ] email multiple
- [x] phone
- [ ] phone multiple
- [x] URL
- [ ] URL multiple

#### Structured / identity

- [ ] JSON object
- [ ] JSON array
- [ ] key/value
- [ ] autoincrement / sequence
- [ ] UUID
- [ ] ULID

#### Composite

- [x] address
- [x] person name
- [ ] geo point / coordinates

#### Relationship-backed

- [x] singular relationship projection (`relation-one`; supersedes separately persisted `link` / `link one` definitions)
- [x] plural relationship projection (`relation-many`; supersedes separately persisted `link multiple` definitions)
- [x] parent/polymorphic relation foundation
- [x] foreign/related-field projection

#### Files

- [x] file
- [x] files / attachment multiple
- [x] image
- [x] images

#### Visual / generated / codes

- [ ] color
- [ ] rating
- [ ] progress
- [ ] barcode
- [ ] **QR code**
- [ ] Data Matrix or equivalent industrial 2D code as extension/core candidate

#### Computed / advanced

- [x] formula
- [x] computed
- [ ] rollup/aggregate
- [ ] generated sequence
- [ ] encrypted/secret field metadata
- [ ] IP address / MAC address where useful
- [ ] country / language / locale / timezone semantic types

### 1B.5 Currency must become a real semantic field

The current `currency` scalar numeric type is not sufficient as the final semantic currency field.

Target capability:

- [x] amount + currency code representation;
- [x] configurable precision/scale;
- [x] allowed/default currencies;
- [x] min/max validation;
- [x] conversion metadata hooks (declarative provider references; execution deferred);
- [x] derived converted value intent metadata (formula/value execution deferred);
- [x] list/filter/sort semantics documented.

If backward compatibility requires it, preserve the current scalar behavior under a distinct `money_amount`/legacy mapping rather than silently changing stored data.

### 1B.6 Composite fields

Composite fields must be first-class metadata objects rather than UI-only conveniences.

Examples:

`address` may expose street/city/state/postalCode/country and optional geo/map-derived attributes.

`person_name` may expose salutation/first/middle/last.

Requirements:

- [x] stable naming rule for child attributes;
- [x] child attributes participate in schema validation/rebuild;
- [x] composite rename/delete is transactional and safe;
- [x] layouts may reference the composite field while query/search layers can resolve actual attributes;
- [x] extensions can define new composite field types.

### 1B.7 Relationship metadata contract

Keep the existing physical relationship engine, but elevate relationships from DDL descriptors to richer metadata capabilities.

- [x] relationship display/name semantics on both sides;
- [x] generated link-field definitions;
- [x] relation-backed field metadata;
- [x] create/select/unlink capability hints;
- [x] optional max-count/required semantics where meaningful;
- [x] on-delete/update metadata;
- [x] relation lifecycle extension events;
- [x] self-relation semantics;
- [x] future polymorphic-parent relation can be represented without replacing the relationship registry.

### 1B.8 Validators, sanitizers and processors

Add registries/contracts for behavior referenced by metadata.

- [x] validator registry;
- [x] sanitizer/normalizer registry;
- [x] field persistence processor registry;
- [x] query/filter processor registry;
- [x] value serializer/deserializer registry where required;
- [x] unknown handler keys fail validation rather than failing at record runtime;
- [ ] extensions can contribute handlers through Symfony services/tags.

Core examples:

- [x] required, length, numeric range, email, URL, enum membership and trim descriptors;
- [x] basic phone normalization/validation hooks.

### 1B.9 Lifecycle events and extension hooks

Metadata operations must expose stable Symfony events/interfaces for extension participation.

At minimum:

- [x] App lifecycle events are **SUPERSEDED** by the EspoCRM-parity architecture decision in Issue #29; legacy App CRUD remains temporarily but is not a platform lifecycle contract;
- [x] before/after entity create/update/delete;
- [x] before/after field create/update/delete;
- [x] before/after relationship create/update/delete;
- [x] before/after layout save/delete;
- [x] final resolved-graph validation extension point through discoverable namespace validators;
- [x] rebuild lifecycle extension hooks where appropriate.

Rules:

- hooks cannot silently bypass schema safety;
- failures must roll back coordinated metadata/DDL changes where possible;
- ordering must be deterministic;
- extension ownership should be diagnosable.

### 1B.10 Entity capability definitions

Entity metadata must be capable of describing future generic-record behavior without adding business-specific code.

Prepare typed definitions for:

- [x] default sort field/direction;
- [x] display/primary field;
- [x] text-search fields;
- [x] full-text-search capability;
- [x] status field semantics;
- [x] duplicate-check configuration;
- [x] optimistic record concurrency capability;
- [x] soft-delete capability/policy;
- [x] audit capability;
- [x] activity/stream capability hook;
- [x] entity-level `audit.enabled` and `stream.enabled` metadata defaults;
- [x] field-level `audit` and `stream` flags that can differ independently, including `audit: true` with `stream: false`;
- [x] view modes such as table/kanban/calendar where applicable;
- [x] record processor/hooks metadata;
- [x] import/export capability hints.

The execution of these behaviors belongs to later gates where appropriate; Gate 1 must make them representable and validatable.

### 1B.11 Record definitions and processors

Introduce metadata contracts that later Generic Record Engine can consume for:

- [x] create/update input filters;
- [x] output filters;
- [x] before/after create/update/delete hooks;
- [x] read/list loaders;
- [x] select/query appliers;
- [x] duplication processors;
- [x] mass-update capability descriptions.

Prepare an open-ended Record Domain Event contract for the later Generic Record
Engine. The conceptual event envelope must be able to carry:

- [x] stable `eventId` and extensible `eventType`;
- [x] `occurredAt`, actor and source;
- [x] entity identity and `recordId`;
- [x] payload and/or changed fields;
- [x] `correlationId` for tracing coordinated operations;
- [x] extension-defined event types without a central switch, for example
  `ParticipantEnrolled`, `CertificateIssued` or `TeamsMeetingCreated`.

Do not freeze the final SQL/event-store schema before the Generic Record Engine
defines its transaction boundary. The contract must remain usable by Audit,
Stream, Notifications, Workflows, Webhooks, n8n and extensions without coupling
record persistence to any one consumer.

Do not implement business workflows here. This is a capability contract, not a workflow engine.

### 1B.12 Query/select definitions

Prepare metadata for type/entity-specific query behavior:

- [x] supported operators by field type;
- [x] sortable/filterable/searchable declarations;
- [x] text-filter behavior;
- [x] foreign/relation query semantics;
- [x] full-text-search columns/capability;
- [x] query processor references;
- [x] future saved-search compatibility.

### 1B.13 Dynamic logic definition model

Metadata must be able to represent field/layout dynamic behavior even though execution/UI comes later.

Target properties include:

- [x] visibleIf
- [x] requiredIf
- [x] readOnlyIf
- [x] optionsIf / filtered choices

Condition AST must support an extensible model including:

- [x] AND / OR / NOT;
- [x] equals / not-equals;
- [x] greater/less comparisons;
- [x] contains / in / not-in;
- [x] empty / not-empty;
- [x] changed / unchanged;
- [ ] date-relative operators later;
- [ ] relation-aware conditions later.

The model must be declarative and extension-friendly; it must not embed executable PHP/JavaScript from administrator metadata.

### 1B.14 Formula/computed metadata foundation

Prepare metadata definitions for formula/computed fields and formula-capable record behavior.

- [x] expression storage/AST contract;
- [x] function registry contract;
- [x] type/return-type metadata;
- [x] dependency metadata where practical;
- [x] read-only/generated semantics;
- [x] validation of referenced fields/functions;
- [x] extensions can contribute formula functions later.

The evaluator itself may be implemented in the Generic Record/Workflow phases; the metadata contract belongs here.

### 1B.15 File field metadata foundation

Before the later Files service exists, metadata must already support:

- [x] file/image single and multiple semantic types;
- [x] accepted MIME/extensions;
- [x] max file size;
- [x] max count;
- [x] preview capability;
- [x] public/private/access-controlled policy hints;
- [x] storage-provider key;
- [x] relationship/reference storage strategy.

Actual upload/storage implementation remains Gate 11.

### 1B.16 Presentation component keys

Field definitions may declare presentation behavior, but Metadata Engine must not depend on Twig/UI classes.

Support stable component/formatter keys for:

- [x] list display;
- [x] detail display;
- [x] edit control;
- [x] search/filter control;
- [x] formatter/renderer;
- [x] optional component configuration.

Gate 2 will implement the UI component registry that resolves these keys.

### 1B.17 Compatibility, migration and introspection

- [x] Existing 1A metadata remains readable after v2.
- [x] Migration path for existing scalar `currency` is explicit.
- [x] Metadata version/schema version is inspectable.
- [x] Field type definitions are available in registry snapshots with full capabilities, not only a list of names.
- [x] Validator explains unsupported/unknown field types, strategies, handlers and parameters.
- [x] Rebuild understands storage strategies and refuses unsafe ambiguous repairs.
- [x] Extension removal cannot leave silently unreadable metadata.
- [x] Unknown extension-owned field types have a diagnosable disabled/orphan state rather than data loss.

## Gate 1 parity audit target

Before Gate 1 can close, compare FluidWeb against current EspoCRM capabilities in at least:

- field-type definition model;
- composite fields;
- virtual/non-storable fields;
- relationship-backed fields;
- files/attachments metadata;
- validators/sanitizers;
- field manager hooks;
- entity manager hooks;
- relationship/link hooks;
- record definition hooks/processors;
- query/select metadata;
- dynamic logic representation;
- formula extensibility model;
- metadata layering/extension contribution;
- rebuild/validation behavior.

Any EspoCRM capability not implemented must be classified as one of:

1. intentionally implemented differently with equivalent capability;
2. deliberately deferred because execution belongs to a later gate but representable in metadata now;
3. deliberate non-goal with written rationale;
4. missing and therefore blocks Gate 1.

## Metadata Engine gate — definition of DONE

Gate 1 may be marked ✅ only when all of the following are true:

1. Gate 1A schema/storage engine remains green and backward compatible.
2. Apps/entities/fields/relationships/layouts are safely mutable through platform services without handwritten SQL.
3. Metadata supports scalar, composite, virtual, relation-backed, file-backed and computed/generated field strategies.
4. Field Type Contract v2 is registry-driven, typed, extension-friendly and not coupled to Entity Manager UI.
5. Field definitions can declare parameters, capabilities, validators, sanitizers, handlers and presentation keys.
6. Relationship metadata can power link/link-one/link-multiple style fields without duplicating storage logic.
7. Entity and record-definition metadata can describe generic CRUD/query/search/processor behavior needed by later gates.
8. Dynamic logic and formula/computed behavior are representable and validatable even if execution is deferred.
9. File/image field metadata is representable even though physical file storage is deferred.
10. Metadata namespaces are generic, layered and extensible.
11. Validation/rebuild understand all supported storage strategies and remain safe/idempotent.
12. Existing installations upgrade without losing existing metadata/data.
13. Automated integration tests cover core strategy families and extension-contributed definitions.
14. A parity audit against EspoCRM documents no material foundation gap that would force a Metadata Engine redesign during later gates.
15. No business-domain assumptions are introduced.

**Do not close Gate 1 and do not build Generic Record Engine on top of an underpowered field/metadata contract.**

---

# 2. FluidWeb UI Component Layer + `/__ui__/` — ⬜ Planned

This is a cross-cutting platform requirement and should be established before we create many additional screens.

## Technical goal

Create a central reusable UI component layer used everywhere in core:

- Button.
- Input.
- Textarea / rich text shell.
- Select / multi-select.
- Checkbox / switch.
- Date/datetime/time/duration controls.
- Autocomplete / relationship picker shell.
- File/image control shell.
- Barcode/QR display shell.
- Tables.
- Pagination.
- Filters/search.
- Badges/status.
- Panels/cards.
- Tabs.
- Dropdown/action menus.
- Modal/drawer.
- Alert/toast/validation state.
- Empty state.
- Loader/progress.
- Page header.
- Administration item/group.

Components must be registry-addressable so metadata field presentation keys can resolve to shared platform components or extension components.

Pages must not create page-specific visual copies of an existing platform component.

## `/__ui__/` goal

Internal visual gallery only. It shows the real components and supported states so product/design choices can be made visually.

Typical states:

- default / hover / focus;
- small / normal / large where relevant;
- disabled;
- loading;
- validation error/success;
- empty;
- long-content/overflow cases.

## Gate

- [ ] Central component primitives exist.
- [ ] UI component registry resolves stable metadata component keys.
- [ ] Administration pages use shared components instead of duplicated markup/styles.
- [ ] `/__ui__/` renders the exact same components used by production screens.
- [ ] Shared design tokens control primary/accent/spacing/typography/radius etc.
- [ ] Changing a component or token in core visibly changes every consumer.
- [ ] Extensions can contribute components without editing core.

---

# 3. Entity Manager — 🔒 Blocked by Metadata Engine

Target: generic capability comparable to or better than EspoCRM's Entity Manager.

## Entity screen

- [ ] Create/edit entity.
- [ ] Singular/plural label.
- [ ] Machine name immutable or safely renameable according to schema policy.
- [ ] App membership.
- [ ] Icon/color where useful.
- [ ] Enable/disable.
- [ ] Audited option.
- [ ] Default sort field/direction.
- [ ] Primary/display field.
- [ ] Text search/full-text-search configuration.
- [ ] Status field semantics.
- [ ] Duplicate-check configuration.
- [ ] Optimistic record concurrency option.
- [ ] Soft-delete option where supported.
- [ ] View-mode capabilities later (table/kanban/calendar when supported).

## Fields

- [ ] Field list.
- [ ] Add/edit/delete fields using Field Type Contract v2.
- [x] Type-specific parameters generated from metadata, not hard-coded forms.
- [ ] Required/unique/default/read-only/audited/personal-data options where supported.
- [ ] Validation and sanitizer options.
- [x] Composite fields.
- [ ] Virtual/computed fields.
- [ ] Relationship-backed fields.
- [ ] File/image field configuration.
- [ ] Barcode and QR code configuration.
- [ ] Sort/reorder.

## Relationships

- [ ] Relationship list.
- [ ] Add/edit/delete supported relationship types.
- [ ] Generated links visible and understandable.
- [ ] Both-side naming/labels.
- [ ] Link/link-one/link-multiple integration.

## Links into other managers

- [ ] Layouts.
- [ ] Roles/access.
- [ ] Dynamic logic.
- [ ] Formula/computed fields.
- [ ] Workflow later.

The Entity Manager is an Administration UI over platform services; it must not contain business logic specific to individual entities or special-case core field types in controllers.

A parity audit against EspoCRM Entity Manager is required before closing this gate.

---

# 4. Generic Record Engine — 🔒 Blocked by Metadata Engine

The engine that makes a newly created entity usable without a custom Symfony controller.

- [ ] Generic create/read/update/delete service.
- [ ] Field-type-aware validation/sanitization.
- [x] Composite field read/write mapping.
- [ ] Virtual/computed-field handling.
- [ ] Relationship-backed field handling.
- [ ] File-reference field integration point.
- [ ] Record lifecycle processors/hooks.
- [ ] Optimistic record concurrency where enabled.
- [ ] ULID record identity by default.
- [ ] created/updated timestamps.
- [ ] Generic list queries.
- [ ] Pagination.
- [ ] Sorting.
- [ ] Filters/search/full-text hooks.
- [ ] Relationship link/unlink/query.
- [ ] Bulk/mass-update foundation driven by field capabilities.
- [ ] Generic JSON API using resolved metadata.
- [ ] No handwritten controller required for a user-created entity.

## Generic Record Lifecycle Events

The Generic Record Engine will be the authoritative producer of record domain
events. Audit, Stream and automation are consumers of the same committed record
operation, not independent controller-specific side effects.

```text
Generic Record Engine
        ↓
Record Domain Events
        ↓
 ┌─────────────┬──────────────┬─────────────────┐
 Audit Trail   Stream         Automations
 append-only   activity feed  webhook/n8n/etc.
```

- [ ] Emit standard create/update/delete and relationship link/unlink events at the generic record service boundary.
- [ ] Include the stable event envelope defined by metadata capability contracts.
- [ ] Dispatch only after validation, ACL and optimistic-concurrency checks succeed.
- [ ] Preserve the record transaction boundary so consumers cannot observe a change that was rolled back.
- [ ] Allow extensions to publish registered domain-event types without modifying a central event-type switch.
- [ ] Route record events to Audit, Stream, Notifications, Workflows, Webhooks, n8n and extensions through reusable subscriber contracts.
- [ ] Define deterministic synchronous hooks separately from durable asynchronous delivery; neither may bypass record safety or ACL.

Gate test: create a brand-new entity from Administration and immediately create/list/edit/delete records without adding code.

A parity audit against relevant EspoCRM generic record behavior is required before closing this gate.

---

# 5. Layout Manager and Generic Record UI — 🔒 Blocked by Record Engine

Espo-style capability, implemented with FluidWeb components and metadata contracts.

- [ ] List layout.
- [ ] Detail layout.
- [ ] Create/Edit layout.
- [ ] Search/filter layout.
- [ ] Related/side-panel layout.
- [ ] Drag/reorder fields and sections.
- [ ] Tabs/sections/panels.
- [x] Composite-field behavior.
- [ ] Dynamic-logic presentation behavior.
- [ ] Layout Sets for different teams/roles later in this phase.
- [ ] Generic record pages render from layout metadata.
- [ ] Extension-contributed field components work without page-specific code.

---

# 6. Access Engine — 🟡 Foundation exists, full gate later

Current schema already has users, teams, roles and mappings. Role UI already discovers dynamic entities, but the authorization engine is not yet mature enough for all generic records.

FluidWeb uses RBAC/team/ownership-style access control; ABAC is not a project requirement.

Target model:

- [ ] Users can receive roles directly and through teams.
- [ ] Default team.
- [ ] Entity access: all / team / own / no where meaningful.
- [ ] Create/read/edit/delete permissions.
- [ ] Field-level read/edit restrictions.
- [ ] Navigation-item visibility derived from entity access where applicable.
- [ ] Generic Record Engine enforces permissions server-side.
- [ ] Layout/navigation respect access, but UI hiding is never the only enforcement.
- [ ] Extension metadata can declare permission capabilities safely.
- [ ] Tests for direct role + team role merging.

---

# 7. Navigation Engine — 🟡 Metadata contract exists

- [ ] Entity navigation placement/reordering.
- [ ] Visibility derived from access engine.
- [ ] Navigation-level presentation hooks where justified.
- [x] Extension navigation metadata contribution/resolution contract.
- [x] No hard-coded business navigation in the metadata contract.

---

# 8. Platform Administration services — 🟡 Partial

Improve each subsection only with functional settings; no decorative placeholders.

## Settings / Branding

- [ ] General instance settings.
- [ ] Application name/browser title.
- [ ] Full/compact logo and favicon storage.
- [ ] Primary/accent and shared design tokens.
- [ ] Login appearance.
- [ ] Light/dark/default appearance policy.
- [ ] Localization settings when backend behavior exists.
- [ ] Authentication settings when enforcement exists.

## Users / Teams / Roles

- [ ] Mature CRUD.
- [ ] Membership management.
- [ ] Preferences.
- [ ] Role assignments.
- [ ] Safe deactivate/delete behavior.

Administration remains metadata/registry driven.

---

# 9. Dashboards and Dashlets — ⬜ Planned

Target parity with strong generic dashboard capabilities while keeping a plugin-style dashlet registry.

- [ ] Dashboard tabs.
- [ ] Drag/reorder/resize.
- [ ] Dashlet registry.
- [ ] Record List dashlet.
- [ ] KPI/counter dashlet.
- [ ] Chart dashlet.
- [ ] Saved Filter dashlet.
- [ ] Text/Markdown dashlet.
- [ ] User/team/default dashboard assignment.
- [ ] Extensions can contribute dashlet types.
- [ ] Access-aware queries.

---

# 10. Workflow, Formula and Automation + n8n bridge — ⬜ Planned

FluidWeb should provide strong native record automation comparable to the useful application-level automation patterns of mature low-code/business platforms, while n8n handles general external orchestration.

## Formula/computed runtime

- [ ] Safe expression evaluator.
- [ ] Metadata function registry.
- [ ] Field references and relation-safe lookups.
- [ ] Formula/computed fields.
- [ ] Extension-contributed functions.
- [ ] Validation/debugging.

## Triggers

- [ ] Record created.
- [ ] Record updated / field changed.
- [ ] Record deleted where safe.
- [ ] Scheduled.
- [ ] Manual action/button.

## Conditions

- [ ] Field operators.
- [ ] AND/OR/NOT groups.
- [ ] Changed/empty/date comparisons.
- [ ] Relation-aware conditions where safe.

## Native actions

- [ ] Update record.
- [ ] Create record.
- [ ] Link/unlink records.
- [ ] Assign user/team.
- [ ] Notification.
- [ ] Call webhook.

## n8n bridge

- [ ] First-class webhook action with headers/auth/secret handling.
- [ ] Stable FluidWeb API for n8n callbacks.
- [ ] Execution log and error visibility.

## Reliable event delivery / transactional outbox

External delivery must not create a dual-write inconsistency between committing
a record and publishing its event.

- [ ] Define a transactional outbox boundary shared by Webhooks, n8n and other durable asynchronous consumers.
- [ ] Persist the record change and its outbound event atomically where supported.
- [ ] Deliver after commit with retry, backoff, idempotency/event-id handling and observable failure state.
- [ ] Preserve correlation ids and source/actor context across delivery attempts.
- [ ] Keep synchronous in-process record hooks distinct from reliable external delivery.

Do not recreate n8n's general integration-node ecosystem inside FluidWeb.

---

# 11. Files, Audit, Stream and Jobs — ⬜ Planned

## Files

- [ ] Attachment/file service.
- [ ] File/image single/multiple field integration.
- [ ] Storage abstraction.
- [ ] MIME/size/count policies from field metadata.
- [ ] Preview/thumbnail support where appropriate.
- [ ] Access checks.

## Audit

- [ ] Append-only technical Record Audit Trail for create/update/delete and relationship changes.
- [ ] Store changed fields with old/new values where policy permits.
- [ ] Store actor, source, event id, correlation id and timestamps from the record event envelope.
- [ ] Honor entity `audit.enabled` and independent field `audit` semantics.
- [ ] Preserve audit history even when a field has `stream: false`.
- [ ] Platform administration audit events.

Audit Trail is not Stream. Audit is the durable technical history of what
changed, for example: “User Y changed `Contact.status` from `Prospect` to
`Client`.” It is append-only and should not be shaped as a social/activity UI.

## Stream / record activity feed

- [ ] Per-record human-readable activity feed, independently enabled through `stream.enabled`.
- [ ] Honor field-level `stream` flags independently from field audit flags.
- [ ] Derive selected human-relevant entries from record changes without copying the entire audit trail.
- [ ] Support record-created and important-field-changed entries.
- [ ] Support comments/notes, @mentions and file attachments.
- [ ] Support email sent/received activity.
- [ ] Support related-record link/unlink activity.
- [ ] Support task/meeting and system/extension activity through extensible event renderers.
- [ ] Apply record ACL to stream visibility and future notification fan-out.

Conceptually, one record may expose entries such as:

```text
Contact #123
Stream
├── Maria changed Status from Prospect to Client
├── Cristian created Task "Call customer"
├── Email received from customer@example.com
└── Certificate linked
```

Stream entries may originate from record changes or from activities that are not
audit field changes. A field may therefore be `audit: true` and `stream: false`.

## Jobs

- [ ] Background job abstraction.
- [ ] Scheduled jobs.
- [ ] Imports/exports/rebuilds use jobs when appropriate.
- [ ] Status/retry/error visibility.

---

# 12. Extension Manager — 🟡 Package/registry foundation exists; UI/lifecycle planned

Administrator experience:

`Administration → Extensions → Upload ZIP → Validate → Install / Upgrade / Disable / Uninstall`

Package capabilities may include:

- metadata namespaces;
- Administration items;
- entity/field/layout definitions;
- field types and storage strategies;
- validators/sanitizers/processors;
- UI components/formatters;
- dashlet types;
- formula functions;
- workflow actions/triggers;
- settings;
- assets;
- optional namespaced PHP services;
- controlled install/upgrade migrations.

Requirements:

- [x] Manifest v1 and semantic version validation.
- [x] FluidWeb version compatibility checks.
- [x] Required dependency/version/cycle checks and deterministic ordering.
- [x] Package structure/isolation validation before registry modification.
- [ ] Backup before install/upgrade.
- [x] Enabled extension metadata registered automatically as a separate source layer.
- [x] Extension package contract never edits or copies files into core.
- [x] Disable lifecycle preserves data and marks materialization state orphaned.
- [ ] Destructive uninstall lifecycle with explicit data-retention policy.
- [x] Orphaned extension-owned metadata is diagnosable and cannot cause silent data loss.
- [x] Extension contribution registries are deterministic and inspectable.

Exporting administrator-created entity customizations is not currently required, but the architecture must not make a future extension/package export feature impossible.

---

# 13. Later platform capabilities

These matter, but should not distract from the core gates above:

- Localization/translation manager.
- Saved searches and advanced filters.
- Import/export.
- Notifications.
- Working-time calendars.
- Kanban/calendar/map view modes.
- Duplicate detection/merge tooling.
- Advanced full-text search.
- API schema/documentation generated from metadata.
- System information and diagnostics.
- Extension marketplace/distribution model if ever needed.
- Versioned release images with controlled migration/start through the generated runtime command.

---

# Parity rule for every gate

Before a gate is marked ✅:

1. Audit current FluidWeb source, not only summaries.
2. Identify the comparable EspoCRM subsystem and inspect its current capabilities.
3. Build a capability matrix: FluidWeb / EspoCRM / deliberate FluidWeb additions.
4. Classify differences as implemented, equivalent-different, deferred-with-foundation, deliberate non-goal, or missing/blocking.
5. Test fresh install and upgrade paths where relevant.
6. Run automated tests and inspect material database/runtime behavior.
7. Do not close the gate while a missing capability would force redesign of an already-built dependent layer.

The objective is not line-for-line compatibility. The objective is that a FluidWeb administrator or extension author is not boxed into a weaker platform architecture simply because an earlier gate was closed too early.

---

# Current execution rule

At the start of each milestone/loop:

1. Audit what already exists.
2. Mark every item honestly as done/partial/missing.
3. Implement one coherent foundation slice plus tests.
4. Review the actual diff/source.
5. Run CI and relevant PostgreSQL/runtime integration tests.
6. Test on an upgraded existing instance where relevant.
7. Only then decide whether the next loop stays in the same gate or advances.

Do not auto-advance gates.

## Current focus

**Gate 1B — Metadata Capability Model** is the current focus.

Gate 1A (Metadata Storage & Schema Engine) is complete. Gate 1 as a whole remains **IN PROGRESS** until Field Type Contract v2, storage strategies, metadata namespaces, lifecycle/handler registries and the EspoCRM parity audit prove that later layers can be built without redesigning the Metadata Engine.
