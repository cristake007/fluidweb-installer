# Current State Reuse Decision

Status: **DECIDED; ordered continuation is in implementation**

## Purpose

This document reconciles the architecture reset with the repository at
`main` commit `60d488dae0852313b535129f98e234e58b3acaf8`. It prevents both
uncritical continuation and an unsupported full rewrite.

The audit found a real Symfony application with a tested metadata/schema
foundation, but not yet a usable business-application platform. The correct
response is targeted refactoring followed by one vertical record slice.

## Current capability truth

- runtime installation and release pipeline are experimental and not production-approved;
- metadata schema engine is authoritative and supported, but not production-approved;
- extension metadata is authoritative and supported, but runtime extension execution is not implemented;
- the Access Engine is authoritative, supported and consumed by Generic Records, API metadata projection and record operations;
- the Generic Record Engine has an experimental access-aware scalar CRUD/list core with its first same-origin API/workspace consumer; jobs and workflow execution do not exist;
- default scalar list/detail/edit layout administration and Access-filtered Workspace consumption are experimental; richer presentation components and Layout Sets are not implemented;
- no capability is currently marked `production_approved=true`.

## KEEP

Keep and evolve these foundations:

- Symfony backend runtime, DI, routing, Security, Console, Twig and events;
- container-only deployment and official Docker Compose single-server baseline;
- PostgreSQL as the initial authoritative database;
- resolved metadata as semantic source of truth;
- deterministic core/extension/administrator composition and provenance;
- controlled dynamic schema, destructive approval and optimistic concurrency;
- canonical relationship topology;
- extension package/metadata registry foundation;
- integration tests, engineering harness and debt ratchets;
- installer provenance and image-based production model.

`KEEP` does not mean every current class or API is frozen. It means the capability
and its accepted semantics survive.

## REFACTOR

Refactor before building dependent product layers:

| Current area | Required direction |
|---|---|
| `PlatformBootstrapper` fixed-schema SQL | Implemented as ordered, checksummed platform migrations with fresh-install and legacy-upgrade evidence in Issue #51 / PR #52 |
| PostgreSQL casts/types spread through metadata services | Schema behavior is behind `SchemaDialect` in Issue #53 / PR #54; covered metadata/settings JSON persistence uses `JsonValueCodec` and Doctrine JSON typing in Issue #55 / PR #56 |
| DBAL writes in controllers | Application services/repositories; controllers remain HTTP adapters |
| Large metadata manager/registry classes | Smaller services without creating a parallel semantic model |
| Custom smoke-only test style | Retain end-to-end smoke coverage and add a standard unit/integration test runner |
| Provisional users/teams/roles writes | Access decisions and Generic Record integration are authoritative; broader administration write hardening remains future work |
| Deferred metadata descriptors | Implement only when required by the next executable vertical slice |

## DROP OR STOP EXPANDING

The following directions are not architecture authority:

- treating the legacy `ROADMAP.md` checklist as sufficient product specification;
- adding field types solely to increase catalogue coverage before record execution needs them;
- direct controller-specific persistence paths;
- fixed platform upgrades hidden inside an idempotent bootstrap statement list;
- claiming multi-database support from DBAL usage alone;
- treating passing tests as proof that a capability is production-ready;
- adding business-domain entities or switches to core.

This classification does not delete the roadmap or existing code in this slice.
Removal happens only through bounded implementation contracts with compatibility evidence.

## DEFER

- archived polymorphic-parent implementation, until relationship requirements are confirmed by an executable record slice;
- additional metadata catalogue breadth without a current consumer;
- workflow, files, audit, stream and jobs;
- selection of a frontend framework;
- service/API identity and credential mechanisms;
- a second production database implementation.

## Ordered continuation

1. **Accept the architecture reconciliation.** Merge no runtime change with this documentation decision.
2. **Introduce platform migrations.** Baseline existing installations and preserve all platform/metadata identities and data.
3. **Create the PostgreSQL persistence/schema boundary.** Implemented for schema behavior and covered metadata/settings JSON persistence in Issues #53 and #55 / PRs #54 and #56, without claiming another database.
4. **Decide API and frontend boundaries.** Implemented as a versioned JSON adapter and replaceable same-origin frontend-consumer boundary in Issue #57 / PR #58; client technology and service authentication remain deferred.
5. **Make Access Engine authoritative.** Implemented in Issue #61 / PR #62: direct and team roles, entity/field decisions, default-deny administrator handling and shared record/query constraint algebra.
6. **Deliver one Generic Record vertical slice.** The application/persistence core creates, reads, updates, deletes and lists administrator-defined scalar entities through metadata and Access in Issue #63 / PR #64. Issue #65 / PR #66 adds the minimal versioned JSON adapters and a workspace inside the existing Twig application, completing the first experimental scalar vertical slice.
7. **Re-audit the metadata foundation.** Keep, adapt or remove deferred contracts based on evidence from the vertical slice.

## Full-rewrite threshold

A full rewrite is justified only if a decided product requirement cannot be met
without replacing most accepted foundations, or if the first Generic Record
vertical slice demonstrates that the metadata/schema contracts cannot safely own
runtime records.

Neither condition is currently proven. Starting over now would discard working
infrastructure while preserving the same unsolved domain complexity.
