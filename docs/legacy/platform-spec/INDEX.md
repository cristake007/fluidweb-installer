# FluidWeb Platform Specification — Master Index

This is an inventory, not an implementation order.

The purpose is to prevent major platform responsibilities from disappearing inside overly broad labels.

| # | Area | Status | Core questions |
|---|---|---|---|
| 00 | Product definition & boundaries | UNREVIEWED | What is FluidWeb? Who is it for? What is explicitly outside core? |
| 01 | Infrastructure & deployment | EXPLAINED | Containers, hosts, web servers, reverse proxies, processes, portability |
| 02 | Application runtime & framework | DECIDED | Symfony backend; DI, routing, console, security and runtime boundaries |
| 03 | Configuration & secrets | UNREVIEWED | Environment config, instance config, secrets, overrides, validation |
| 04 | Database & persistence platform | PARTIALLY IMPLEMENTED | PostgreSQL-first schema dialect and metadata/settings JSON persistence boundaries are implemented; broader record/query boundaries remain open |
| 05 | Metadata architecture | UNREVIEWED | Metadata domains, sources, merge rules, validation, caching, ownership |
| 06 | Schema lifecycle & migrations | PARTIALLY IMPLEMENTED | Fixed platform schema uses ordered versioned migrations; dynamic schema lifecycle remains governed separately by metadata contracts |
| 07 | Field type system | UNREVIEWED | Scalar, composite, virtual, computed, relation, file, custom field types |
| 08 | Relationship system | UNREVIEWED | Cardinalities, parent/polymorphic, topology, referential semantics |
| 09 | Generic record engine | IMPLEMENTED EXPERIMENTAL VERTICAL SLICE | Metadata-driven scalar CRUD/list, canonical owner/team facts, Access enforcement, versioned HTTP adapters and first workspace; advanced behaviors pending |
| 10 | Query, select, filtering & search | UNREVIEWED | Query model, filters, sorting, text search, pagination, traversal |
| 11 | Data integrity & duplicate prevention | UNREVIEWED | Uniqueness, duplicate rules, warning vs prevention, all write channels |
| 12 | Identity & user types | UNREVIEWED | Human users, admins, API/service users, system users, portal/external users |
| 13 | Authentication | UNREVIEWED | Passwords, sessions, tokens, API keys, OAuth/OIDC, LDAP, MFA |
| 14 | Authorization & ACL | IMPLEMENTED FOUNDATION | Authoritative default-deny direct/team RBAC, own/team record constraints, field restrictions and Generic Record/API integration |
| 15 | API architecture | IMPLEMENTED EXPERIMENTAL SURFACE | Versioned caller-filtered metadata and scalar record JSON adapters over application services; advanced query and service identity remain deferred |
| 16 | Events & hooks | UNREVIEWED | Domain events, hooks, ordering, transactions, extension handlers |
| 17 | Jobs, scheduler & queues | UNREVIEWED | Scheduled jobs, async work, queues, retry, workers, idempotency |
| 18 | Automation & external orchestration | UNREVIEWED | Native automation, webhooks, n8n boundary, workflow/BPM scope |
| 19 | Files & storage | UNREVIEWED | Local/object storage, attachments, file lifecycle, permissions, adapters |
| 20 | Email, notifications & communications | UNREVIEWED | SMTP, inbound mail, notifications, templates, SMS/provider boundaries |
| 21 | Calendar, time & working time | UNREVIEWED | Events, shared calendars, holidays, working time, leave, timezones |
| 22 | Audit, stream & history | UNREVIEWED | Change log, activity stream, compliance history, retention |
| 23 | Import & export | UNREVIEWED | CSV/XLSX/data import, validation, duplicate behavior, export, background execution |
| 24 | Modules & extensions | UNREVIEWED | Packaging, metadata/code contributions, dependencies, install/update/remove |
| 25 | Frontend architecture | IMPLEMENTED EXPERIMENTAL WORKSPACE | Twig administration retained; first generic workspace consumes metadata/API through one framework-free client seam; richer client technology remains deferred |
| 26 | Layout & UI metadata | IMPLEMENTED EXPERIMENTAL SUBSET | Default scalar list/detail/edit layout administration and Access-filtered Workspace consumption; richer layouts remain deferred |
| 27 | Localization, timezone & currency | UNREVIEWED | Languages, formatting, timezone rules, currency/conversion |
| 28 | Caching & performance | UNREVIEWED | Metadata cache, application cache, invalidation, database performance |
| 29 | Logging, monitoring & diagnostics | UNREVIEWED | Logs, health, metrics, tracing, admin diagnostics |
| 30 | Backup, restore, upgrade & rollback | UNREVIEWED | Releases, migrations, backups, restore, rollback, compatibility |
| 31 | Security model | UNREVIEWED | Threat boundaries, CSRF/CORS, encryption, rate limits, hardening, supply chain |
| 32 | Testing & quality model | UNREVIEWED | Unit/integration/system tests, supported matrices, compatibility tests |
| 33 | Developer & extension SDK | UNREVIEWED | Stable APIs, documentation, generators, extension developer experience |
| 34 | Engineering harness | UNREVIEWED | Product-owner → orchestrator → Codex workflow, guards, review, acceptance |
| 35 | Licensing, distribution & provenance | UNREVIEWED | Project license, third-party code, notices, distribution rules |
| 36 | Accessibility & browser/client support | UNREVIEWED | Accessibility targets, browser matrix, keyboard/mobile behavior |
| 37 | Data privacy & retention | UNREVIEWED | Personal data, retention, deletion/anonymization, export, audit requirements |
| 38 | Multi-instance / tenancy model | UNREVIEWED | Single instance, multi-tenant possibilities, tenant isolation, future compatibility |

## How this index evolves

Add areas when investigation proves that a responsibility is distinct enough to deserve its own design boundary.

Do not remove an area merely because FluidWeb will not implement it. Mark it **REJECTED** or **DEFERRED** and record why. This preserves the decision.
