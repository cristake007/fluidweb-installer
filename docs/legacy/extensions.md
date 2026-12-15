# Extension package and navigation contract

FluidWeb extensions are autonomous packages. An extension owns only files below
its registered extension root; registration never copies PHP, templates,
configuration, metadata, or assets into core directories.

## Canonical package structure

```text
<extension-root>/
├── manifest.json
├── src/
├── resources/
│   ├── metadata/
│   ├── layouts/
│   ├── translations/
│   ├── config/
│   │   ├── services.yaml
│   │   └── routes.yaml
│   ├── templates/
│   └── ui/
├── public/
└── migrations/
```

Only `manifest.json` is mandatory. These locations are fixed platform
conventions and cannot be redirected by a manifest. This prevents a package
from declaring `/etc`, `../../app/src`, or another core/external directory as a
resource source.

The canonical configurable package root defaults to
`%kernel.project_dir%/data/extensions` (normally
`/var/www/html/data/extensions` in the application container). The official
installer already bind-mounts `/var/www/html/data` from
`<installed-runtime>/data/fluidweb/persistent/data`, so packages survive image
replacement and FluidWeb upgrades. In a source checkout the equivalent path is
`app/data/extensions`. Package content is not image-owned and is not placed in
`app/src`, `app/templates`, `app/config`, or `app/resources`.
An operator may relocate the one root with `FLUIDWEB_EXTENSION_ROOT`; individual
packages cannot override any location.

Registration accepts only real directories that are direct children of this
root. It rejects textual `..` traversal, external/absolute locations, a
symlinked package root, and every symlink inside a package. Metadata is
revalidated and checksummed each time an enabled package is loaded, so
out-of-registry mutation or a later symlink escape fails closed.

## Manifest v1

```json
{
  "schemaVersion": 1,
  "id": "tuv.contacts",
  "name": "Contacts",
  "version": "1.0.0",
  "description": "Contact management extension.",
  "author": "TÜV Thüringen Karpat",
  "namespace": "Tuv\\Contacts\\",
  "requires": {
    "fluidweb": ">=1.0.0"
  },
  "dependencies": {
    "tuv.companies": ">=1.0.0 <2.0.0"
  }
}
```

Required fields are `schemaVersion` (currently exactly `1`), dotted lowercase
stable `id`, human-readable `name`, strict semantic `version`, trailing-slash
root PHP `namespace`, and `requires.fluidweb`. `dependencies` is an optional
object from stable extension id to Composer-compatible version constraint.
Optional descriptive fields are `description`, `author`, `license`, and
`homepage`. Unknown v1 fields are rejected so path-like options cannot acquire
accidental meaning.

The manifest `id` is the only semantic package identity. It is independent of
folder basename, absolute path, package version, and discovery order. A second
package with the same id is a duplicate even when its directory or version is
different. The registry includes a nullable candidate version for a future
explicit upgrade workflow; version never becomes part of identity.

`namespace` reserves a single PSR-4 root whose fixed filesystem mapping is:

```text
<manifest namespace> → <extension-root>/src/
```

`ExtensionDescriptor::phpNamespaceMap()` exposes this contract. Dynamic
PSR-4/container loading is deliberately deferred; PHP files are not copied to
core and a global Composer rebuild per package is not the permanent design.

## Operational Extension Registry

`platform_extension` is platform operational state, not a metadata namespace:

| Column | Purpose |
|---|---|
| `id` | Manifest stable identity and primary key |
| `name`, `version` | Installed package display name/version |
| `manifest_schema_version` | Manifest contract version |
| `manifest_snapshot` | Validated JSON snapshot |
| `install_path` | Diagnostic/canonical package location |
| `status` | `installed`, `enabled`, `disabled`, `incompatible`, or `failed` |
| `enabled` | Whether the package participates in resolution |
| `load_order` | Platform-computed unique topological position |
| `package_checksum` | Installed package integrity fingerprint |
| `candidate_version` | Future upgrade candidate, separate from installed version |
| `installed_at`, `updated_at` | Operational timestamps |
| `version_lock` | Optimistic-concurrency revision |

`ExtensionRegistry` is the normal writer and provides register, enable,
disable, read, and list operations for the future installer/UI. Registration
does not auto-install dependencies. An incompatible package is retained as
disabled/incompatible state for diagnosis.

For enabled packages, ordering is a deterministic topological sort. Every
dependency is loaded before its dependent; stable extension id is the
tie-breaker among simultaneously eligible packages. The platform translates
positions to unique metadata-source priorities. Manifests cannot supply a
priority. Missing dependencies, incompatible installed dependency versions,
disabled required dependencies, and dependency cycles are rejected.

An enabled descriptor contributes the fixed `resources/metadata` directory as
source `extension:<manifest-id>:metadata`, with kind `extension`, provider equal
to the manifest id, and default operation `base`. Per-definition
`_source.operation: contribution` continues to use the existing Metadata
Engine semantics. No `services.yaml` edit is required for a newly registered
package.

Disable removes the package sources from the next resolved model. It neither
drops SQL objects nor deletes data. The schema materializer sees an absent
semantic source, marks the corresponding `metadata_materialization` entry
`orphaned`, and preserves physical storage. Enabled dependents prevent their
dependency from being disabled. Destructive uninstall is not implemented.

The resulting separation is:

```text
Extension package
      ↓
manifest.json validation
      ↓
Extension Registry
      ↓
enabled extension descriptors
      ↓
Metadata Sources
      ↓
ResolvedMetadataModel
      ├── entities → ResolvedSchemaMaterializer → PostgreSQL
      ├── navigation → application shell / UI runtime
      ├── integrations → future Integration Manager
      ├── meetingProviders → future calendar capability consumer
      ├── themes → future Appearance/Theme Manager
      └── any other registered metadata namespace
```

The registry does not appear inside `ResolvedMetadataModel` as a namespace.
Likewise, navigation is resolved UI metadata and never creates
`metadata_materialization` rows.

## Package identity and capabilities

**Package identity is not capability identity. An extension can provide
multiple capabilities simultaneously. The manifest identifies the package;
resolved metadata and extension points describe what it can do.**

Manifest v1 deliberately has no required `type` or `category`. The registry
does not branch on labels such as `integration`, `theme`, or `calendar`, and an
extension is never forced into one technical class. Descriptive marketplace
categories or tags may be added by a future catalog contract, but they must not
control runtime behavior.

The responsibilities remain separate:

```text
Extension Registry
  answers: which packages are installed/enabled, and in what order?
       ↓
enabled package resources/metadata/*.json
       ↓
ResolvedMetadataModel
  answers: what do all ordered sources declare after composition?
       ├── integrations
       ├── meetingProviders
       ├── themes
       ├── navigation
       ├── entities
       └── ...
       ↓
subsystem registry/consumer
  answers: which resolved providers/capabilities are relevant to me?
```

**Extension Registry is not a Capability Registry.** Platform subsystems may
define their own metadata namespaces and capability consumers. Adding a valid
namespace under `resources/metadata` does not require adding that capability to
`ExtensionDescriptor` or `ExtensionRegistry`; file discovery and composition
are generic. A subsystem adds semantic identity/validation rules when its
contract requires them, then reads the final `ResolvedMetadataModel` rather
than inspecting extension directories itself. This preserves the useful
EspoCRM idea of discoverable subsystem namespaces such as integrations and
themes while using FluidWeb's own metadata engine and ownership model.

Metadata namespaces are open-ended. `ResolvedMetadataValidator` is only an
orchestrator over services implementing
`MetadataNamespaceValidatorInterface`; it does not enumerate namespace names.
Core currently tags specialized validators owned by navigation, integrations,
meeting providers, and themes. A namespace such as `portalWidgets`,
`documentProviders`, or `signatureProviders` with no specialized validator is
still loaded, composed, exposed, and inspected normally. Specialized
validation is optional and exists only for additional subsystem semantics such
as final-graph cross-references. Once extension PHP service loading exists, an
extension may register its own validator without changing this orchestrator.
The cardinality is namespace to zero-or-more validators. Every validator
declares an explicit priority (lower runs first) and stable service id; the
orchestrator orders by namespace, priority, then service id. Multiple validators
may therefore augment the same namespace contract deterministically.

Identity follows the same open-world rule. Platform-known stable lists have
explicit path policies below. Unknown namespaces use the generic safe policy:
objects in lists merge by non-empty `id`, then by non-empty `name`; lists whose
objects expose neither remain positional/append-only. A new namespace therefore
does not need a core allow-list entry merely to exist. A capability that needs
composite identities, immutability constraints, or semantics beyond this
fallback may supply an explicit policy as that subsystem contract evolves.

## Integration provider metadata

Namespace `integrations`, schema version 1, declares discoverable integration
provider definitions:

```json
{
  "_meta": {
    "namespace": "integrations",
    "schemaVersion": 1
  },
  "integrations": [
    {
      "id": "fluidweb.microsoft-teams",
      "label": "Microsoft Teams",
      "icon": "microsoft-teams",
      "allowMultipleAccounts": true
    }
  ]
}
```

`integrations.integrations` is a list whose stable identity is `id`. Version 1
requires a non-empty stable id and label; `icon`, when present, is a semantic
lowercase icon key, and `allowMultipleAccounts`, when present, is boolean.
Additional provider-specific configuration descriptors can evolve within the
versioned namespace contract. Core, extension, and administrator sources use
the same base ownership, contribution, customization, provenance, and conflict
rules as other stable metadata. Two different base sources cannot own the same
integration id.

The future `Administration -> Integrations` consumer will discover this list
from resolved metadata. It will not need a central Administration code change
for every provider.

**Provider definition is not a configured provider account.** The definition
above says Microsoft Teams is available and describes its platform capability.
Later operational persistence may hold configured instances such as
`training@company.com`, `sales@company.com`, and `office@company.com`, all
referencing the one stable provider id. Those accounts contain credentials and
instance settings; they are not extension packages and they are not duplicate
provider definitions. Account persistence and its management UI are deferred.

## Meeting provider metadata

Namespace `meetingProviders`, schema version 1, exposes online-meeting
providers without putting vendor branches in Calendar core:

```json
{
  "_meta": {
    "namespace": "meetingProviders",
    "schemaVersion": 1
  },
  "providers": [
    {
      "id": "fluidweb.microsoft-teams",
      "label": "Microsoft Teams",
      "integration": "fluidweb.microsoft-teams",
      "icon": "microsoft-teams"
    }
  ]
}
```

`meetingProviders.providers` uses `id` as stable identity. Version 1 requires
an id and label. `icon` is optional. `integration` is optional for providers
that need no configured integration account; when supplied, it must reference
an integration present in the **final resolved graph**. Cross-reference
validation therefore runs only after every source and administrator overlay has
been composed, allowing the integration and meeting provider to come from the
same package or dependency-ordered packages.

A future `MeetingProviderRegistry` will consume these definitions and bind a
selected provider to an executable implementation. That PHP interface is not
frozen in this slice because the generic Calendar event/request model does not
exist yet. Its boundary is nevertheless explicit: Calendar submits a generic
meeting request and receives a generic result containing a meeting URL,
external meeting id, and provider metadata. Calendar must not contain checks
such as `if ($provider === 'teams')`; the provider implementation owns Microsoft
Graph, Zoom, Google Meet, or other vendor behavior.

## Theme metadata

Namespace `themes`, schema version 1, contains a `themes` list with stable
identity `theme.id` (not display name):

```json
{
  "_meta": {
    "namespace": "themes",
    "schemaVersion": 1
  },
  "themes": [
    {
      "id": "company.high-contrast",
      "label": "High Contrast",
      "uiResource": "high-contrast"
    }
  ]
}
```

Version 1 currently validates the stable id and non-empty label and preserves
the remaining metadata for the future Appearance/Theme consumer. The UI asset
loader and final theme resource descriptor are deferred. Theme Manager must
eventually discover themes from resolved metadata. `theme` is not a package
type: the same extension may contribute a theme, integrations, entities, or any
other capabilities together.

The explicit identity policies are:

| Namespace path | Stable identity |
|---|---|
| `integrations.integrations` | `id` |
| `meetingProviders.providers` | `id` |
| `themes.themes` | `id` |

These lists do not rely on the generic `id`/`name` fallback. `_source.operation`
may declare base, contribution, or customization intent but is stripped from
the runtime payload. Ownership, conflict detection, administrator overlays,
provenance, and path winners remain observable through
`ResolvedMetadataModel`.

## Microsoft Teams acceptance scenario

An extension whose manifest id is `fluidweb.microsoft-teams` may contribute
`integrations`, `meetingProviders`, optional `navigation`, and later routes,
services, jobs, notifications/workflows, user/external-account adapters, and
calendar behavior. These are independent capabilities of one package, not
reasons to install multiple packages or assign one manifest type.

The intended administrator flow is:

```text
Administration
  → Integrations
  → Microsoft Teams
  → configure training@company.com, sales@company.com, office@company.com
```

The intended calendar flow is:

```text
Create event
  → Online meeting: Microsoft Teams
  → Account: training@company.com
  → Title, attendees, start/end
  → MeetingProviderRegistry
  → Teams extension / Microsoft Graph
  → generic meeting URL + external id + provider metadata
```

Thus a new provider can be installed without modifying Calendar core. In the
current slice, metadata discovery, stable merge identities, validation,
cross-reference validation, customization, and provenance are implemented.
Integration-account persistence/UI, Calendar UI/model, runtime PHP provider
binding, OAuth/vendor APIs, routes/services loading, and the frontend theme
loader remain contracts for later slices.

## Resource support state

The descriptor contracts fixed locations for metadata, layouts, translations,
services, routes, templates, UI resources, public assets, and migrations. In
this slice, JSON files under `resources/metadata` are actually loaded and
composed. All other locations—and extension PHP runtime loading—are contracts
for later subsystem integration, not claims of working runtime support.

## Navigation metadata

Navigation is independent from entity definitions. An entity may exist for an
API, relationship, lookup, automation, or background work without any menu
item. Extensions declare navigation in the canonical
`resources/metadata/navigation.json`; core, extension contributions, and
administrator overlays use the normal metadata composition pipeline.

Schema version 1 has two stable-id lists:

```json
{
  "_meta": {"namespace": "navigation", "schemaVersion": 1},
  "groups": [
    {"id": "crm", "label": "CRM", "icon": "briefcase", "order": 100}
  ],
  "items": [
    {
      "id": "tuv.contacts.contacts",
      "type": "entity",
      "entity": "contact",
      "label": "Contacts",
      "icon": "users",
      "group": "crm",
      "defaultVisible": true,
      "order": 100
    }
  ]
}
```

Group identity is `group.id`; item identity is `item.id`. `order` is visual
menu order and has no relationship to extension source precedence. Icons are
semantic lowercase keys such as `users`, `building`, `calendar`,
`certificate`, `settings`, `book`, and `briefcase`, never framework CSS
classes. The future UI maps keys to components.

Reserved item types are:

- `entity`, referencing the stable semantic entity machine name;
- `route`, referencing a semantic route name for future extension routes;
- `url`, containing a validated HTTP(S), absolute-path, or safe relative URL.

`defaultVisible` expresses the extension default, not an immutable visibility
decision. Administrator overlays can hide/show, relabel, re-icon, reorder, or
move items, and can create or rename groups without changing package files.

A base source owns the group/item it introduces. Another extension may add its
own item referencing that group without mentioning or owning the group. If it
augments the group itself, it marks that group definition as a `contribution`.
Administrator overlays are diagnosed as customizations. Ownership,
contributors, customizations, and per-path winning provenance remain separate;
two base owners for the same stable group/item are rejected. `_source` is
stripped before the runtime payload.

Resolved validation rejects duplicate ids, invalid types/icons/order/URLs,
entity items targeting an unresolved semantic entity, and items targeting a
group absent from the final resolved graph. Validation occurs after all
dependency-ordered contributions and administrator overlays, so legitimate
cross-extension group references are accepted.

Navigation is not ACL. It says where a capability may be presented. The future
shell must intersect the resolved navigation model with entity access rules
before rendering for a user. Route/URL items retain room for a generic access
requirement, but this contract does not introduce a parallel permission engine.
