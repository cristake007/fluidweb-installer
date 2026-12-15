# 01 — Infrastructure & Deployment

Status: **EXPLAINED / ACTIVE DISCUSSION**

This document starts from product requirements, not from FluidWeb's current installer or current Docker files.

## Goal

Define the environments in which FluidWeb is expected to run and the boundary between application architecture and deployment tooling.

## Initial requirements already stated by the product owner

### R1 — Official deployment model

**DECIDED**

FluidWeb production is officially container-only and uses OCI-compatible application artifacts.

Direct host-native application installation is unsupported.

The application must remain independent of a specific orchestrator such as Docker Compose or Kubernetes.

Detailed decision:

- [01.1 — Official Deployment Model: Container-Only](01.1-container-deployment.md)
- [ADR-001 — Official Container-Only Production Deployment](../decisions/ADR-001-container-only-deployment.md)

### R2 — Database support direction

**DECIDED**

PostgreSQL is the authoritative initial database and the only database currently
supported for production. Database-specific behavior must be isolated behind
explicit persistence/schema boundaries so a future second database does not
require an application-wide rewrite.

FluidWeb does not claim multi-database support until a named second database has
its own implementation and integration evidence.

Detailed decision:

- [04 — Database and Persistence Platform](04-database-persistence.md)
- [ADR-004 — PostgreSQL-First Database Policy](../decisions/ADR-004-postgresql-first-database-policy.md)

## Investigation inventory

Each topic below will be explained and decided individually.

### 1. Deployment forms

Status: **DECIDED**

Official production deployment is container-only using OCI-compatible application artifacts.

Direct host-native application installation is unsupported.

The standard single-server deployment method is also now decided:

- Docker Compose is the official supported production deployment for a standard single-server installation.
- The underlying application images remain OCI-compatible and orchestrator-independent.

Detailed decision:

- [01.2 — Official Single-Server Deployment: Docker Compose](01.2-docker-compose-single-server.md)
- [ADR-002 — Docker Compose as the Official Single-Server Deployment](../decisions/ADR-002-docker-compose-single-server.md)

Still open as separate future decisions:

- whether Kubernetes is officially supported;
- whether Podman is officially supported;
- whether managed container platforms are official support targets;
- which non-Compose deployment forms are represented in CI.

### 2. Operating-system support

Status: **UNREVIEWED**

Questions:

- Linux-only production?
- Which distributions, if direct installation is supported?
- Is Windows Server a requirement?
- Is macOS only a development environment?

### 3. Web server and reverse proxy

Status: **UNREVIEWED**

EspoCRM documents Apache, Nginx and IIS separately and also documents reverse-proxy/container patterns.

Questions for FluidWeb:

- Does FluidWeb care which reverse proxy is used?
- Should application containers expose HTTP internally and leave TLS to the proxy?
- Do we officially support Nginx, Apache, Caddy, Traefik or only standard reverse-proxy behavior?

### 4. Application runtime processes

Status: **UNREVIEWED**

Potential process types:

- HTTP application;
- command/CLI runtime;
- scheduled-job runner;
- queue workers;
- WebSocket/realtime process;
- background maintenance;
- one-off migration/upgrade process.

We need to decide which processes exist and which can scale independently.

### 5. Stateless vs persistent application containers

Status: **UNREVIEWED**

Questions:

- What is allowed on local container disk?
- Where do uploaded files live?
- Where do generated files live?
- Where does cache live?
- Can an application container be destroyed and recreated without losing business data?

### 6. Configuration and secrets boundary

Status: **UNREVIEWED**

Questions:

- environment variables;
- secret files/stores;
- instance database configuration;
- mutable administrator settings;
- startup validation;
- secret rotation.

Detailed configuration semantics belong in section 03.

### 7. Database service topology

Status: **UNREVIEWED**

Questions:

- external DB vs bundled Compose DB;
- supported DBMS matrix;
- connection pooling;
- replicas/read-only connections;
- migration ownership;
- backup ownership.

Detailed database architecture belongs in section 04.

### 8. File/object storage topology

Status: **UNREVIEWED**

Possible backends:

- local persistent filesystem;
- shared/network filesystem;
- S3-compatible object storage;
- cloud-specific adapters.

Detailed file semantics belong in section 19.

### 9. Scheduled tasks and workers

Status: **UNREVIEWED**

Questions:

- cron-triggered scheduler;
- long-running workers;
- queue backend;
- distributed locking;
- retry and failure handling;
- duplicate execution prevention.

Detailed behavior belongs in section 17.

### 10. Realtime / WebSocket support

Status: **UNREVIEWED**

Questions:

- Is realtime a core requirement?
- WebSockets, SSE, polling or abstraction?
- Does realtime require a separate service?

### 11. Health, readiness and operational status

Status: **UNREVIEWED**

Potential requirements:

- liveness;
- readiness;
- database connectivity;
- storage connectivity;
- worker status;
- migration/version status;
- diagnostic output safe for operators.

Detailed observability belongs in section 29.

### 12. Install, upgrade, rollback and restore

Status: **UNREVIEWED**

Questions:

- installer vs deployment package;
- image-based releases;
- release artifacts;
- database migrations;
- pre-upgrade backup;
- rollback limits;
- disaster recovery.

Detailed lifecycle belongs in section 30.

### 13. Scaling

Status: **UNREVIEWED**

Questions:

- multiple HTTP application instances;
- session storage;
- shared cache;
- shared file storage;
- worker scaling;
- scheduled-job singleton behavior.

No requirement should be added merely because "enterprise software does it." We first decide whether the architecture should permit it and what cost that imposes.

### 14. External dependencies

Status: **UNREVIEWED**

Potential infrastructure dependencies:

- relational database;
- Redis/cache;
- queue/broker;
- object storage;
- SMTP;
- search engine;
- WebSocket broker.

For each dependency we must decide whether it is:

- mandatory;
- optional;
- replaceable through adapters;
- bundled for simple deployment.

## EspoCRM reference points

The official EspoCRM documentation treats server configuration, Docker, installation, upgrading, WebSocket deployment, backup/restore, performance and moving servers as distinct operational concerns.

EspoCRM is useful here as a completeness reference, not as a mandatory deployment model.

## Next discussion

Deployment form is now decided.

The next infrastructure slice should be discussed separately before documentation is finalized.
