# EspoCRM Reference Map

## Purpose

EspoCRM is used as an anatomy/reference system so FluidWeb does not overlook mature platform concerns.

This file is not a list of features to copy.

For every item we study:

- what it does;
- why it exists;
- where it sits architecturally;
- whether it is core, optional, CRM-specific or extension-provided;
- whether FluidWeb needs an equivalent;
- whether FluidWeb should solve it differently.

Official documentation: https://docs.espocrm.com/

## 1. Setup and runtime

EspoCRM documentation explicitly separates:

- server configuration;
- Apache;
- Nginx;
- IIS;
- Docker;
- installation;
- upgrades;
- WebSocket deployment;
- portal web-server configuration.

FluidWeb investigation areas:

- 01 Infrastructure & deployment
- 02 Application runtime & framework
- 29 Logging/monitoring/diagnostics
- 30 Backup/restore/upgrade/rollback

## 2. Administration and operations

EspoCRM exposes distinct administrative concerns for:

- extensions;
- jobs;
- config parameters;
- logs;
- console commands;
- backup/restore;
- performance;
- server migration;
- security recommendations;
- passwords.

FluidWeb investigation areas:

- 03 Configuration & secrets
- 17 Jobs/scheduler/queues
- 24 Modules & extensions
- 28 Caching & performance
- 29 Logging/monitoring/diagnostics
- 30 Backup/restore/upgrade/rollback
- 31 Security

## 3. Identity, user types and access

EspoCRM documents several distinct user types:

- Admin;
- Regular;
- Portal;
- API;
- System.

It also separately documents:

- teams;
- roles;
- 2FA;
- OpenID Connect;
- LDAP/Active Directory/OpenLDAP.

This is a critical reminder that "users" cannot mean only humans using the web UI.

FluidWeb investigation areas:

- 12 Identity & user types
- 13 Authentication
- 14 Authorization & ACL
- 15 API architecture

## 4. Customization / application building

EspoCRM administration exposes:

- Entity Manager;
- fields;
- layouts;
- Dynamic Logic;
- API before-save scripting.

FluidWeb investigation areas:

- 05 Metadata
- 06 Schema lifecycle
- 07 Field types
- 08 Relationships
- 09 Record engine
- 11 Data integrity/duplicate prevention
- 26 Layout/UI metadata

## 5. Integrations

EspoCRM separately documents:

- webhooks;
- app secrets;
- file storage;
- external integrations.

FluidWeb investigation areas:

- 13 Authentication
- 15 API
- 18 Automation/external orchestration
- 19 Files & storage
- 31 Security

## 6. General platform capabilities

The official docs include platform/user-facing capabilities such as:

- Formula;
- import/export;
- dashboards;
- currency;
- collaborators;
- multiple assigned users;
- record locking;
- phone numbers;
- maps;
- SMS;
- stream;
- calendar;
- search;
- working-time calendar;
- optimistic concurrency;
- data privacy.

These are not automatically core requirements, but each must be consciously classified.

## 7. Extensions and optional business capabilities

EspoCRM keeps many substantial capabilities outside the base product, including:

- reports;
- workflows;
- BPM;
- sales/inventory/accounting-related features;
- project management;
- meeting scheduler;
- Google/Outlook/VoIP/Zoom/Stripe integrations;
- intelligence/AI features;
- advanced export/import.

FluidWeb should use this as evidence when deciding what belongs in core versus optional modules or external systems.

## 8. Developer backend architecture

EspoCRM documents separate backend concepts for:

- dependency injection;
- metadata;
- scopes;
- entity definitions;
- ACL definitions;
- select definitions;
- record definitions;
- client definitions;
- authentication methods;
- integrations;
- database platforms;
- ORM;
- Select Builder;
- API actions;
- services;
- hooks;
- ACL;
- entry points;
- scheduled jobs;
- duplicate checking;
- database indexes;
- jobs;
- attachments;
- value objects;
- app parameters.

This list will be used as a checklist while decomposing FluidWeb's backend architecture.

## 9. Developer frontend architecture

EspoCRM separately documents:

- views;
- templates;
- models;
- collections;
- HTML/CSS;
- Ajax;
- controller/routing;
- frontend dependency injection;
- dialogs;
- custom views;
- save-error handlers;
- dynamic handlers;
- custom field types;
- actions;
- record panels;
- dashlets.

FluidWeb investigation areas:

- 25 Frontend architecture
- 26 Layout/UI metadata
- 33 Developer/extension SDK

## 10. Source-code anatomy

The current EspoCRM source further separates major runtime responsibilities into areas such as:

- Core/Acl
- Core/Api
- Core/Authentication
- Core/Duplicate
- Core/Field
- Core/FieldProcessing
- Core/FieldValidation
- Core/FileStorage
- Core/Formula
- Core/Hook
- Core/Job
- Core/MassAction
- Core/Record
- Core/Select
- Core/Webhook
- Core/WebSocket
- ORM
- generic Controllers/Entities/Repositories/Services
- Modules/Crm
- a separate client application.

When documentation is ambiguous, source investigation should establish the actual boundary.

## Rule

This map is intentionally broad.

When we encounter an EspoCRM concept that is not represented in the FluidWeb master index, we must either:

1. add a FluidWeb investigation area; or
2. explicitly classify the concept under an existing area.

We do not silently ignore it.
