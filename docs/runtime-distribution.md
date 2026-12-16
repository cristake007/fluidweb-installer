# Runtime și distribuție — FluidWeb

**Stare: ACCEPTED — 2026-12-16.** Decizii ale product owner-ului. Înlocuiește detaliile de topologie și nomenclatură anterioare. Implementarea și probele nu sunt presupuse finalizate.

## Stack și versiuni

| Componentă | Baseline |
|---|---|
| PHP-FPM | 8.6.0, `php:8.6.0-fpm-trixie` |
| Symfony | Skeleton, 8.2.1 |
| Composer | 2.11.4, `composer:2.11.4` (build stage) |
| Doctrine DBAL | 4.6.0 |
| PostgreSQL | `postgres:18.7-trixie` |
| Node.js | 26.15.0, `node:26.15.0-trixie` |
| Angular / CLI | 22.3.3, standalone, SCSS |
| NG-ZORRO | 22.2.1 |
| Native Federation | @angular-architects/native-federation 22.3.x |
| TypeScript | 6.0.x, intervalul compatibil cu Angular |

Fixăm patch-urile rămase și Composer în lockfiles după rezoluția reală a dependențelor; fără latest, beta/RC sau ignorarea peer dependencies. Versiuni selectate, nu dovadă de build. PHP și Symfony: [PHP releases](https://www.php.net/releases/), [Symfony 8.2](https://symfony.com/releases/8.2), [Symfony 8.2.1](https://symfony.com/blog/symfony-8-2-1-released). Frontend: [Angular compatibility](https://angular.dev/reference/versions), [NG-ZORRO v22](https://ng.ant.design/docs/migration-v22/en), [Node.js releases](https://nodejs.org/en/about/previous-releases), [Native Federation](https://native-federation.com/). Morph Data cere PHP ^8.4 și DBAL ^4.6 conform [composer.json](https://github.com/cristake007/morph-orm/blob/main/composer.json); integrarea efectivă este ulterioară.

Nu folosim Symfony WebApp, Twig, Forms, Doctrine ORM, API Platform, Apache, Caddy, FrankenPHP, Tailwind sau Spartan. Nginx exclusiv pe host. REST/JSON same-origin.

## Development

Trei servicii: `backend`, `frontend`, `db`. Workspace-uri canonice `backend/` și `frontend/`; Core este concept arhitectural, nu director sau serviciu. PHP-FPM execută Symfony, Angular CLI servește frontendul prin HTTP și WebSocket pentru hot reload. Nginx rutează direct API către PHP-FPM prin FastCGI și frontendul către portul loopback. Fără proxy Angular către PHP-FPM. Surse montate, cache-uri/dependențe separate, editarea obișnuită fără rebuild/restart.

## Production

Două servicii: `fluidweb`, `db`. O singură imagine aplicație `ghcr.io/cristake007/fluidweb:<version>`, construită în GitHub Actions cu Symfony, vendor, PHP-FPM și Angular precompilat. PostgreSQL rămâne imagine separată. Nicio compilare, checkout Git, Node sau Composer necesar pe hostul Production.

Urmăm principiul EspoCRM 10: codul core versionat în imagine; fișierele publice sunt sincronizate din imagine la instalare/actualizare pentru Nginx pe host, datele și extensiile în stocare persistentă separată. Fără server HTTP suplimentar. Frontend și backend provin din același release; imaginea și activele trebuie să rămână sincronizate. Nginx nu primește acces la surse sau secrete. Transportul FastCGI propus: socket Unix dedicat instanței; permisiunile și lifecycle-ul trebuie probate fără relaxarea protecției directorului privat. Distribuția exactă a fișierelor, backup/restore și actualizarea coordonată se implementează incremental înainte de release Production.

## Extensii

Model EspoCRM: ZIP construit în repository separat, PHP pregătit pentru distribuție și Angular precompilat independent. Native Federation este mecanismul ales pentru componente necunoscute la build-ul hostului. Metadata poate utiliza și componente generice. Instalare/activare/dezactivare/upgrade fără rebuild/restart al platformei; refresh al browserului este permis. Compatibilitatea SDK/dependențe, încărcarea dinamică și securitatea pachetelor se validează separat înaintea implementării funcționale; nu sunt blocaje pentru installer.

## Installer

Bash ANSI pregătește infrastructura; wizardul web Angular inițializează schema, datele obligatorii și administratorul cu token unic, fără să ceară iar parola DB. Nu inițializăm schema din installerul Bash. PostgreSQL și Clean reinstall DB-only au fost validate pe hostul utilizatorului. Următorul increment: workspace Symfony Skeleton în backend/, runtime PHP-FPM, Composer lockfile, DBAL și verificări reale, integrare în installer. Nu schimbăm comportamentul DB-only până când compatibilitatea Clean reinstall este demonstrată.

EspoCRM 10 este referință de implementare pentru mecanisme comune; nu importăm codul FluidWeb-old. Detaliile tehnice sunt validate incremental, fără redeschiderea deciziilor acceptate fără dovezi.

### Pregătire backend

Manifestul inițial și Dockerfile-ul PHP-FPM sunt în `backend/` și `docker/backend/`. Rezoluția reală Composer, generarea fișierelor Flex și integrarea în installer sunt nevalidate și nu sunt declarate finalizate. Vezi [backend/README.md](../backend/README.md).

### Installer — clarificare product owner

Clean reinstall este operațiunea de reinstalare a întregii aplicații; limitarea la PostgreSQL a fost numai incrementul temporar de test. Fiecare etapă adăugată installerului extinde și fluxul de reinstalare. Nu tratăm resetarea DB-only ca funcționalitate separată finală. Backend Development se pregătește prin installer, nu prin comenzi Docker manuale. Prima instalare fără lockfile generează workspace-ul Symfony și lockfiles, apoi instalările ulterioare le utilizează. Production nu compilează. Verificarea Docker reală pentru backend rămâne deschisă.
