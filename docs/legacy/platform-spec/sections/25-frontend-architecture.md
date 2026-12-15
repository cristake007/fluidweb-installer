# 25 — Frontend Architecture

Status: **IMPLEMENTED EXPERIMENTAL WORKSPACE; richer client technology not selected**

## Decision summary

FluidWeb keeps its working Twig setup and administration screens. The future
generic record workspace is a replaceable consumer of the versioned JSON API and
resolved presentation metadata. It may be served from the same Symfony origin;
this decision does not select a JavaScript framework or separate deployment.

See [ADR-006](../decisions/ADR-006-api-frontend-boundaries.md).

The first workspace is delivered by the existing Twig shell and one small,
framework-free browser client. It discovers accessible entities and scalar fields
through `/api/v1`, then renders generic list/detail/create/edit/delete behavior.
This is initial evidence for the boundary, not a decision that all future client
behavior must remain framework-free.

The workspace now also consumes resolved default `list`, `detail` and `edit`
layouts. Administration edits those layouts through the existing Entity Manager;
the client does not compose raw metadata or own layout authority.

## Delivery model

The initial application remains one deployable Symfony application:

- setup, login and existing administration may remain server-rendered;
- a generic workspace may be progressively introduced inside a Symfony-delivered
  page shell;
- all HTTP calls flow through one API client boundary rather than being scattered
  through components;
- a future separate client can replace the workspace without changing backend
  metadata, Access or record semantics.

Coexistence is intentional. Existing screens are not rewritten merely to make the
frontend uniform.

## Generic UI source of truth

The generic workspace consumes the caller-appropriate resolved metadata
projection. It discovers:

- accessible entities and navigation contributions;
- field types, read/edit behavior and validation hints;
- list, detail, edit, search and related layouts;
- relationship panels and registered actions;
- presentation dynamic logic and extension-defined handler keys.

The client does not compose administrator/database/file/extension metadata layers
and does not infer behavior from database schema. It may cache resolved metadata
only with an explicit version/invalidation contract.

## Component boundary

Generic pages render through registries keyed by platform contracts such as field
type, layout element or registered action. Core supplies reusable platform
components. Extensions may register handlers through open metadata namespaces and
declared frontend extension seams.

No core component switches on business entities such as CRM, Training,
Certification, Industrial or Invoicing. Unknown required handler keys fail
visibly instead of silently falling back to incorrect behavior.

## State ownership

- server state comes from the API and is not reimplemented as client domain truth;
- edit buffers, selection, open panels and transient filters are client state;
- resolved metadata governs available presentation behavior;
- the Access Engine governs authorization on the server;
- optimistic-concurrency failures force an explicit reload/resolve flow rather
  than silently overwriting newer data;
- URLs identify workspace location and record context sufficiently for refresh
  and navigation, independent of the eventual routing library.

## Security boundary

Hidden fields, disabled buttons, navigation filtering and dynamic logic improve
the experience but never authorize an operation. The API re-evaluates Access for
every read and write. The client does not receive or store database credentials,
server secrets or unrestricted metadata.

Same-origin delivery uses the Symfony session and CSRF contract. Cross-origin
delivery, browser token storage and service credentials are not implied by this
architecture.

## Extension and replaceability rules

- frontend extension contracts are capability-based, not page monkey-patches;
- an extension cannot require core to depend on its business module;
- extension assets must be discoverable and version-compatible before loading;
- the generic API remains usable without the first-party workspace;
- the first-party workspace does not call internal persistence endpoints that
  other authorized clients cannot model through declared contracts.

## Technology selection gate

A client framework/build tool may be selected only by an implementation slice
that compares at least:

- metadata-driven form/list composition and extension registration;
- accessibility, localization and browser support;
- bundle/update lifecycle in the existing image-based deployment;
- testability and long-term maintenance;
- same-origin security integration;
- measured interaction needs from the first Generic Record vertical slice.

Framework popularity alone is not evidence. A separate deployment requires an
additional operational and security decision.

## Acceptance direction

- one administrator-defined entity can render list/detail/create/edit behavior
  from metadata without an entity-specific component;
- UI and direct API clients observe the same Access and validation outcomes;
- extension field components register without core business switches;
- setup and administration remain functional during incremental workspace work;
- generic workspace behavior is testable against API/metadata fixtures;
- accessibility, localization and human-readable errors are acceptance concerns
  of the implementation slice, not optional polish.

## Explicitly deferred

- JavaScript/TypeScript framework and version;
- bundler, package manager policy and component library;
- client-side router and state library;
- separate frontend container/domain/CDN;
- offline behavior and native/mobile clients;
- final browser/accessibility support matrix.
