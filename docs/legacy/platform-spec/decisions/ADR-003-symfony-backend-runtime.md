# ADR-003 — Symfony Backend Runtime

Status: **Accepted**

## Context

FluidWeb already runs on Symfony with dependency injection, attribute routing,
Security, Console, Twig, UID support and EventDispatcher. Its metadata and
dynamic-schema capabilities are application services built on those framework
contracts.

The architecture reset must decide whether this is reusable foundation or a
reason to restart the application.

## Options considered

### Option A — Keep Symfony as the backend framework

Advantages:

- preserves a working, supported runtime and its existing integrations;
- retains standard container, routing, security and console boundaries;
- allows custom metadata behavior without inventing a replacement web framework;
- avoids rewriting installer and runtime work that is independent of product features.

Disadvantages:

- existing application services still require refactoring;
- Symfony does not provide a metadata-driven business platform by itself.

### Option B — Restart on another backend framework or language

Advantages:

- permits a different ecosystem or programming model.

Disadvantages:

- discards working infrastructure without evidence of a framework blocker;
- recreates solved concerns before delivering usable record behavior;
- does not remove the intrinsic complexity of dynamic metadata and schema changes.

### Option C — Retain isolated Symfony components but replace FrameworkBundle

Advantages:

- maximum control over runtime composition.

Disadvantages:

- creates a custom framework shell FluidWeb would have to maintain;
- loses convention and integration while solving no demonstrated product problem.

## Decision

Symfony remains FluidWeb's backend application framework.

FluidWeb-specific metadata, record, access and extension capabilities remain
application-layer services. They must use stable Symfony seams where those seams
fit, including dependency injection, events, security authorization and console
commands, without forcing domain semantics into framework-specific objects.

## Why

The audit found architecture and prioritization debt, not a Symfony limitation.
Replacing the framework would increase risk while leaving the difficult product
work unchanged.

## Consequences

- existing Symfony runtime, security, Twig setup and console commands are retained;
- direct database writes in HTTP controllers are refactoring targets;
- future access enforcement should integrate with Symfony Security at a service boundary;
- future background execution should evaluate Symfony Messenger before inventing a queue runtime;
- frontend architecture remains a separate decision;
- using Doctrine DBAL rather than Doctrine ORM for dynamic entities remains valid.

## Revisit conditions

Reconsider only if a concrete required capability cannot be implemented safely on
supported Symfony versions, or measured operational constraints show the runtime
is unsuitable.

## References

- `app/composer.json`
- `app/config/services.yaml`
- `app/config/packages/security.yaml`
- `app/src/Platform/Metadata/MetadataManager.php`
