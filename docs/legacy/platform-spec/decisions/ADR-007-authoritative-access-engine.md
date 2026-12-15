# ADR-007 — Authoritative RBAC, Team and Ownership Access Engine

Status: **Accepted contract; implementation pending**

## Context

FluidWeb already stores internal users, teams, roles, direct user-role links,
team-role links and user-team membership. Role administration stores generic
create/read/edit/delete settings by entity machine name. No application service
currently resolves those assignments or enforces them.

The Generic Record Engine cannot become authoritative while controllers, UI code
or individual repositories interpret role JSON independently. Access semantics
must be deterministic for single-record checks and list filtering, and must remain
generic for administrator- and extension-defined entities.

EspoCRM provides the conceptual benchmark: roles may be assigned directly or
inherited through teams, multiple roles grant the more permissive result, regular
users start with minimal access, and field restrictions refine record access.
FluidWeb reimplements those concepts through its own contracts and source.

## Options considered

### Option A — Keep authorization in controllers and Symfony role strings

Advantages:

- uses the current `ROLE_ADMIN`/`ROLE_USER` integration;
- requires few new classes.

Disadvantages:

- cannot express metadata-defined entity, record and field behavior;
- duplicates policy between HTML, API, queries and background consumers;
- makes list filtering and direct record checks diverge;
- encourages entity-specific controllers.

### Option B — Introduce a general attribute-based policy language now

Advantages:

- can express arbitrary contextual conditions;
- may support future unusual policies.

Disadvantages:

- ABAC is not a current product requirement;
- adds an evaluator, policy language and administration model before Generic
  Records exist;
- makes safety and explainability substantially harder.

### Option C — Centralize RBAC with team and ownership constraints

Advantages:

- matches the intended EspoCRM-style product model;
- fits the existing schema and role document;
- remains understandable to administrators;
- produces reusable record predicates for both checks and queries;
- can be extended later through named capabilities without replacing the core.

Disadvantages:

- canonical owner/team facts must be supplied by the future Record Engine;
- field and multi-role merge behavior must be specified carefully;
- special operations require later explicit contracts.

## Decision

FluidWeb chooses Option C.

One Access Engine resolves an active internal user's administrator flag, direct
roles, team memberships and roles inherited through every team. Regular-user
access is default-deny. Administrators receive an explicit centralized bypass;
callers must not reproduce that bypass privately.

Entity permissions use `create`, `read`, `edit` and `delete`. Create is a boolean
grant. Read/edit/delete use `all`, `team`, `own` and `no`. Multiple roles combine
as grants. FluidWeb preserves the union of constraints: `team` from one role and
`own` from another means team **or** own, rather than flattening them to one token.
`all` dominates and `no` contributes nothing.

The Record Engine supplies canonical record facts to Access: owner user ID and
team IDs. Access does not inspect arbitrary fields or database columns to infer
ownership. Default team is a creation default and does not enlarge membership or
permission scope.

Field read/edit rules refine roles that already grant the corresponding record
operation. They can restrict a field but never grant entity or record access.
Absent field rules preserve the current role behavior: all fields allowed by the
record operation unless explicitly restricted.

The same resolved constraint drives single-record decisions and collection query
filtering. Symfony voters, controllers, navigation and frontend metadata are
adapters/projections over this service, not parallel policy authorities.

## Why

This is the smallest model that provides familiar company permissions and safely
unblocks Generic Records. It preserves existing data structures, avoids a generic
policy language, and gives every consumer one explainable server-side answer.

## Consequences

- no role or missing entity permission denies a regular user;
- role assignment order and database row order cannot affect a decision;
- all team memberships contribute roles; default team has no special grant power;
- own/team unions remain representable for list queries and record checks;
- edit and delete require read access as well as their own grant;
- field decisions are evaluated only from roles applicable to the requested
  record operation;
- inactive users are rejected by authentication and cannot obtain an Access
  context;
- navigation and UI visibility can be derived from Access but cannot enforce it;
- Generic Record queries must apply Access constraints before pagination,
  aggregation or returned counts;
- relationship actions, special permissions, external identities and ABAC remain
  separate future contracts;
- implementation evidence is required before `access_engine` becomes
  authoritative or `generic_record_engine` is unblocked.

## Revisit conditions

Revisit the policy model only when a concrete product requirement cannot be
represented by entity operations, owner/team constraints, field restrictions and
named special capabilities. Do not generalize to ABAC from hypothetical needs.

## References

- [EspoCRM role management](https://docs.espocrm.com/administration/roles-management/)
- [EspoCRM user/team concepts](https://docs.espocrm.com/administration/users-management/)
- `app/src/Controller/RoleController.php`
- `app/src/Security/PlatformUser.php`
- `app/src/Platform/Migration/Migration202611120001CreatePlatformSchema.php`
- `docs/platform-spec/sections/14-authorization-access.md`
