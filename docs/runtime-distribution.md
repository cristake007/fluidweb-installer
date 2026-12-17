# Runtime și distribuție — FluidWeb

**Stare: ACCEPTED — revizie Java, 2026-12-16.** Înlocuiește runtime-ul PHP-FPM și transportul FastCGI. Păstrează topologia, monorepo, modelul unui singur release de aplicație și Nginx pe host. Provisioning-ul Java minimal este introdus; validarea și lifecycle-ul complet rămân deschise.

## Stack și versiuni

| Componentă | Referință validată / selectată |
|---|---|
| Java | 21 (Temurin în PoC) |
| Open Liberty | 25.0.0.12 (PoC), Servlet 6.0, sessionDatabase-1.0 |
| Maven | 3.9.15 (runner PoC), Liberty Maven Plugin 3.11.5 |
| Apache Felix | 7.0.5 |
| PostgreSQL JDBC | 42.7.8 |
| jOOQ | 3.19.27 |
| JSON Schema Validator (networknt) | 1.5.9 |
| PostgreSQL | 18.7; installer existent postgres:18.7-trixie |
| Node.js | 26.15.0 |
| Angular / CLI | Angular 22, CLI 22.3.1 în PoC; patch-urile rezolvate se fixează la inițializare |
| NG-ZORRO | 22.2.1 (baseline UI selectat anterior) |
| Native Federation | @angular-architects/native-federation 22.3.1 în PoC |
| TypeScript | 6.0.x, interval compatibil Angular |

Versiunile Java și ale bibliotecilor sunt referințe ale PoC trecut, nu o cerință de a rămâne la patch-uri vechi. Verificarea suportului, compatibilității, licențelor, vulnerabilităților, tag-urilor/digestelor OCI și rezoluției reale precede aprobarea release-ului. Maven folosește POM, versiuni de pluginuri/dependențe fixate și build reproducibil; Angular folosește package-lock.json. Nu inventăm un lockfile Maven. Nu folosim latest, beta/RC sau ignorarea peer dependencies. Referințe: [PoC și POM](https://github.com/cristake007/springbot-test/tree/89dcee1f404c61a92b815b394e55c6e0c1985952/java-runtime-poc), [Open Liberty](https://openliberty.io/), [Apache Felix](https://felix.apache.org/), [jOOQ](https://www.jooq.org/), [Angular compatibility](https://angular.dev/reference/versions), [Native Federation](https://native-federation.com/).

## Development

Un singur slot permanent pe host: `fluidweb-dev`, runtime `/opt/fluidweb/fluidweb-dev`.

Trei servicii: backend, frontend, db. Workspace-uri canonice backend/ (Maven) și frontend/ (Angular CLI). Core este concept arhitectural, nu director sau serviciu. Open Liberty servește API HTTP; Angular CLI servește frontend HTTP/WebSocket. Nginx pe host rutează same-origin API către portul backend publicat exclusiv pe loopback și restul către frontend Development; db fără port publicat. Nu este necesar proxy API prin Angular. Surse montate, cache Maven/npm/node_modules separate. Liberty dev mode (liberty:dev) și Angular hot reload sunt direcția Development; recompilarea/redeploy-ul pentru editarea core-ului se validează, nu se confundă cu lifecycle-ul extensiilor, unde restart/redeploy este interzis în ambele medii.

## Production

**Increment alpha implementat în installer:** installerul citește release-ul curent din canalul `ghcr.io/cristake007/fluidweb:alpha` și îl fixează în instanță ca `ghcr.io/cristake007/fluidweb:<versiune>@sha256:<digest>`; instanța nu mai urmează canalul. Canalul este mutat de workflow-ul aplicației la fiecare GitHub Release `vX.Y-alpha` verificat. Installerul descarcă imaginea după verificarea bazei PostgreSQL, pornește serviciul Compose `fluidweb`, verifică readiness Java/JDBC și pagina Angular și publică portul aplicației exclusiv pe `127.0.0.1`. Nginx de pe host instalează automat vhostul HTTP pentru domeniul Production și verifică rutarea către imagine. HTTPS este responsabilitatea unui proxy extern; installerul nu emite și nu instalează certificate. Aplicația își creează singură tabelele; installerul creează apoi contul `admin` cu `fluidweb-admin create`. Pentru o imagine GHCR privată, autentificarea Docker trebuie să fie disponibilă identității folosite de installer (utilizatorul curent sau `sudo`).

Un singur slot permanent pe host: `fluidweb-prod`, runtime `/opt/fluidweb/fluidweb-prod`, independent de checkout-ul Development.

Două servicii: fluidweb, db. O singură imagine aplicație ghcr.io/cristake007/fluidweb:<version>, construită în GitHub Actions cu WAR, Open Liberty, runtime Java și Angular precompilat din același release. PostgreSQL separat. Niciun checkout Git, compilare, Maven, Node sau Java instalat nativ pe hostul Production.

Nginx este singurul punct public și nu se introduce un al doilea serviciu proxy/web server. Liberty servește HTTP intern pe loopback prin port publicat dedicat instanței. Păstrăm modelul de distribuție acceptat anterior: activele publice ale shell-ului pot fi sincronizate din imagine la instalare/upgrade și servite de Nginx, fără acces la surse sau secrete. Alternativa servirii shell-ului direct din WAR prin Nginx reverse proxy rămâne de decis înaintea implementării Production; în ambele cazuri există un singur artefact release, active sincronizate și same-origin. Activele extensiilor instalate dinamic trebuie furnizate din stocare persistentă conform registrului activ, fără rebuild imagine sau shell. Datele, extensiile, configurările și secretele persistă separat de imagine. Porturi, căi, sincronizarea atomică, TLS, backup/restore și upgrade se validează incremental.

## Extensii

Pachete independente construite în repository-uri separate: container de distribuție (format exact de aprobat), bundle-uri OSGi JAR precompilate, manifest/metadata JSON, migrări, traduceri, permisiuni și active Angular Native Federation precompilate independent. Core-ul WAR rămâne stabil; Felix încarcă și retrage serviciile prin SDK versionat. Registrul persistent și revizia metadata sunt autoritative; restaurarea după crash nu necesită reinstalarea manuală. Instalare/activare/dezactivare/upgrade/uninstall fără restart Liberty/JVM/core, fără redeploy WAR și fără rebuild shell. Browser refresh permis pentru lifecycle; ROL-014 impune reflectarea dinamică a autorizării fără refresh manual.

Contractele de package signing, dependențe/versiuni, activare atomică, compensare, cereri în curs, purge, resurse și recuperare se definitivează în Extension/Metadata Manager. Codul este trusted, nu sandbox. PoC a validat mecanismele de bază; implementarea completă rămâne deschisă. Nu alegem Liberty native ESA/DS sau PF4J în locul Felix fără o decizie nouă.

## Installer

Bash ANSI pregătește infrastructura; aplicația creează schema la pornire, iar installerul rulează comanda aplicației care creează System Administrator, conform [BOOT-018](https://github.com/cristake007/fluidweb/blob/dev/docs/bootstrap.md). Fără wizard web. Nu inițializăm schema de aplicație din Bash. PostgreSQL și Clean reinstall DB-only au fost validate pe hostul product owner-ului.

Următorul increment: înlocuirea bootstrapului Symfony/Composer și a imaginii PHP-FPM cu workspace Maven, Liberty, JDK și configurație HTTP; build și readiness autentificată PostgreSQL, verificarea proxy-ului și lifecycle. Nu se modifică contractul funcțional DB-only deja validat; Clean reinstall extinde incremental resetarea completă Development. Backend Development se pregătește prin install.sh, fără comenzi Docker manuale. Production nu compilează. Nu se creează manageri sau extensii de business în Etapa 0.

### Starea repository-ului

Workspace-ul Maven minimal și Dockerfile-ul Development Java înlocuiesc artefactele PHP. `backend.env` consemnează portul HTTP separat și identitatea numerică a procesului; cache și target separate de surse. Template-ul PHP anterior este păstrat doar pentru recunoașterea sigură a instanțelor istorice la Clean reinstall. Nicio implementare de manageri sau extensii în acest increment; verificarea reală și Production rămân deschise. Vezi [planul fundației](foundation-plan.md) și [installer](installation.md).
