# 02 — Application Runtime and Framework

Status: **DECIDED**

## Decision summary

FluidWeb keeps Symfony as its backend application framework. This decision covers
the HTTP kernel, dependency injection, routing, security integration, console
commands, configuration and application lifecycle.

See [ADR-003](../decisions/ADR-003-symfony-backend-runtime.md).

## Current reusable foundation

- Symfony FrameworkBundle and Runtime;
- autowired and autoconfigured services;
- tagged extension points for metadata capabilities;
- attribute-routed controllers;
- Symfony Security authentication and CSRF protection;
- Twig for the current setup and administration screens;
- Console commands for platform operations;
- EventDispatcher contracts for metadata lifecycle events;
- Doctrine DBAL connection management.

## Required boundaries

### HTTP boundary

Controllers translate HTTP input and output. They must not own schema lifecycle,
authorization policy or direct persistence workflows. Existing direct controller
DBAL writes are pre-existing debt to move behind application services.

### Platform service boundary

Metadata, access, records and extensions expose application services independent
of individual controllers. Generic Record Engine will be such a service boundary,
not a collection of entity-specific controllers.

### Framework integration boundary

FluidWeb uses Symfony contracts when they solve infrastructure concerns. Product
semantics remain explicit FluidWeb contracts so metadata resolution is not
silently replaced by framework configuration or ORM mapping.

### Frontend boundary

Twig remains valid for setup and existing administration pages. This does not
require the future generic record workspace to be Twig-only. The workspace is a
replaceable consumer of the versioned JSON boundary and may initially be served
from the same Symfony origin. See
[ADR-006](../decisions/ADR-006-api-frontend-boundaries.md) and the
[frontend specification](25-frontend-architecture.md).

## Acceptance direction

- supported Symfony versions are locked reproducibly;
- framework upgrades run the application integration suite;
- controllers remain thin and authorization is enforced server-side;
- extension services enter through declared DI tags/contracts;
- no business extension becomes a core dependency;
- runtime health does not silently hide migration or metadata failures.

## Open questions

- exact Generic Record query and endpoint contracts;
- frontend framework/component implementation choice;
- Messenger transport and worker topology;
- cache pools and metadata cache invalidation.
