# Stack tehnologic

**Stare: ACCEPTED — 2026-12-16.** Product owner a aprobat trecerea la Java după probele de fezabilitate. Înlocuiește baseline-ul PHP/Symfony/Doctrine DBAL. Există workspace-ul Java minimal și provisioning-ul Development; managerii și extensiile nu sunt implementate. Validarea Docker și lifecycle-ul complet rămân deschise.

| Strat | Tehnologie / direcție | Observații |
|---|---|---|
| Backend | Java 21, Open Liberty, Jakarta Servlet | Workspace Maven nativ în backend/; API HTTP/JSON |
| Runtime extensii | Apache Felix / OSGi | Framework integrat în aplicația stabilă WAR; SDK versionat, extensii JAR independente |
| Frontend | Angular 22, standalone, Angular CLI, SCSS | Workspace nativ frontend/; fără SSR/SSG în fundație |
| UI | NG-ZORRO 22.2.1 | Componente native; fără Tailwind, Spartan sau CSS framework paralel |
| Bază de date | PostgreSQL 18.7 | Exclusiv PostgreSQL în FluidWeb V1; instalare nouă |
| SQL | jOOQ + JDBC | Model și interogări runtime fără clase generate; fără JPA/Hibernate |
| Metadata | JSON + JSON Schema; PostgreSQL JSONB | Trei straturi, compunere, validare și revizii conform Metadata Manager |
| Persistență dinamică | Echivalent Java independent al Morph Data | Model, Schema, Query, Record Engine; contractele rămân DRAFT |
| Autorizare | Access Engine (FluidWeb) | Politici administrate prin Role Manager, evaluare centralizată, restricții prin contracte validate |
| Autentificare | Mecanisme Jakarta/Open Liberty | Sesiuni server-side în PostgreSQL prin sessionDatabase-1.0; cookie protejat și CSRF; contractele User Manager rămân normative |
| Modularitate frontend | Angular Native Federation | Shell independent de extensiile compilate ulterior |
| API | HTTP/JSON, same-origin | Backend autoritativ; contracte și versionare de aprobat |
| Execuție | Docker Engine + Compose v2 | Nginx pe host; HTTP reverse proxy către Liberty și Angular Development |
| Installer | Bash, ANSI terminal nativ | Entry point comun install.sh; fără dependențe UI externe |
| Teste | Java/Maven, Angular, PostgreSQL, Docker/installer | Frameworkurile și versiunile exacte se aprobă la inițializare |
| CI și versionare | Git, GitHub Actions | Release-uri versionate, rezoluție reproductibilă a dependențelor |

## Invariante

- Proiect nou. Nu importăm codul FluidWeb-old, backendul PHP anterior, codul PoC sau arhitectura Spring Boot/PF4J. Nu introducem un framework backend paralel.
- Model/Schema/Query/Record Engine formează o dependență Java independentă de FluidWeb. Proiectul PHP [Morph Data](https://github.com/cristake007/morph-orm) nu este bibliotecă Java și nu se integrează în noul backend; păstrăm contractele conceptuale, iar repository-ul, distribuția și evoluția proiectului Java se decid separat. Nu duplicăm engines în FluidWeb.
- Datele de business folosesc tabele și coloane fizice. JSONB este permis pentru metadata conform contractelor, nu ca substitut generic al modelului relațional. Nu presupunem independența de dialect a implementării jOOQ.
- Instalarea, activarea, dezactivarea, actualizarea și dezinstalarea extensiilor nu necesită restart JVM/server/core, redeploy/rebuild WAR sau rebuild shell Angular. Refresh browser permis pentru lifecycle, nu pentru revocarea accesului conform ROL-014.
- Extensiile de backend sunt cod de încredere în același proces JVM. OSGi asigură modularitate, nu sandbox de securitate. Autorizarea și proprietatea datelor rămân responsabilitatea contractelor core.
- Nu introducem microservicii, Kubernetes, Redis, brokeri sau search engine fără nevoie demonstrată și decizie explicită.
- Build-urile de release fixează versiunile, pluginurile, dependențele și imaginile; fără latest. Nu confundăm versiunile PoC cu aprobarea automată a tuturor patch-urilor Production.

## Dovezi

[Java runtime PoC, commit 89dcee1](https://github.com/cristake007/springbot-test/tree/89dcee1f404c61a92b815b394e55c6e0c1985952/java-runtime-poc), [CI 49808375073](https://github.com/cristake007/springbot-test/actions/runs/49808375073): 29/29 backend și 5/5 frontend PASS; backend confirmat și pe hostul product owner-ului. Fezabilitatea mecanismelor este demonstrată, nu implementarea managerilor în FluidWeb. Vezi [raportul PoC](java-feasibility.md), [Runtime și distribuție](runtime-distribution.md), [Etapa 0](foundation-plan.md).
