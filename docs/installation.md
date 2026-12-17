# Installer, medii și deployment

**Starea curentă a incrementului Production alpha:** installerul descarcă imaginea GHCR `v1.0-alpha` fixată la digest, pornește `fluidweb` împreună cu PostgreSQL și verifică API-ul Java/JDBC și shell-ul Angular. Portul containerului rămâne pe `127.0.0.1`; Nginx de pe host creează automat vhostul HTTP pentru domeniul sau subdomeniul cerut și verifică ambele rute. HTTPS se termină într-un proxy extern, configurat separat de operator; installerul nu cere certificate și nu rulează Certbot. Aplicația își creează singură tabelele la pornire; installerul creează apoi contul `admin` cu `fluidweb-admin create` (revizia din 2026-12-17). Descrierile DB-only din istoricul de mai jos se referă la incrementul anterior.

**Stare:** contract funcțional pentru proiectul nou; mecanismele Java/Open Liberty/Angular și distribuția de producție sunt DRAFT tehnic. Principiile DEV-001–014 sunt păstrate din [deciziile originale](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/installation.md), cu reviziile de stack de mai jos. Inventarul, configurația, PostgreSQL și Clean reinstall DB-only sunt implementate; ultimele două au fost validate pe hostul Development de product owner. Backendul Java minimal și provisioning-ul lui sunt introduse; validarea Docker reală în ambele moduri, frontend și lifecycle complet rămân deschise.

## Obiectiv

Un singur entry point oficial, install.sh, pentru crearea și administrarea instanței Development sau Production. Installerul configurează infrastructura, nu implementează managerii aplicației. Nu reutilizăm scripturile FluidWeb-old sau codul aplicației vechi ori al PoC-ului Java. Nu adăugăm un Installation Manager în runtime.

## Deciziile infrastructurii

| ID | Contract păstrat / adaptare |
|---|---|
| DEV-001 | Docker este mediul oficial în ambele moduri; surse montate în Development, imagini preconstruite și versionate în Production. Java/Maven/Node/PostgreSQL nu sunt prerechizite native ale hostului. |
| DEV-002 | Installer comun; logică reutilizată, configurații specifice fiecărui mediu. |
| DEV-003 | Maximum două instanțe permanente pe host: una Development (fluidweb-dev), resetabilă, și una Production (fluidweb-prod), cu date și infrastructură independente. |
| DEV-004 | Surse core, surse extensii și date runtime separate fizic. Extensiile de business sunt amânate; contractele rămân obligatorii. |
| DEV-005 | Development: backend, frontend, db. Production: fluidweb, db. Open Liberty prin HTTP reverse proxy direct de la Nginx pe host. |
| DEV-006 | Nginx pe host este singurul punct public; backend și frontend Development pe loopback; fluidweb Production pe loopback; db fără port publicat. Same-origin API. |
| DEV-007 | PostgreSQL 18 pe volum persistent dedicat; surse prin bind mount și cache-uri Maven/npm/node_modules separate numai în Development. Date, configurații și secrete runtime în afara Git. |
| DEV-008 | Actualizare automată a aplicației la editarea surselor numai în Development; recompilare/redeploy automat al core-ului în Development, fără restart manual pentru modificări obișnuite; lifecycle-ul extensiilor nu cere restart/redeploy/rebuild nici în Development, nici în Production. Production primește release-uri precompilate. |
| DEV-009 | Migrări statice versionate ale core-ului, distincte de schema dinamică și de migrările extensiilor. Instrumentul de migrare Java (inclusiv evaluarea Flyway) și semantica migrării se aprobă separat; fără JPA/Hibernate. |
| DEV-010 | În etapa inițială, testele PostgreSQL folosesc instanța Development identificată explicit, fără o bază sau instanță permanentă suplimentară. Execuție controlată, stare cunoscută, fără concurență incompatibilă; CI poate folosi medii efemere izolate. Niciodată reset pe Production. |
| DEV-011 | Fără date demo, roluri/echipe fictive sau extensii de business la instalare. Administratorul inițial aparține User Manager; nu îl implementăm în Etapa 0. |
| DEV-012 | Monorepo backend/, frontend/, scripts/, docker/, docs/, tests/, Compose și install.sh la rădăcină. Workspace-urile native sunt canonice în Git. |
| DEV-013 | Configurația tehnică și secretele sunt separate de setările funcționale administrate prin Settings Manager. Pornirea nu depinde de Settings Manager. |
| DEV-014 | Închidem Etapa 0 numai după validarea infrastructurii și installerului; managerii și autentificarea nu fac parte din această etapă. |

Deciziile funcționale originale rămân aprobate; adaptările tehnice Java, denumirile exacte ale resurselor și detaliile de distribuție necesită verificare. [PoC Java și frontend](java-feasibility.md) validează fezabilitatea, nu implementarea în noul proiect.

## Topologie și moduri

```text
Development: Browser → Nginx host → frontend (HTTP, loopback)
                                  → backend (HTTP, loopback) → db
Production:  Browser → Nginx host → Angular static (distribuție de validat)
                                  → fluidweb (HTTP, loopback) → db
```

| Development | Production |
|---|---|
| Surse versionate, editabile pe host | Nu cere checkout Git sau toolchain de build pe server |
| Angular CLI dev server, Liberty dev mode | Angular precompilat în release-ul fluidweb; Liberty HTTP intern |
| Cache-uri de dependențe persistente separat | Imagini OCI versionate, verificate înainte de instalare |
| Reset explicit permis numai pentru instanța identificată | Păstrarea datelor implicit, backup înainte de upgrade |
| Acces local implicit, diagnostic de dezvoltare | TLS pentru acces public, debug dezactivat |

Runtime-ul acceptat este Open Liberty; Nginx rutează API direct prin HTTP către Liberty, fără proxy API prin Angular. În Production, activele shell provin din același release; servirea direct din WAR sau sincronizarea către Nginx se definitivează înainte de implementare. Vezi [Runtime și distribuție](runtime-distribution.md).

## Experiența installerului

Interfață terminal Bash/ANSI nativă, selector unic cu săgeți sus/jos fără navigare circulară, opțiune activă portocalie, Enter pentru selectare și Esc pentru revenire/ieșire, subtitlu dinamic în antet și fără legendă de navigare, ecran stabil pe terminale interactive, fallback text prin numele acțiunii (fără meniuri numerice) și NO_COLOR. Câmpurile text folosesc Enter și :back. Fără whiptail, dialog, tput sau biblioteci UI externe. Separăm prezentarea de operațiunile lifecycle. Progresul reflectă etape reale, nu procente inventate. Outputul detaliat merge în jurnal; erorile afișează diagnostice utile și locația jurnalului. Fără secrete în output.

Meniul trebuie să permită instalare nouă, selectarea instanței existente, verificare/status, pornire, oprire, restart, loguri, reinstalare și dezinstalare. Nu există acțiune separată Repair installation. Backup/restore și upgrade sunt obligatorii înainte de disponibilitatea Production; contractele lor se definitivează separat.

### Preflight și configurare

- Verifică Linux, arhitectură CPU, permisiuni, Docker/Compose, Nginx pe host, spațiu, memorie, rețea, porturi și resurse existente. Distribuțiile suportate și pragurile minime se stabilesc prin probe.
- Dependențele lipsă se instalează numai cu acord explicit. Nu suprascrie servicii, configurații reverse proxy sau proiecte Docker străine.
- Solicită modul, domeniul Nginx și configurația necesară; identificatorul, proiectul Compose și directorul runtime sunt fixe pentru fiecare mediu. Porturile upstream backend/frontend sunt locale, nu porturile publice HTTP/HTTPS. În Development se verifică două porturi distincte, în Production un port aplicație; configurația installerului trebuie adaptată și disponibilitatea verificată înainte de instalare.
- Validează configurația înainte de operațiuni destructive. Identifică resursele după proiect, etichete și căile instanței; nu doar după nume. Configurația se interpretează ca date, nu se execută arbitrar ca shell.
- Generează secrete tehnice aleatorii, cu permisiuni restrictive, fără parole universale. Nu le salvează în Git, argumente vizibile sau loguri. Lock local pentru operațiuni concurente.

### Flux de instalare

1. Alegerea mediului, configurarea și review. Selectarea Install pornește direct fluxul în Development și Production, fără confirmare suplimentară de instalare. Preflight și aprobarea explicită a instalării eventualelor dependențe lipsă rămân obligatorii.
2. Crearea directoarelor runtime, a configurației, secretelor, rețelelor și volumelor proprii.
3. Development: construiește workspace-urile versionate; Production: descarcă release-ul și imaginile exacte, fără compilarea aplicației pe server.
4. Pornește PostgreSQL și verifică readiness și persistența.
5. Pornește aplicația, care își creează tabelele core, apoi rulează `fluidweb-admin create` pentru System Administrator (BOOT-018).
6. Pornește backend și frontend în Development sau fluidweb în Production; verifică readiness HTTP Liberty și conexiunea PostgreSQL autentificată.
7. Configurează vhost-ul Nginx al instanței, verifică configurația și accesul prin domeniu. Afișează URL-ul efectiv și rezumatul. La eșec nu raportează succes; păstrează diagnostic și stare recuperabilă.

Contul `admin` este creat de aplicație prin `fluidweb-admin`; installerul doar rulează comanda și afișează parola o singură dată (revizia din 2026-12-17).

## Lifecycle și protecția datelor

- Reluarea după o instalare întreruptă trebuie să păstreze datele, fără un meniu separat de reparare. Reinstalarea Development curată cere confirmare explicită, identifică exact resursele proprii, păstrează sursele și cache-urile și nu afectează alte proiecte.
- Verifică din nou porturile și conflictele înainte de eliminarea resurselor. Nu folosește curățări Docker globale, nu elimină volume necunoscute și nu adoptă automat proiecte neînregistrate.
- Restart și recrearea containerelor păstrează datele persistente. Dezinstalarea păstrează implicit datele; ștergerea definitivă este o operațiune separată, confirmată prin identificatorul instanței.
- Production: backup coerent pentru DB, fișiere, extensii, configurări și secrete; restore demonstrat. Upgrade de core verifică release, compatibilitate și migrări. Rollback de imagine nu garantează rollback de schemă; recuperarea trebuie validată separat.
- Instalarea/actualizarea extensiilor nu este upgrade de core și nu necesită restart/rebuild al core-ului sau shell-ului.

## Decizii deschise

Validarea porturilor HTTP loopback și a proxy-ului Liberty, distribuții și arhitecturi suportate, praguri resurse, configurații Compose, căi runtime și volume, stocarea secretelor, nume instanțe, TLS, integrarea vhost-urilor Nginx pe host și rezoluția domeniilor, registry OCI și manifest de release, verificarea provenienței, mod neinteractiv, DB extern dacă va fi suportat, migrarea statică și procedurile backup/restore/upgrade. Nu implementăm variante speculative înainte de aprobarea contractului relevant.

## Acceptare

Criteriile Etapei 0 sunt în [foundation-plan.md](foundation-plan.md). Pentru Production se adaugă instalare reală pe server curat, bootstrap administrator, autentificare, HTTPS, verificarea integrității release-ului, recuperare după instalare întreruptă, backup/restore, upgrade/rollback și compatibilitate extensii. Niciun criteriu nu este bifat fără probe reale.

## Revizie — Nginx pe host și fluxul UI (2026-12-16)

Decizii explicite ale product owner-ului: Nginx rulează pe host în ambele medii, installerul solicită domeniul, Install pornește direct din review, iar Repair installation se elimină din meniu. Această revizie înlocuiește topologia de acces public direct prin frontend din DEV-006; trei servicii în Development și două în Production sunt ținta, conform reviziei runtime acceptate. Template-urile HTTP și WebSocket sunt în scripts/templates/nginx/. Implementarea trebuie să valideze domeniul și portul, să refuze conflictele cu vhost-uri existente, să configureze numai resurse proprii, să ruleze nginx -t înainte de reload și să păstreze configurația anterioară la eșec. TLS public, DNS/rezoluție locală și mecanismul de instalare Nginx rămân de validat; template-ul HTTP nu autorizează expunerea Production fără TLS. Open Liberty trebuie configurat să accepte headerele proxy doar de la proxy-uri de încredere. Angular Development trebuie să permită domeniul ales fără dezactivarea globală a verificării host-ului. Nu se declară aceste operațiuni implementate pe baza preview-ului.

### System Requirements — implementare inițială

Inventarul read-only afișează două secțiuni: System Requirements și Host Dependencies. Bash și privilegiile sunt colectate intern. Nu instalăm pachete sau modificăm servicii din această pagină. FOUND indică disponibilitatea executabilului și a versiunii, nu compatibilitatea garantată.

### Configurarea inițială a instanței — increment

System Requirements afișează listener-ele TCP locale pentru 80/443 și 8080/8081. Porturile publice pot fi partajate de Nginx; portul upstream ales se verifică din nou înainte de creare, fără a garanta rezervarea. Docker daemon local se probează read-only; când accesul este refuzat, utilizatorul poate accepta explicit sudo, iar parola este gestionată de sudo. Nu modificăm grupul docker și nu adoptăm contexte remote/rootless implicit. În incrementul inițial lipsa Docker/Compose bloca pregătirea. Incrementul Host Dependencies de mai jos instalează pachetele lipsă cu acord explicit.

Install pregătește configurația și secretele, fără a porni servicii. Pentru acest increment, directorul runtime al instanței trebuie să fie nou sau gol, deținut de utilizatorul curent dacă există deja, în afara Git (inclusiv alte worktree-uri detectabile), cu părinte canonic, fără symlink-uri, și acces la directorul instanței. Pentru căile personalizate păstrăm necesitatea accesului direct. Calea standard `/opt/fluidweb/<instance-name>` permite un părinte inexistent sau fără drept de scriere, numai într-o ierarhie controlată de root; după Install și acord explicit pentru sudo, se creează baza dacă lipsește și exclusiv subdirectorul nou al instanței (0700, UID/GID utilizator curent). Nu se schimbă proprietarul directorului părinte și nu se preiau directoare existente prin sudo. Verificarea include fișiere ascunse și subdirectoare; un director nevid este refuzat fără suprascriere. Alte instanțe din directorul părinte nu sunt afectate. Directorul gol este securizat la 0700 numai după Install; secretele și configurația sunt scrise fără sudo; refuzul acordului anulează instalarea. În acest increment calea absolută folosește caractere alfanumerice, punct, underscore, cratimă și slash; validarea înainte de review permite corectarea formularului și se repetă înainte de scriere. Formatul provizoriu instance.conf v1 este date, nu shell executabil; director 0700, fișiere 0600, secrete independente de 256 biți din /dev/urandom, referințe relative. Starea prepared nu înseamnă instalat. În caz de eroare, păstrăm starea incompletă, fără ștergere automată. Configurația Compose, verificarea conflictelor de resurse și vhost, TLS, recovery și instalarea serviciilor rămân etape separate.

### Port upstream și anularea instalării

Installerul propune primul port fără listener TCP, pornind de la 8080 (Development) sau 8081 (Production), într-o fereastră de maximum 100 de candidați. Verificarea se repetă înainte de salvare; utilizatorul poate introduce manual alt port. Nu persistăm liste de porturi libere și nu pretindem rezervarea portului pentru instanțe pregătite, dar nepornite. Ctrl+C în fluxul de instalare anulează operațiunea curentă și revine la meniul principal cu mesajul `Installation canceled.`. Resursele runtime deja create sunt păstrate, fără rollback distructiv automat; recuperarea completă rămâne parte din lifecycle.

### Database infrastructure și inițializarea aplicației

Etapa Database instalează exclusiv infrastructura: imaginea oficială `postgres:18.7-trixie` (versiune exactă, fără `latest`; digestul OCI nu este încă fixat), volum persistent la `/var/lib/postgresql`, serviciul Compose `db`, fără publicarea portului PostgreSQL pe host. Baza `fluidweb` aparține rolului tehnic `fluidweb`, fără privilegii de superuser/creare roluri/creare baze/replicare. Contul bootstrap postgres are secret separat. Conexiunea aplicației este `db:5432`; parola tehnică rămâne în fișierul runtime protejat. `database.ready` este scris numai după health check și verificare TCP autentificată, versiune exactă, proprietar, privilegii și lipsa tabelelor aplicației. `STATE=prepared` nu înseamnă instalat. Logul bazei și resursele sunt păstrate la eșec; nu se adoptă resurse Docker existente. Verificarea Docker reală, blocarea concurentă între instanțe și recuperarea sunt încă necesare.

**Contract aprobat pentru instalarea aplicației:** nu există wizard web. Installerul pornește infrastructura și aplicația, apoi rulează comanda `fluidweb-admin create` în containerul aplicației și afișează în rezumat URL-ul, username-ul `admin` și parola generată, o singură dată. Manage oferă Reset password, exclusiv pentru acest cont; Disable MFA nu este implementat încă. Contractul complet: [BOOT-018 și BOOT-019](https://github.com/cristake007/fluidweb/blob/dev/docs/bootstrap.md).

### Configurație Compose și Clean reinstall v1

Configurația runtime `.env` conține selecția exactă `POSTGRES_IMAGE=postgres:18.7-trixie`; nu conține parole. `instance.conf` păstrează metadatele și conexiunea, iar secretele rămân în fișiere individuale. Installerul transmite explicit fișierul `.env` către Compose. Manage Installations descoperă instanțe reale din `/opt/fluidweb` sau acceptă selectarea unei căi canonice deținute de utilizator, cu numele directorului identic cu numele instanței. Clean reinstall v1 este o resetare exclusiv Development a infrastructurii PostgreSQL, nu a întregii platforme: verifică identitatea și resursele Docker, acceptă doar configurațiile DB-only cunoscute, cere confirmarea prin numele instanței și recreează baza și artefactele generate ale bazei. Păstrează configurația instanței, secretele și sursele; nu atinge alte proiecte. Este compatibil cu template-ul anterior DB-only fără `.env`. Dacă toate resursele lipsesc, poate relua etapa Database; resursele orfane fără identitate verificabilă sunt refuzate. Blocarea concurentă, lifecycle complet, integrarea cu viitoarele servicii și verificarea Docker reală rămân necesare. Nu se execută operațiuni Docker sau installer concurente în timpul resetării.

## Revizie acceptată — Runtime și distribuție (2026-12-16)

[Runtime și distribuție](runtime-distribution.md) este contractul curent pentru topologie, nomenclatură, versiuni, publicarea fișierelor statice și modelul EspoCRM 10. Descrierile istorice ale etapelor installerului nu sunt specificații pentru topologia finală. Validarea reală raportată de product owner: instalare PostgreSQL 18.7 și Clean reinstall v1, container healthy, autentificare și schemă goală verificate. Persistența la restart și locking-ul concurent rămân de demonstrat.

### Clean reinstall — clarificare de scop

Clean reinstall este reinstalarea aplicației complete în Development, nu o operațiune separată de resetare a bazei de date. Versiunea DB-only a fost un increment temporar de test; Backend și toate etapele ulterioare se integrează în același flux incremental. Instalarea și reinstalarea backendului se execută din install.sh, fără comenzi Docker manuale. Backendul Production nu se construiește pe host.

### Host Dependencies — increment

Installerul planifică și instalează pachetele lipsă numai cu acord explicit, folosind APT și sursele deja configurate. Suport inițial automat Debian 13 și Ubuntu 24.04/26.04; Docker Engine minim 24.0, Compose minim 2.24, Buildx în Development și Nginx pe host. Nu schimbă sursele APT, nu înlocuiește distribuția Docker existentă și nu repornește daemonul existent. Verificarea System Requirements rămâne read-only. Vezi [installer README](../scripts/README.md). Probele reale pe un host curat rămân de executat.

## Revizie Java — 2026-12-16

Stack-ul și topologia HTTP din [runtime-distribution.md](runtime-distribution.md) înlocuiesc descrierile PHP/FastCGI. Installerul actual păstrează implementarea și istoricul validat; funcțiile backend, imaginile, template-urile Compose/Nginx și diagnosticele PHP urmează să fie adaptate. Configurația DB, protecția resurselor, interfața Bash/ANSI și criteriile Clean reinstall rămân neschimbate funcțional. Verificarea unui socket FPM nu mai constituie criteriu pentru Java; se verifică HTTP liveness/readiness și conexiunea DB, fără inițializare de tabele business. Porturile, variabilele și numele resurselor Java se definitivează în task-ul installerului. Nicio modificare de cod installer în această revizie.

## Structura installerului — separare aprobată

`install.sh` rămâne entry point oficial; `scripts/admin_menu.sh` încarcă modulele, gestionează argumentele și lifecycle-ul terminalului. Paginile și navigarea sunt în `scripts/menus/` (main, configuration, installation, requirements, management); `scripts/lib/` deține componentele UI reutilizabile și operațiunile efective. Modulele sunt încărcate prin source în aceeași sesiune Bash, cu aceeași graniță de subprocess pentru instalare. Separarea este structurală, nu schimbă contractul funcțional, UI sau resursele Docker. Migrarea backendului Java urmează separat. Vezi [installer README](../scripts/README.md).

## Execuție root și utilizator standard — cerință aprobată

Installerul trebuie să suporte execuția directă ca root și execuția ca utilizator standard, fără a obliga administratorul să creeze un cont pe host. Root execută operațiunile autorizate direct; utilizatorul standard folosește Docker direct când are acces și sudo explicit doar unde este necesar. Confirmările operațiunilor destructive, verificările de ownership/identitate și protecția secretelor rămân obligatorii inclusiv pentru root. Nu se adoptă automat resursele altei instanțe sau fișierele altui utilizator.

Identitatea operatorului pe host și identitatea procesului aplicației în container sunt responsabilități distincte. Backendul Java și frontendul Development trebuie proiectate pentru ambele moduri, fără a impune UID 0 procesului aplicației, fără chmod 777, schimbări recursive ale proprietății repository-ului sau relaxarea permisiunilor secretelor. Build-urile și cache-urile rămân în Docker, sursele editabile pe host rămân ale proprietarului lor. Alegerea UID/GID din container și accesul la volume/secrete se validează prin instalare reală în ambele moduri. Nu se instalează JDK, Maven sau Node.js pe host.

Backendul Java înlocuiește restricția UID 0: operatorul root primește runtime UID/GID 10001, operatorul standard își păstrează UID/GID. Bootstrap-ul din container pregătește exclusiv mount-urile dedicate și copia privată a secretului, apoi reduce privilegiile înainte de Maven/JVM. Sursele sunt montate read-only, target și cache separate. Portul backend este ales din 9080–9179, diferit de frontend, publicat pe loopback. Suportul trebuie confirmat prin instalare Docker și Clean reinstall în ambele moduri; nu declarăm validare pe baza codului.

**Interfață terminal:** un singur panou de lucru, fără Session Log, jurnal temporar sau opțiune de comutare. Progresul pe subetape, mesajele de stare și fișierele de log ale operațiunilor se păstrează.

**Meniul principal:** New installation, Manage installations, System requirements și Exit. Pagina separată Diagnostics este eliminată; inventarul hostului rămâne în System Requirements, inclusiv Host Dependencies. Health check al instanței rămâne o operațiune separată, de implementat în Manage installations.

**Lifecycle — increment:** Manage installations afișează starea reală a containerelor existente. Start pornește și verifică Database, apoi Backend; Stop oprește în ordine inversă; Restart execută Stop și Start. Se reutilizează verificarea de apartenență la instanță, fără build, recreare, down sau ștergerea volumelor. Instanțele DB-only rămân administrabile. Nu se declară platforma instalată doar pe baza stării containerelor. Frontend, Nginx și verificarea integrală urmează. Validarea pe host real este necesară.

**Meniul instanței:** pagina Configuration este eliminată (nu oferea o operațiune efectivă). Fișierul `instance.conf`, validarea sa și formularul de configurare New installation rămân neschimbate.

**Development — frontend și Nginx:** pagina originală Angular CLI, generată în Docker cu lockfile, fără shell personalizat sau autentificare. Sursele, activele publice și configurația Angular/TypeScript sunt bind-mounted read-only din workspace-ul hostului, cu recompilare la modificarea surselor. Node și dependențele rămân în Docker. Nginx pe host ascultă portul 80, rutează /api/ către Java și restul către Angular; acceptăm domeniu sau IPv4 explicit în Development. Nu deschidem firewall și nu publicăm direct porturile Docker. Accesul public HTTP este doar pentru verificare temporară Development. Verificarea finală testează local ruta Nginx către Angular și API/JDBC, nu accesibilitatea externă. Clean reinstall și lifecycle includ frontend. Nu este încă implementat wizardul de setup, TLS sau Production. Verificarea reală pe server este deschisă.

**Uninstall — increment:** ștergere definitivă a instanței verificate, inclusiv date PostgreSQL, containere, volum, rețea, vhost Nginx și director runtime cu secrete/loguri. Confirmare prin numele exact. Opțiunea de ștergere a checkout-ului curent apare numai dacă verificările preliminare confirmă că sursele pot fi eliminate; în caz contrar, dezinstalarea instanței rămâne disponibilă independent de checkout. Ștergerea checkout-ului necesită confirmarea separată a căii canonice, verificarea worktree-ului, a celorlalte instanțe standard și a mount-urilor. Instanțele custom neprovisionate nu pot fi descoperite exhaustiv. Nicio curățare globală Docker sau dezinstalare pachete; Nginx comun rămâne. Nu executăm operațiuni concurente. Resursele neverificabile sunt refuzate, iar un eșec poate lăsa stare parțial eliminată. Validarea pe host real rămâne necesară.

## Revizie acceptată — două instanțe fixe pe host

Development: `fluidweb-dev`, `/opt/fluidweb/fluidweb-dev`. Production: `fluidweb-prod`, `/opt/fluidweb/fluidweb-prod`. Identificatorul și directorul nu sunt editabile în installer, iar proiectul Compose poartă același nume. New installation refuză un slot ocupat și reutilizarea resurselor Docker existente. Manage installations prezintă numai cele două sloturi; nu mai oferă căi custom. Domeniul/IP și porturile locale configurabile rămân. Development utilizează checkout-ul sursă prin bind mounts; Production va utiliza imaginea versionată, nu sursele Development. Uninstall păstrează checkout-ul dacă verificările identifică alte instanțe sau containere dependente. Resursele instanțelor istorice nu se mută, redenumesc sau șterg automat: se dezinstalează explicit cu revizia anterioară înainte de adoptarea celor două sloturi. Contractele istorice de nume și căi custom sunt înlocuite de această revizie; funcțiile interne generice de validare/ownership se păstrează. Production rămâne DB-only până la implementarea distribuției. Validarea pe host real este deschisă.

**Acces Development:** înainte de selectarea portului upstream, installerul solicită Localhost (127.0.0.1, acces limitat la loopback prin ACL Nginx) sau Public IP (IPv4 detectat automat prin HTTPS la api.ipify.org, curl/wget existent, timeout și validare). Dacă detecția eșuează, nu se instalează nimic și se poate relua alegerea. Listenerul Nginx comun rămâne pe 80, porturile Docker pe loopback. Adresa selectată se persistă în DOMAIN și configurează Nginx/Angular; nu se modifică firewallul. Adresa de ieșire nu garantează accesul de intrare prin NAT/firewall. Production păstrează domeniul și stadiul DB-only. Instanțele existente păstrează configurația până la reinstalare explicită. Nu se introduc teste CI noi.

**View logs — increment:** separă fișierele log de provisioning (Database, Backend, Frontend, Nginx) de stdout/stderr Docker ale containerelor verificate (Database, Backend, Frontend). Production DB-only afișează Database. Ultimele 100 de linii și, pentru containere, flux live cu timestamp; Ctrl+C revine la meniu. Buffer-ul normal al terminalului permite scrollback și meniul ANSI este restaurat ulterior. Logurile nu sunt executate, caracterele ASCII de control sunt eliminate, conținutul nu este redactat. Nu se introduc servicii/dependințe noi și nu se schimbă infrastructura. Validarea pe terminal real rămâne deschisă.

**Health check — increment:** verifică identitatea instanței și resursele Docker, starea containerelor, autentificare SQL read-only cu rolul aplicației, endpoint-urile Java live/ready, pagina HTTP Angular, serviciul Nginx și vhost-ul gestionat, rutele Nginx către Angular și API. Rezultatele sunt individuale; FAILED, WARNING, SKIPPED nu sunt mascate ca succes. Production DB-only rămâne incomplet. Verificarea nu modifică infrastructura sau schema, nu testează accesul extern și nu execută reparații. Folosește curl dacă există, altfel proba Node efemeră din imagine locală (fără pull). Repetarea verificărilor este disponibilă în meniu. Validarea pe host real este deschisă.

**Backup & restore — increment acceptat:** un singur motor pentru cele două sloturi, director persistent comun `custom/` per instanță, backup-uri manuale în `/opt/fluidweb/backups/<instance>/<id>` (0700), în afara runtime-ului. Dump PostgreSQL format custom, configurație, secrete, custom, manifest și SHA-256; verificare completă de citire a dump-ului, fără transfer extern. Backup-urile supraviețuiesc Clean reinstall și Uninstall. Serviciile aplicației pornite sunt oprite temporar; DB rămâne pornită. Restore cere confirmare, backup de siguranță verificat, restaurare într-o bază temporară și switch tranzacțional, apoi înlocuirea custom și validare SQL. Restore automat doar în aceeași instanță cu configurație/secrete/imagine DB identice; recuperarea pe host gol și restore între versiuni nu sunt încă implementate. Nu se suprascriu automat secretele și configurația infrastructurii. Directorul custom este rezervat acum, integrarea cu runtime-ul și fișierele/extension registry urmează. Datele globale PostgreSQL și setările la nivel de bază nu sunt acoperite integral de această versiune. Secretele din backup nu sunt criptate; acces restricționat, mutarea externă este responsabilitatea operatorului. Checksum-urile nu autentifică proveniența; restore doar din backup de încredere. Testarea reală și scenariile de întrerupere sunt obligatorii înainte de Production. Fără CI nou.

**Rollback la update — contract aprobat (2026-12-17):** un update eșuat revine automat la versiunea anterioară, inclusiv baza de date, și repornește aplicația, în Development și Production. Contractul complet: [BOOT-020](https://github.com/cristake007/fluidweb/blob/dev/docs/bootstrap.md). Incrementul Development descris mai jos nu îl respectă încă: lasă aplicația oprită și nu restaurează baza. Update Production nu există încă. Verificarea de compatibilitate a restaurării respinge o configurație Production cu altă imagine, deci rollbackul trebuie să readucă întâi configurația anterioară.

**Update Development — increment inițial:** meniul verifică origin/dev, afișează revizia disponibilă și modificările, cere confirmarea și aplică exclusiv fast-forward la revizia verificată. Actualizările installerului nu repornesc aplicația; actualizările backend/frontend cer backup verificat, runtime sănătos și reconstruiesc numai componentele afectate. Sursele locale modificate sunt protejate; scaffold-ul Angular neversionat rămâne intact și blochează actualizările frontend până la versionarea workspace-ului. Modificările infrastructurii/Compose și migrările DB sunt în afara contractului. Recuperarea după switch încearcă revenirea la sursa și imaginile anterioare, păstrând aplicația oprită până la verificare; fără restaurare automată DB. Istoricul este local, iar Production nu se actualizează înainte de release. Se păstrează detecția IP prin ipify, fără detecție hibridă. Validarea pe host real este deschisă.

## Separarea repository-urilor — contract curent

`fluidweb-installer` deține exclusiv orchestrarea infrastructurii, template-urile Compose/Nginx și administrarea instanțelor; `fluidweb` deține backend, frontend, Dockerfile-uri și contractele aplicației. Dezvoltarea activă este pe `dev` în ambele repository-uri. Development clonează aplicația privată în `/opt/fluidweb/fluidweb-dev/source` folosind autentificarea Git deja configurată pentru operator. Nu se introduc secrete Git în configurația FluidWeb. Production va consuma imaginea OCI publicată de aplicație și nu are checkout. Update actualizează exclusiv aplicația; installerul nu se autoactualizează. Clean reinstall verifică/clonează sursa înainte de resetarea explicit confirmată a DB. Uninstall păstrează checkout-ul installerului și solicită confirmare separată pentru ștergerea checkout-ului aplicației din runtime. Instanțele vechi nu sunt migrate automat, iar Update refuză bind mount-uri către checkout-ul vechi. Backup înregistrează revizia aplicației numai când sursa poate fi identificată; nu include surse necomise. Copiile istorice ale aplicației au fost eliminate după adaptarea testului Docker pentru checkout-ul separat. Specificațiile arhitecturale canonice sunt în [fluidweb/docs](https://github.com/cristake007/fluidweb/tree/dev/docs). Acest contract înlocuiește descrierile anterioare de monorepo scripts/aplicație. Validarea reală și eliminarea duplicatelor rămân deschise.

**Recuperare Development orfan:** dacă lipsesc metadatele runtime dar resursele Docker există, Manage installations oferă `Inspect / recover orphan Development`. Nu se modifică ownership-ul instanței existente și nu se adoptă automat datele. Se verifică identitățile Compose, volumul, rețeaua și template-ul Nginx; după confirmare se exportă și verifică dump-ul DB, se elimină doar resursele verificate și se mută resturile runtime în carantină. Dump-ul nu este un backup complet restaurabil din meniul normal. Uninstall obișnuit cere sudo explicit pentru directorul fix aflat sub părintele root. Recuperarea Production și cazurile de resurse parțial eliminate rămân deschise; validarea pe host real este necesară.

**Runtime configurabil:** un singur slot per mediu, numele Docker rămân `fluidweb-dev` și `fluidweb-prod`. Calea propusă `/opt/fluidweb/<nume>` este editabilă, cu basename fix și părinte custom existent și accesibil operatorului. Registrul host root-owned `/opt/fluidweb/.<nume>.path` păstrează calea custom (fără secrete); fallback pentru instalările existente este calea standard. Nu se suprascrie un slot înregistrat; Uninstall și recuperarea verificată eliberează înregistrarea după eliminarea/quarantine runtime. Ștergerea privilegiată rămâne limitată la calea standard. O singură aprobare sudo acoperă Docker și operațiunile host necesare acțiunii; confirmările destructive rămân obligatorii. Această decizie supersedează calea runtime fixă. Validarea pe host real este deschisă.


### Direcția distribuției Production

Installer-ul consumă o singură imagine versionată `ghcr.io/cristake007/fluidweb:<version>`, fără checkout Git sau compilare pe hostul Production. Tag-ul release-ului va fi selectat în configurare și referința rezolvată la digest înainte de pornire. Imaginea trebuie să publice contractul HTTP, variabilele de conectare la PostgreSQL, secretele, health endpoint-urile și modul în care servește frontendul. Nu există încă un artefact Production publicat; ecranul actual pregătește numai baza de date și nu validează o instalare completă de aplicație. Implementarea Compose, Nginx, lifecycle, backup, restore și update pentru noua imagine trebuie verificată împreună cu primul artefact.

**Production — imaginea salvată și reluarea instalării (2026-12-17):** fiecare instanță Production folosește imaginea salvată în propriul `production.env`, nu imaginea curentă din installer. Se acceptă doar `ghcr.io/cristake007/fluidweb:<tag>@sha256:<64 hex>`, iar portul trebuie să fie cel din `instance.conf`; altfel instanța este refuzată. Aceeași imagine salvată este folosită la Start/Stop, loguri, health check, backup (`APPLICATION_RELEASE`), verificările Nginx și uninstall. Imaginea din installer se folosește numai la instalări noi sau la cele neterminate care nu au salvat încă o imagine. Manage oferă `Resume installation` numai pentru Production neterminată: reia de la prima etapă neterminată (Database, imaginea, Nginx, verificarea finală) și nu șterge sau recreează baza, volumul, secretele ori `instance.conf`. Baza existentă este acceptată numai după verificarea identității Docker și a conexiunii autentificate, cu schema aplicației goală; altfel Resume se oprește cu mesaj. Finalizarea este marcată prin `installation.ready`, scris numai după verificarea HTTP prin Nginx; o instanță finalizată nu poate fi reluată. Instanțele instalate înainte de această versiune nu au marcajul, deci Resume apare și execută doar verificarea finală. Teste: `scripts/tests/production-resume.sh` (Docker și Nginx simulate). Validarea pe server real este deschisă.

**Contul admin la instalare (2026-12-17):** după ce aplicația este ready și verificările HTTP trec, etapa separată `Administrator account` rulează `fluidweb-admin create` în containerul aplicației (`backend` în Development, `fluidweb` în Production), la New installation, Clean reinstall și Resume installation. Parola vine numai din stdout-ul comenzii, rămâne doar în memoria installerului și apare o singură dată în rezumat, sub `Login data/information to your FluidWeb instance:` (URL, `Username: admin`, `Password:`). Nu ajunge în loguri, fișiere, argumente sau mesaje de eroare; stderr-ul comenzii merge în logul instanței. Dacă adminul există deja (cod 3), parola nu se schimbă, iar rezumatul trimite la Manage > Reset password. Production este marcată finalizată (`installation.ready`) numai după ce adminul există; dacă etapa eșuează, Resume repetă verificarea HTTP și etapa admin, fără să atingă datele. O imagine fără comanda `fluidweb-admin` primește mesaj clar că este nevoie de o versiune nouă. Teste: `scripts/tests/admin.sh`, `scripts/tests/production-resume.sh`.

**Reset password în Manage (2026-12-17):** pentru Development și Production, Manage > Reset password cere confirmare, rulează `fluidweb-admin reset-password` și afișează `Username: admin` și parola nouă, o singură dată. Dacă adminul nu există (cod 4), oferă crearea lui și afișează parola. Dacă imaginea nu are comanda, mesajul spune că este nevoie de o versiune nouă a aplicației. Nu se acceptă alt utilizator. Disable MFA nu este implementat încă.
