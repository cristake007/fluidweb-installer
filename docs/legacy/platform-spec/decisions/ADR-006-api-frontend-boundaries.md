# ADR-006 — Versioned JSON API and Replaceable Frontend Boundary

Status: **Accepted**

## Context

FluidWeb has a reusable Symfony runtime, server-rendered setup and administration
pages, and an authoritative metadata/schema foundation. It does not yet have an
authoritative Access Engine, Generic Record Engine or generic record workspace.

The first record vertical slice needs a stable dependency direction before those
subsystems are implemented. Without it, controllers could become persistence
services, UI code could become an authorization layer, or a frontend technology
choice could force a second application runtime before the product proves that it
needs one.

This decision establishes the minimum boundary. It does not declare a public API
implemented or stable, and it does not choose a client framework.

## Options considered

### Option A — Server-render every product workflow directly through Twig

Advantages:

- reuses the current delivery model;
- requires no client build tool or separate runtime.

Disadvantages:

- does not establish the JSON integration boundary already required by Generic
  Records and future external consumers;
- risks coupling generic record behavior to page controllers;
- makes a later richer workspace more expensive to isolate.

### Option B — Select and deploy a separate single-page application now

Advantages:

- creates a strong physical frontend/backend boundary immediately;
- supports a highly interactive workspace.

Disadvantages:

- selects a framework, build chain and deployment topology without product
  evidence;
- duplicates operational and authentication concerns before one record slice
  exists;
- does not by itself prevent business logic or authorization from leaking into
  the client.

### Option C — Keep one Symfony application and establish an API-consumer seam

Advantages:

- keeps setup and administration pages that already work;
- gives Generic Records one versioned, metadata-driven HTTP boundary;
- permits a progressively enhanced or richer generic workspace without making
  its framework part of backend semantics;
- allows a separate frontend deployment later if evidence justifies it.

Disadvantages:

- server-rendered and client-consumed screens will coexist for a time;
- the API contract must be designed and tested even for same-origin consumers;
- client framework selection remains a later implementation decision.

## Decision

FluidWeb chooses Option C.

Symfony application services own metadata, Access and record behavior. Versioned
JSON controllers are thin HTTP adapters over those services. Frontend code is a
consumer of the same application contracts and never owns persistence,
authorization or metadata composition.

The API will be resource-oriented JSON under a major-version prefix beginning
with `/api/v1` when the first endpoints ship. Generic entity and record identity
comes from resolved metadata and record IDs, not from entity-specific controllers.
The API exposes only resolved consumer contracts; it does not expose database
schema details or the individual metadata composition layers.

Existing Twig setup and administration screens remain supported. The future
generic record workspace is isolated behind an API client and metadata-driven
component registry. It may initially be delivered from the same Symfony origin.
No JavaScript framework, build tool, component library or separate deployment is
selected by this decision.

Human same-origin requests may use the existing Symfony session and CSRF model.
Service identities, tokens, API keys, OAuth/OIDC and cross-origin policy require
their own identity/authentication decisions. Every transport remains subject to
server-side Access decisions.

## Why

This is the smallest boundary that supports the planned Generic Record JSON API
and UI while preserving working Symfony screens. It prevents transport and
frontend choices from becoming domain authority, but does not spend time on a
second runtime or client stack before the first vertical slice supplies evidence.

## Consequences

- API controllers must not query DBAL directly or implement Access policy;
- the Generic Record Engine, not a controller, will own CRUD and query semantics;
- resolved metadata drives generic resource, field, relationship, layout and
  action discovery;
- client-side visibility and dynamic behavior are presentation only, never an
  authorization decision;
- API major versions define HTTP compatibility boundaries, while internal PHP
  services may evolve through their own contracts;
- API response and error shapes are shared across generic endpoints;
- extension-defined UI handlers use open metadata keys and registered components,
  not business switches in core;
- API compatibility begins only when an implementation contract declares an
  endpoint supported; this ADR alone creates no public stability promise;
- exact query syntax, service authentication and frontend technology remain
  explicit later decisions.

## Revisit conditions

Revisit the physical frontend deployment when measured security, scaling,
release-independence or client requirements cannot be met by same-origin delivery.
Revisit the transport style only if a concrete integration cannot be represented
safely through the resource-oriented JSON contract.

## References

- `docs/platform-spec/sections/02-application-runtime-framework.md`
- `docs/platform-spec/sections/15-api-architecture.md`
- `docs/platform-spec/sections/25-frontend-architecture.md`
- `docs/platform-spec/CURRENT-STATE-REUSE.md`
- `ROADMAP.md` — Generic Record Engine and Generic Record UI gates
