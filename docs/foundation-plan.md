# Etapa 0 — fundația FluidWeb

**Stare: IN PROGRESS.** Installerul a validat PostgreSQL și Clean reinstall DB-only pe host; criteriile complete rămân deschise. Ordinea este o propunere de lucru, nu autorizare pentru a implementa managerii. Contractele aprobate din docs/ dictează implementarea. Nu se migrează cod sau date din FluidWeb-old.

## M0.1 — Repository și tehnologii

- [ ] Definitivare structură, namespace și versiunile compatibile PHP/Symfony/DBAL, Node/Angular/NG-ZORRO, cu referințe oficiale.
- [ ] Symfony minimal în backend/; Angular CLI standalone în frontend/, routing, SCSS și NG-ZORRO prin mecanisme oficiale. Lockfiles versionate, fără Twig, demo, manageri fictivi sau business.
- [ ] Convenții și AGENTS.md pentru agenți; reguli arhitecturale, harness și CI noi, fără baseline de datorie moștenită.

## M0.2 — Docker și acces

- [ ] Serviciile backend, frontend, db funcționează în Development; demonstrarea FastCGI direct de la Nginx. Production: fluidweb, db. PostgreSQL 18, rețea internă, port frontend publicat exclusiv pe loopback; Nginx pe host este punctul de acces public.
- [ ] Verificări de liveness/readiness și traseu API direct prin Nginx; fără acces public direct la PHP sau DB.

## M0.3 — Development

- [ ] Surse editabile pe host, bind mounts, cache-uri separate, actualizare automată Angular și PHP, fără rebuild pentru editări obișnuite.
- [ ] Erori vizibile, instalare dependențe reproductibilă; runtime și configurații distincte de Production.

## M0.4 — Persistență și configurație

- [ ] Volume persistente, config și secrete externe; restart/recreate fără pierderea datelor.
- [ ] Decizie și probă pentru migrări statice versionate, fără auto-DDL implicit și fără schema de business; testele PostgreSQL respectă DEV-010.

## M0.5 — Installer și lifecycle

- [ ] install.sh și interfață Bash/ANSI; preflight, instalare Development completă, diagnostic și status; domeniu solicitat, vhost Nginx validat și instalat fără afectarea altor configurații.
- [ ] Reluare sigură după întrerupere, fără meniu separat de repair; reinstalare curată confirmată, oprire/pornire și dezinstalare fără afectarea resurselor străine sau ștergerea surselor.
- [ ] Fără fixture-uri implicite, cont administrativ demonstrativ sau extensii instalate preventiv.

## M0.6 — Validare

- [ ] Teste automatizate pentru build, infrastructură, proxy, persistență, reset, conflicte și lifecycle. CI la SHA exact, documentație sincronizată.
- [ ] Fundație Production construită din imagini versionate, fără surse montate ori hot reload; nu se declară distribuția Production completă.
- [ ] Raport cu dovezi, versiuni, comenzi, rezultate reale și decizii rămase deschise.

## După Etapa 0

Validează separat cerințele critice de extensibilitate runtime PHP și Angular, apoi stabilește ordinea managerilor pe baza dependențelor și a contractelor din docs/managers/. Morph Data are propriul proces și nu este substituit printr-un ORM provizoriu. Nu se fixează arbitrar implementarea User/Role/Organization sau a altor manageri fără revizia contractelor relevante. Autentificarea, shell-ul de produs, funcțiile dinamice și distribuția Production completă sunt etape ulterioare. Nu se declară Etapa 0 finalizată până când toate criteriile ei sunt demonstrate.
