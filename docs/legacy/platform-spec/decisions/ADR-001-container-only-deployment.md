# ADR-001 — Official Container-Only Production Deployment

Status: **Accepted**

## Context

FluidWeb needs one clear production runtime contract.

Supporting both containerized and direct host-native application installation would require the project to maintain and test two substantially different operational models.

The project needs reproducible application runtime behavior without coupling application correctness to the PHP packages, filesystem conventions or service configuration of an arbitrary host.

## Options considered

### Option A — Container-only official deployment

FluidWeb is delivered as OCI-compatible container images.

Advantages:

- reproducible runtime;
- smaller support matrix;
- simpler dependency management;
- stronger separation from host configuration;
- cleaner release and upgrade model;
- easier CI/production parity.

Disadvantages:

- requires container infrastructure;
- traditional direct-host deployments are unsupported;
- operators need container administration knowledge.

### Option B — Support containers and native-host installation

FluidWeb officially supports both deployment models.

Advantages:

- broader installation choices;
- familiar model for traditional PHP administrators.

Disadvantages:

- substantially larger support matrix;
- distro/PHP/web-server variability;
- duplicate installation and upgrade paths;
- more CI combinations;
- higher operational ambiguity;
- greater long-term maintenance burden.

## Decision

FluidWeb officially supports production deployment only through OCI-compatible containers.

Direct host-native installation is unsupported.

The application must remain independent of a specific orchestrator such as Docker Compose or Kubernetes.

## Why

The project prefers one reproducible runtime contract over maintaining multiple environment-specific application deployment models.

Container-only production provides flexibility at the infrastructure level without requiring FluidWeb application code to understand the host operating system.

## Consequences

- production packaging will be container-based;
- application code must not depend on Docker-specific control APIs;
- persistent state must survive container replacement;
- Docker Compose, Kubernetes and other orchestrators are separate future decisions;
- direct-host application installation receives no compatibility or support guarantee.

## Revisit conditions

Reconsider only if a concrete product or customer requirement demonstrates that official host-native deployment is necessary and worth maintaining as a second supported operational model.
