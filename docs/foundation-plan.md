# Etapa 0 — fundația FluidWeb

**Stare: IN PROGRESS.** Installerul a validat PostgreSQL și Clean reinstall DB-only pe host; criteriile complete rămân deschise. Ordinea este o propunere de lucru, nu autorizare pentru a implementa managerii. Contractele aprobate din docs/ dictează implementarea. Nu se migrează cod sau date din FluidWeb-old.

## M0.1 — Repository și tehnologii

- [ ] Definitivare structură, namespace și versiunile compatibile Java/Open Liberty/Felix/jOOQ/Maven, Node/Angular/NG-ZORRO, cu referințe oficiale.
- [ ] Workspace Maven minimal și Open Liberty în backend/; Angular CLI standalone în frontend/, routing, SCSS și NG-ZORRO prin mecanisme oficiale. POM și versiuni Maven fixate, lockfile npm versionat, fără demo, manageri fictivi sau business.
- [ ] Convenții și AGENTS.md pentru agenți; reguli arhitecturale, harness și CI noi, fără baseline de datorie moștenită.

## M0.2 — Docker și acces

- [ ] Serviciile backend, frontend, db funcționează în Development; demonstrarea reverse proxy HTTP către Liberty direct de la Nginx. Production: fluidweb, db. PostgreSQL 18, rețea internă, porturile HTTP backend și frontend publicate exclusiv pe loopback; Nginx pe host este punctul de acces public.
- [ ] Verificări de liveness/readiness și traseu API direct prin Nginx; fără acces public direct la Liberty sau DB.

## M0.3 — Development

- [ ] Surse editabile pe host, bind mounts, cache-uri Maven/npm separate, actualizare automată Angular și Liberty dev mode, recompilare/redeploy automat pentru editări core în Development fără restart manual.
- [ ] Erori vizibile, instalare dependențe reproductibilă; runtime și configurații distincte de Production.

## M0.4 — Persistență și configurație

- [ ] Volume persistente, config și secrete externe; restart/recreate fără pierderea datelor.
- [ ] Decizie și probă pentru migrări statice versionate, fără auto-DDL implicit și fără schema de business; testele PostgreSQL respectă DEV-010.

## M0.5 — Installer și lifecycle

- [ ] install.sh și interfață Bash/ANSI; preflight, instalare Development completă atât ca root, cât și ca utilizator standard (fără cont host suplimentar, aplicație containerizată), diagnostic și status; domeniu solicitat, vhost Nginx validat și instalat fără afectarea altor configurații.
- [ ] Reluare sigură după întrerupere, fără meniu separat de repair; reinstalare curată confirmată, oprire/pornire și dezinstalare fără afectarea resurselor străine sau ștergerea surselor.
- [ ] Fără fixture-uri implicite, cont administrativ demonstrativ sau extensii instalate preventiv.

## M0.6 — Validare

- [ ] Teste automatizate pentru build, infrastructură, proxy, persistență, reset, conflicte și lifecycle; verificare reală în ambele moduri de privilegiu, cu ownership și secrete protejate. CI la SHA exact, documentație sincronizată.
- [ ] Fundație Production construită din imagini versionate, fără surse montate ori hot reload; nu se declară distribuția Production completă.
- [ ] Raport cu dovezi, versiuni, comenzi, rezultate reale și decizii rămase deschise.

## După Etapa 0

Reproduce în FluidWeb cerințele critice demonstrate în [PoC Java și Angular](java-feasibility.md), apoi stabilește ordinea managerilor pe baza dependențelor și a contractelor din docs/managers/. Echivalentul Java independent al Morph Data are propriul proces; nu se integrează biblioteca PHP și nu se substituie printr-un ORM provizoriu. Nu se fixează arbitrar implementarea User/Role/Organization sau a altor manageri fără revizia contractelor relevante. Autentificarea, shell-ul de produs, funcțiile dinamice și distribuția Production completă sunt etape ulterioare. Nu se declară Etapa 0 finalizată până când toate criteriile ei sunt demonstrate.

## Tranziție tehnologică

Revizia Java nu finalizează fundația. Etapa backend Java minimală înlocuiește provisioning-ul PHP, păstrând verificările și lifecycle-ul PostgreSQL. Validarea reală root/standard, hot reload, frontend și Nginx rămân deschise. Nu importăm fixture-urile PoC în produs.
