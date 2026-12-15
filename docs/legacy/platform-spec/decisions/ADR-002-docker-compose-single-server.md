# ADR-002 — Docker Compose as the Official Single-Server Deployment

Status: **Accepted**

## Context

FluidWeb has already decided to support production deployment only through OCI-compatible containers.

Container images alone do not define how a normal operator should wire and operate all required services on a single server.

The project needs one simple, reproducible and supportable installation path without coupling core application behavior to a specific orchestrator.

## Options considered

### Option A — Official Docker Compose single-server deployment

FluidWeb publishes and maintains a production Compose deployment.

Advantages:

- straightforward installation;
- reproducible support target;
- clear operational documentation;
- practical CI target;
- lower operator complexity;
- no need for Kubernetes for normal installations.

Disadvantages:

- Compose becomes a maintained compatibility surface;
- release engineering must test deployment configuration;
- care is needed to prevent Compose assumptions from leaking into application code.

### Option B — Publish OCI images only

Operators build their own deployment topology.

Advantages:

- minimal deployment surface maintained by FluidWeb;
- maximum operator freedom.

Disadvantages:

- every installation may differ;
- higher operator knowledge required;
- harder support and troubleshooting;
- no canonical simple production topology;
- more room for insecure or incorrect deployments.

## Decision

FluidWeb will provide Docker Compose as the official supported production deployment for standard single-server installations.

The application images remain OCI-compatible and orchestrator-independent.

## Why

The project wants a simple, reproducible default production path without turning Kubernetes or custom orchestration into a prerequisite.

Docker Compose provides an appropriate operational layer for that use case while preserving architectural portability.

## Consequences

- FluidWeb releases must maintain an official production Compose definition;
- Compose deployment behavior becomes part of the supported release surface;
- application code must remain independent of Compose-specific runtime details;
- multi-node and alternative-orchestrator support remain future decisions.

## Revisit conditions

Reconsider if:

- the standard deployment becomes inherently multi-node;
- Compose can no longer express required production behavior safely;
- a different orchestrator becomes a concrete product requirement for the primary deployment path.
