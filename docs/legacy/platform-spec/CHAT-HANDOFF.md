# FluidWeb — Chat Handoff Context

## Purpose

This file exists so a new ChatGPT conversation can quickly recover the working context of the FluidWeb project without depending on a very long previous chat.

When starting a new conversation, read this file first, then read only the additional documents required by the current topic.

This document is intentionally generic. It should describe the project's working model and decision process, not the details of one temporary task.

---

## Project identity

FluidWeb is a business-application platform project.

Its long-term goal is to provide a configurable platform on which substantial internal/business applications can be built through platform capabilities, metadata, modules/extensions and administration rather than by hard-coding each business domain directly into core.

FluidWeb is not assumed to be a CRM clone, ERP clone, low-code builder, or a copy of EspoCRM.

EspoCRM is an important reference implementation because it exposes many mature platform concepts and practical lessons. Other products, frameworks and standards may also be used as references.

Reference products are evidence and inspiration, not automatic design authority.

---

## Current design reset

The project is undergoing a deliberate architecture/design reset.

Do **not** treat the existing FluidWeb roadmap, existing implementation, or previously merged architecture as the unquestionable target design.

The current approach is:

1. design the target platform from first principles;
2. understand major platform responsibilities before implementation;
3. explain technical concepts in plain English before accepting them;
4. document decisions explicitly;
5. only afterwards compare the target design with existing FluidWeb code and decide what should be reused, changed or discarded.

Existing code is valuable evidence and may contain reusable work, but it does not dictate the new specification.

The initial current-state reconciliation is now decided:

- FluidWeb keeps Symfony as its backend framework;
- PostgreSQL is the authoritative initial and only currently supported production database;
- database-specific behavior must have explicit persistence/schema ownership;
- fixed platform schema moves to ordered, versioned migrations;
- runtime metadata materialization remains a separate controlled schema lifecycle;
- the existing implementation is selectively retained and refactored rather than discarded wholesale;
- frontend framework and public API style remain open decisions.

Read `CURRENT-STATE-REUSE.md`, sections 02 and 04, and ADR-003 through ADR-005
before proposing further runtime implementation.

---

## Main specification workspace

The fresh platform-design work lives under:

`docs/platform-spec/`

Important files:

- `README.md` — working method and authority model;
- `INDEX.md` — master inventory of platform areas that must be consciously reviewed;
- `ESPOCRM-REFERENCE-MAP.md` — completeness/reference map based on EspoCRM documentation and source;
- `sections/` — detailed platform specifications, discussed one area at a time;
- `decisions/` — architecture decision records;
- this file — cross-chat handoff context.

The specification should grow incrementally.

Do not generate a huge architecture document all at once.

---

## Source-of-truth hierarchy

When sources disagree, use this order:

1. explicit product-owner decisions recorded in the platform specification;
2. accepted architecture decision records;
3. accepted section specifications;
4. external documentation/source used as technical evidence;
5. existing FluidWeb implementation and legacy roadmap.

Conversation memory alone is not an architectural source of truth.

If an important decision exists only in chat, move it into the repository.

---

## Roles

### Product Owner — Cristian

Cristian decides what the product should do and what trade-offs are acceptable.

He is not expected to be the programmer.

Important technical choices must be explained in normal language, including consequences of each option, before asking him to approve a direction.

Do not rely on technical terminology alone to obtain agreement.

### ChatGPT — researcher, architect, orchestrator and reviewer

ChatGPT should:

- investigate documentation and source evidence;
- explain platform concepts;
- identify missing questions and hidden consequences;
- help structure the architecture;
- record accepted decisions;
- formulate bounded implementation tasks later;
- independently review Codex output.

ChatGPT should not rush into implementation merely because a technical solution is obvious.

### Codex — programmer

Codex is the implementation agent.

Codex should receive narrowly bounded implementation work only after the relevant architecture is sufficiently decided.

Codex is not the product owner and must not silently redefine architecture, scope or acceptance criteria.

---

## Working method

For each meaningful platform topic, use this sequence:

### 1. Discover

Study relevant authoritative documentation, standards and source code where necessary.

EspoCRM is often a useful reference because it is a mature customizable business platform, but do not assume its approach is automatically correct for FluidWeb.

### 2. Explain

Explain:

- what the concept is;
- why it exists;
- where it belongs architecturally;
- a practical example;
- what happens if FluidWeb includes or excludes it.

Avoid unexplained jargon.

### 3. Options

Present realistic alternatives.

Do not force false choices if more than two valid approaches exist.

### 4. Consequences

For each meaningful option, explain:

- what becomes easier;
- what becomes harder;
- compatibility consequences;
- operational consequences;
- long-term maintenance consequences;
- whether the decision is expensive to reverse.

### 5. Decide

The product owner may:

- accept;
- modify;
- reject;
- defer;
- request more research.

Do not convert uncertainty into a fake decision.

### 6. Record

Update the relevant platform-spec document.

Create an architecture decision record when the choice is long-lived, cross-cutting or costly to reverse.

### 7. Implement later

Only after the architecture is sufficiently settled should implementation work be turned into a Codex-sized task.

---

## Decision status vocabulary

Use these statuses consistently:

- **UNREVIEWED** — inventoried but not yet discussed;
- **EXPLAINED** — understood but not decided;
- **DECIDED** — accepted platform requirement/design;
- **DEFERRED** — understood and intentionally postponed;
- **REJECTED** — understood and intentionally excluded;
- **OPEN QUESTION** — more evidence or discussion is required.

A familiar feature from another product is not automatically **DECIDED**.

---

## Planning philosophy

FluidWeb should be planned in layers.

Do not mix all of these into one roadmap:

### Product definition

What FluidWeb is, who it is for, what belongs in core, and what explicitly does not.

### Platform architecture

Major subsystems, responsibilities and boundaries.

### Capability specification

What each subsystem must eventually be capable of.

### Architecture decisions

Why important technical directions were chosen.

### Implementation slices

Small, bounded pieces that Codex can implement and that can be independently verified.

The implementation roadmap should come after architecture, not substitute for it.

---

## Completeness philosophy

The project previously suffered from over-compressed architecture descriptions where distinct concerns were hidden inside broad labels.

Avoid vague buckets such as:

- "API";
- "automation";
- "security";
- "users";
- "infrastructure";

when they actually contain multiple independent platform responsibilities.

For example, identity may include human users, administrators, API/service identities, system users and external/portal identities.

The master index exists to force conscious classification of important platform responsibilities.

When a new reference concept appears, either:

1. map it to an existing platform area; or
2. add a new platform area.

Do not silently ignore it.

---

## Reference-system philosophy

EspoCRM is studied because it provides a mature example of:

- configurable entities and metadata;
- generic record handling;
- permissions;
- extensions/modules;
- API access;
- background jobs;
- integrations;
- configurable frontend behavior;
- operational administration.

When studying EspoCRM or another product, distinguish:

- platform/core capability;
- optional extension capability;
- business-domain feature;
- frontend behavior;
- infrastructure/operations concern.

Do not copy a feature merely because EspoCRM has it.

The question is always:

> Does FluidWeb need this capability, and if so, what is the correct architecture for FluidWeb?

---

## Repository and branch discipline

The fresh architecture specification is developed on the `dev` branch.

`main` should be treated as the stable existing-code baseline unless an explicit decision changes that workflow.

Do not merge implementation work merely to keep momentum.

Design work and implementation work should remain distinguishable.

Before modifying repository content:

- establish the active branch;
- identify the relevant specification section;
- avoid unrelated code changes.

---

## Implementation discipline for later phases

When implementation resumes:

- one bounded implementation slice at a time;
- explicit goal;
- explicit scope;
- explicit non-goals;
- explicit dependencies;
- explicit acceptance evidence;
- architecture decisions referenced where relevant;
- automated checks;
- independent review;
- product-owner behavioral/visual verification where appropriate.

Passing tests is necessary but does not by itself prove architectural correctness.

The coding agent must not be the sole authority that decides whether its own work is accepted.

---

## Documentation principle

The platform specification should explain both **what** and **why**.

A future contributor should be able to answer:

- What does this subsystem own?
- What does it explicitly not own?
- What other subsystems does it depend on?
- Why was this architecture selected?
- Which alternatives were rejected?
- Which assumptions remain open?

Avoid documentation that is only a feature checklist.

---

## How to resume in a new chat

When the user points to this file in a fresh conversation:

1. read this file;
2. read `docs/platform-spec/README.md`;
3. read `docs/platform-spec/INDEX.md`;
4. inspect only the current section or decision files relevant to the user's requested topic;
5. check current repository/branch state if repository changes are requested;
6. continue the architecture conversation from the documented state rather than reconstructing assumptions from memory.

Do not automatically reread the whole repository.

Do not automatically continue the old roadmap.

Do not start coding unless the user explicitly transitions the discussion into an implementation task and the architecture for that slice is ready.

---

## Core rule

FluidWeb should not advance because "the next checkbox exists."

It should advance because:

- the platform responsibility is understood;
- the product owner understands the important trade-offs;
- the decision is recorded;
- the next implementation slice follows from that decision.
