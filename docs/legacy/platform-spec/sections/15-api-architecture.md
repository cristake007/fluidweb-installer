# 15 — API Architecture

Status: **IMPLEMENTED EXPERIMENTAL SCALAR RECORD SURFACE**

## Decision summary

FluidWeb will expose resource-oriented JSON through thin Symfony HTTP adapters.
Application services remain authoritative for metadata, Access, validation,
records and transactions. The first supported API begins under `/api/v1` when an
implementation contract ships.

The first implementation exposes caller-filtered entity metadata and scalar
record list/read/create/update/delete routes. It uses the existing human session,
requires CSRF on mutations and delegates all record semantics to
`GenericRecordService`. Relationship, advanced query and service-identity
contracts remain unimplemented.

See [ADR-006](../decisions/ADR-006-api-frontend-boundaries.md).

## Ownership and dependency direction

```text
HTTP JSON controller
        ↓
application service contract
        ↓
resolved metadata + Access + record/query services
        ↓
controlled persistence and domain events
```

Controllers translate HTTP input, identity and output. They do not query DBAL,
compose metadata, decide permissions or implement entity-specific CRUD. The same
application services may support console, tests and future integration adapters
without routing those consumers back through HTTP.

## Resource model

The initial generic surface is organized around resolved metadata:

- `/api/v1/metadata/entities` discovers accessible entity summaries;
- `/api/v1/metadata/entities/{entity}` returns the accessible consumer contract
  for one entity, including fields, relationships, capabilities and layouts;
- `/api/v1/entities/{entity}/records` represents a generic record collection;
- `/api/v1/entities/{entity}/records/{recordId}` represents one record.

`{entity}` is the stable metadata machine name and `{recordId}` is an opaque
record identity string. Database table/column names, metadata source layers and
extension filesystem paths are never API identity.

Entity-specific controllers or routes are not required for administrator-defined
entities. Specialized platform operations may receive explicit endpoints only
when they are registered capabilities rather than hidden CRUD exceptions.

## HTTP and representation rules

- requests and responses use JSON for the initial generic API;
- ordinary create/read/update/delete behavior uses the corresponding HTTP method
  semantics and status codes;
- a single successful resource uses `{"data": {...}, "meta": {...}}`;
- a successful collection uses `{"data": [...], "meta": {...}, "links": {...}}`;
- `meta` and `links` are open for additive protocol data but cannot redefine the
  resource payload;
- timestamps cross the boundary as explicit timezone-aware strings;
- concurrency-enabled resources expose a token and reject stale writes; the
  Generic Record implementation contract will choose its exact header/field form;
- absent and explicit `null` remain distinct where field metadata allows it.

The exact filter, sort, pagination, relationship, bulk and action syntax belongs
to the Record/Query implementation contracts. It must be generic and
metadata-validated; this decision does not invent a complete query language.

## Error contract

Errors use one predictable shape:

```json
{
  "error": {
    "code": "stable_machine_code",
    "message": "Human-readable summary",
    "details": {},
    "fieldErrors": {},
    "traceId": "diagnostic-correlation-id"
  }
}
```

`code` is stable enough for a client decision. `message` is safe for people and
may be localized later. `details` and `fieldErrors` contain structured,
non-sensitive context. `traceId` correlates a response with server diagnostics;
stack traces, SQL and secrets never cross the API boundary.

Validation, concurrency, authentication, authorization, not-found and conflict
failures remain distinguishable through both HTTP status and machine code.

## Metadata exposure

API consumers receive a projection of resolved metadata appropriate to their
identity and requested operation. They do not receive administrator-only schema
controls, inaccessible fields/actions, provenance internals or raw extension
configuration unless a later contract explicitly requires them.

The projection describes behavior; the API does not create a parallel entity,
field, relationship or layout model. Open extension-defined keys remain open only
in namespaces whose contracts allow them, and unsupported handler keys fail
explicitly.

## Security boundary

- the server authenticates the caller before protected application services run;
- the Access Engine authorizes entity, record, field and action behavior on the
  server for every consumer;
- metadata filtering and hidden UI controls reduce disclosure but are not the
  enforcement mechanism;
- same-origin human UI may use Symfony session authentication and CSRF protection;
- service identities and non-session credentials remain deferred to identity and
  authentication decisions;
- cross-origin access is disabled unless a later security contract enables it.

## Versioning and compatibility

The major URL segment is the external HTTP compatibility boundary. Additive
fields and capabilities may appear within a major version when clients are
required to ignore unknown optional members. Removing or changing established
semantics requires a new major version or an explicit migration policy.

No endpoint is supported merely because this document names its shape. The first
implementation Task Contract must declare endpoint maturity, compatibility and
test evidence. Experimental extension endpoints cannot silently become core API.

## Acceptance direction

- one administrator-defined entity is usable without handwritten controller code;
- all generic routes consume application services and resolved metadata;
- Access denial is identical in authority regardless of client type;
- response/error envelopes and compatibility behavior have contract tests;
- API docs/schemas are derived from declared contracts and metadata rather than
  separately maintained entity lists;
- no business entity name appears in generic core controllers.

## Explicitly deferred

- exact record query/filter/pagination/bulk syntax;
- relationship link/unlink representation;
- service/API identity and credential models;
- webhooks, n8n callbacks and asynchronous delivery;
- public extension SDK stability and custom endpoint registration;
- API schema/documentation tooling.
