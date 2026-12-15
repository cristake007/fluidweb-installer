# 14 — Authorization and Access Engine

Status: **IMPLEMENTED FOUNDATION; consumer integration pending**

## Decision summary

FluidWeb uses centralized, default-deny RBAC with direct roles, team-inherited
roles, record ownership/team constraints and field-level restrictions. The
Access Engine is the only semantic authority. Symfony Security, APIs, queries,
navigation and UI delegate to it.

See [ADR-007](../decisions/ADR-007-authoritative-access-engine.md).

## Boundary with authentication

Authentication establishes an active identity. Authorization answers what that
identity may do.

The initial Access subject is an authenticated internal user with:

- stable user ID;
- administrator flag;
- all team memberships;
- optional default team, which must be one of those memberships;
- all directly assigned roles;
- all roles inherited through every team membership.

`ROLE_USER` proves only that Symfony authenticated an internal user.
`ROLE_ADMIN` may select the centralized administrator path, but entity decisions
still flow through the Access service. Inactive users do not receive a subject.

Portal, external, API/service and system identities require later identity and
authentication contracts. They are not simulated as internal users.

## Current compatible role document

The existing role JSON remains the initial persistence shape:

```json
{
  "entities": {
    "example_entity": {
      "create": true,
      "read": "team",
      "edit": "own",
      "delete": "no",
      "fields": {
        "confidential_note": {
          "read": false,
          "edit": false
        }
      }
    }
  }
}
```

Entity and field keys are resolved metadata machine names. Access does not create
a second entity/field catalogue. Unknown or orphaned keys are configuration
diagnostics and never cause schema deletion or an implicit grant.

`fields` is optional for backward compatibility. An absent field entry inherits
the record operation. A field entry may contain boolean `read` and `edit`; absent
members inherit. `edit=true` with `read=false` is invalid because an editable
field must also be readable.

Malformed permission documents fail explicitly during administration/validation
and fail closed during runtime resolution. They are never silently interpreted as
administrator or unrestricted access.

## Entity operations

The initial generic operations are:

| Operation | Stored value | Meaning |
|---|---|---|
| `create` | boolean | May start creation of this entity type |
| `read` | `all`, `team`, `own`, `no` | Which existing records may be returned |
| `edit` | `all`, `team`, `own`, `no` | Which readable records may be changed |
| `delete` | `all`, `team`, `own`, `no` | Which readable records may be deleted |

For a regular user, missing role, entity or operation data means deny. Edit and
delete require both a matching read constraint and their own matching constraint.
Create does not imply read; a later workflow may intentionally permit submission
without list/detail access, but returned representations still require read.

Administrator access is a separate explicit result, not a synthetic role with
hard-coded entity keys.

## Record facts and constraint algebra

The Record Engine supplies a canonical fact object:

```text
recordId
ownerUserId: string|null
teamIds: set<string>
```

These facts come from canonical record ownership/team contracts. Access must not
guess them from conventional names such as `assigned_user_id`, custom fields or
ad-hoc joins.

Each scope contributes a predicate:

- `all` → true;
- `team` → record team IDs intersect the subject's team IDs;
- `own` → record owner user ID equals the subject user ID;
- `no` → false.

Applicable roles combine by logical OR. Therefore `team` plus `own` remains:

```text
record.teamIds intersects subject.teamIds
OR record.ownerUserId equals subject.userId
```

It is not flattened to `team`, because a user's own record is not guaranteed to
carry one of the user's teams. `all` makes the union unrestricted. Duplicate
roles and assignment order do not change the result.

## Direct and team role resolution

Resolution uses the union of:

1. roles linked directly through `platform_user_role`;
2. roles linked through every `platform_user_team` membership and
   `platform_team_role`.

Duplicate role IDs are evaluated once. The default team is validated and exposed
for creation defaults, but receives no higher permission priority. Removing a
membership removes its inherited role and its contribution to `team` matching on
the next resolved context.

The runtime implementation must produce an explainable snapshot containing the
subject, contributing role IDs, team IDs and normalized grants. Caches require an
explicit invalidation/version contract when assignments or role documents change.

## Field-level rules

Field rules are restrictions inside an already applicable role:

- field read requires record read;
- field edit requires record edit and field read;
- field rules never turn `no` record access into access;
- system identity/concurrency fields may receive mandatory server restrictions in
  a later Record contract even when a role omits them.

For a concrete record and operation, first select roles whose entity constraint
matches that record. The field is allowed when at least one such role leaves the
field unrestricted or explicitly allows it. An explicit restriction in one role
does not cancel a grant from another applicable role; role composition remains
grant-oriented and deterministic.

For create, only roles with `create=true` participate and field `edit` controls
which submitted fields may be written. Unknown submitted or unreadable fields are
rejected or removed according to the future Record input contract; they are never
written merely because the client sent them.

## Collection/query enforcement

The Access Engine returns a normalized query constraint using the same algebra as
single-record checks. The Generic Record query layer must combine it with user
filters before executing the query.

Access filtering happens before:

- pagination and cursors;
- totals, aggregates and facets;
- sorting results returned to the caller;
- full-text candidates;
- relationship collections and exports.

Fetching an unrestricted page and filtering it in PHP or the browser is
forbidden: it leaks counts/data and produces incomplete pages. A record fetched
by ID is checked against the same normalized constraint.

## Navigation and metadata projection

An entity can be presented as readable when the resolved read constraint is not
false. Create-only access may expose an explicit create entry without exposing a
record list. Field/layout metadata returned to a caller is projected using field
read/edit decisions.

These projections reduce disclosure and produce a usable interface. They do not
authorize the subsequent API call; the server evaluates Access again.

## Symfony and application integration

The implementation boundary is:

```text
authenticated PlatformUser
        ↓
Access context resolver
        ↓
normalized entity/record/field decision + query constraint
        ↓
Generic Record application service
        ↓
HTTP/console/background adapter
```

A Symfony voter may adapt framework checks to this service. It must not carry a
separate role merge algorithm. Controllers do not read `platform_role.permissions`
or assignment tables directly. Generic Record services enforce Access even when
called outside HTTP.

## Implemented foundation

The authoritative foundation now consists of:

- `AccessContextResolver`, which validates an active platform user and resolves
  deterministic, deduplicated direct and all-team role assignments;
- `RolePermission`, which strictly parses the compatible role document and rejects
  malformed or unsupported permission data;
- `AccessConstraint`, which preserves the union and intersection algebra used by
  both concrete-record checks and future collection queries;
- `ResolvedAccess`, which centralizes default denial, administrator bypass,
  entity operations and field decisions.

The PostgreSQL-backed `access-engine-smoke.php` suite verifies these semantics
against the real assignment tables. Generic Record storage and consumers are
still deferred; no controller or framework-specific voter is treated as a second
authorization authority.

## Extension boundary

Extensions may contribute entities/fields and later register named permission
capabilities through declared open metadata namespaces. Core does not switch on
business modules or entity names. An extension cannot bypass mandatory server
Access or redefine the meaning of core `all/team/own/no` scopes privately.

## Verified implementation acceptance matrix

The focused integration suite proves:

- regular user with no roles is denied;
- administrator receives the centralized bypass;
- direct role grants work;
- roles inherited from multiple teams work;
- duplicate direct/team assignment is deterministic;
- `own + team` remains a union for checks and query constraints;
- read is required for edit/delete;
- default team does not expand permissions;
- field restriction cannot grant record access;
- a grant from one applicable role survives a restriction from another;
- malformed permission data fails closed and visibly;
- list filtering and record-by-ID decisions agree.

## Explicitly deferred

- role/user/team administration services and assignment UI;
- canonical Record Engine storage for owner/team facts;
- relationship link/unlink and action permissions;
- assignment, export, stream, audit and other special permissions;
- baseline/mandatory roles;
- portals, external users, service identities and API credentials;
- ABAC and arbitrary policy expressions;
- Access-context caching.
