# FluidWeb architecture direction

FluidWeb is a platform first, not a CRM with plugins added later.

## Core responsibilities

The core may provide platform primitives such as users, teams, roles/access, organization settings, appearance, localization, working calendars, metadata, dynamic entity definitions, fields, relationships, layouts, schema management, generic CRUD/API behavior, dashboards, jobs, audit, files and extensions.

The core must not ship business applications. CRM, training, tasks, certification, industrial, invoicing and similar domains are optional extensions or metadata created by an administrator.

## Metadata and SQL

Metadata is the source of truth for user-created entity structure. The platform will materialize that structure into PostgreSQL through a controlled schema manager/rebuild mechanism. The goal is normal SQL tables, indexes and relationships rather than a single generic JSONB/EAV record store.

## Extensions

Extensions will be installable packages containing a manifest, metadata, optional Symfony/PHP services/listeners/jobs/actions, templates, translations and assets. A metadata-only extension must be possible.

Extensions may depend on core contracts but core must never depend on a business extension.

Installed packages live under the persistent application data volume and are
registered as operational state before enabled descriptors become metadata
sources. Package layout, manifest v1, isolation, deterministic dependency
ordering, resource contracts, and navigation composition are specified in
[Extension package and navigation contract](extensions.md).

## UI

The platform shell will be server-rendered with Symfony/Twig and Bootstrap, with Stimulus/HTMX or focused JavaScript for richer interactions. Complex builders may use focused JavaScript libraries without converting the whole product into a SPA.

## Repository and installed runtime

The Symfony project remains under `app/`. Production images are built by GitHub
Actions, published to GHCR and deployed by the official Espo-derived installer;
production hosts do not require a Git checkout. The repository-level
`compose.yaml` and its overlays remain a separate source-building environment
for local development and metadata integration tests. See
[Operations](operations.md).

## EspoCRM

EspoCRM is the main architectural and UX reference because its Entity Manager, Field Manager, Link Manager, Layout Manager, metadata/rebuild model, access concepts and extension packaging solve many of the same problems. FluidWeb is an independent implementation.
