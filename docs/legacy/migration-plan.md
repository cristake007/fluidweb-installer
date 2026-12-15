# Plan de migrare — Symfony existent + Angular nou

**Stare:** plan pentru agent, nu implementare. Baseline `7a3a2fcdd9d8d3f1b85a74e86a8a8f2a0c07855f`. Nu rescrie platforma integral.

## Structura țintă

```text
FluidWeb/
  backend/         # Symfony, Composer, config, public, resources, src, tests
    src/
      Core/
        Managers/  # responsabilități funcționale
        Engines/   # adaptoare și engine host; Morph în vendor
      Controller/  # API JSON
      Security/
      Infrastructure/
  frontend/        # Angular CLI fresh
    src/app/
      core/        # auth, API client
      shared/      # componente reutilizabile
      layouts/     # shell, navigație
      features/    # manageri și workspace generic
    src/styles.scss
  docker/
  installer/
  docs/
  governance/
  tools/
  tests/
  compose.yaml
```

PHP PSR-4/PascalCase (EntityManager, SchemaEngine); TypeScript conform convențiilor CLI actuale, kebab-case fișiere, clase descriptive. Fără directoare/clase speculative. Nu muta codul Morph în FluidWeb.

## Slice 0 — Baseline și rename mecanic

Primul task al agentului. Pleacă de la main, notează SHA/CI. Pornește laboratorul existent, rulează harness/smoke tests și salvează rezultate. Mută app/ în backend/ prin git mv doar într-un slice separat. Actualizează Dockerfiles, Compose overlays, installer/release workflows, .dockerignore/.gitignore, CODEOWNERS, scripturi, paths ale evidenței și documentație. Caută toate referințele, inclusiv volumele și căile din container (nu confunda host cu /var/www/html).

ARCH001/002/005 și baseline-urile governance depind de app/. Integrity guard interzice slăbirea/redefinirea: propune versiuni noi cu acoperire echivalentă și mecanism de migrare verificat pentru referințele istorice, fără resetarea datoriei tehnice. Cere aprobarea reviziei de guvernanță. Nu combina rename de namespace/clasă cu schimbări de comportament.

Acceptare: aceeași aplicație Symfony și rezultate de test pe noua cale; nicio modificare DDL/date; build și installer verificate. Raportează baseline failures separat.

## Slice 1 — Probe de fezabilitate și Angular fresh

PoC separat: Angular + NG-ZORRO host; construiește o extensie după build host, instalează și încarcă fără rebuild/restart, SDK/versioning, stiluri, disable/upgrade/rollback. Nu promite sandbox. PoC PHP runtime: manifest, autoload, servicii/rute, metadata, dependențe, fără restart. Compară soluțiile înainte de alegere; nu impune Module Federation/Elements sau DI paralel.

Inițializează frontend/ cu Angular CLI, SCSS, routing și NG-ZORRO compatibile (verifică documentația oficială), standalone, fără SSR dacă nu apare o cerință. Nu copia Twig/CSS/JS/layout vechi. Lockfile npm, build/test. Docker dev/prod, un origin Nginx. Păstrează /api/v1 și /health separate de SPA fallback; testează deep link, asset, API.

Acceptare: build reproductibil, shell minimal, API health, dovezi PoC. Eșecul unei cerințe critice blochează mecanismul dependent.

## Slice 2 — API și prima experiență completă

Păstrează Symfony Security și servicii. Definește JSON login, logout, session/me, setup și CSRF, statusuri previzibile. Backendul autorizează. Existing API: GET /api/v1/metadata/entities, GET /api/v1/metadata/entities/{entity}, CRUD /api/v1/entities/{entity}/records. RecordMetadataProjector expune câmpuri, layout și capabilități.

Construiește shell, light/dark, navigation, un singur renderer tabel/formular/list-detail-edit pentru o entitate scalară de test. NG-ZORRO nativ; nu repeta form/layout/style pentru fiecare entitate. E2E login, admin creează entitate/câmp, regular user vede drepturile acordate, CRUD, reload, logout, erori. Nu presupune paginare avansată sau relații executabile din metadata veche.

## Slice 3 — Refactor incremental al managerilor

Identifică HTML controllers cu scrieri directe DBAL (AccessController, RoleController, SetupController etc.). Extrage servicii cu teste și adaugă adaptoare JSON; nu transforma direct Twig în JSON duplicat. Metadata/Entity/Layout, User/Role/Organization, Settings/Theme/Translation, Extension; restul conform contractelor aprobate. Nu adăuga CRM/HR în core.

Elimină Twig, bundle/config, PlatformExtension, public/assets vechi și HTML controllers numai după înlocuirea contractelor. Nu migra aspectul vizual vechi. Înlocuiește testele UI cu echivalent sau mai puternic; păstrează testele backend.

## Slice 4 — Morph Data

Depinde de PRD/contracte aprobate în [repo separat](https://github.com/cristake007/morph-orm). Reutilizează capabilitățile existente ca fixture/contract, nu copia kernelul PoC. Adaptează RecordStore, metadata materialization și restricții în slice-uri separate. Testează model/schema/query/record și access, date vechi, concurență, disable/retention, rollback. Nu schimba frontend și persistență simultan.

## Rename map inițial (DRAFT)

| Cod actual (app/src/) | Direcție |
|---|---|
| Platform/Metadata/MetadataManager + surse/registry | Core/Managers/Metadata |
| Platform/Metadata/RelationshipManager + administrare entități | Core/Managers/Entity |
| Platform/Metadata/LayoutManager | Core/Managers/Layout |
| Platform/Extension/ExtensionRegistry | Core/Managers/Extension |
| Platform/Access/AccessAdministration | Core/Managers/Role și Organization, după delimitare |
| Platform/Access/ResolvedAccess + resolver | Core/Engines/Access |
| Platform/Metadata/DynamicSchemaManager + materializer | adaptor Schema Engine, apoi Morph |
| Platform/Record/GenericRecordService + RecordStore | serviciu Record și adaptor Morph |
| Platform/Settings/SettingStore | Core/Managers/Settings |

Maparea este responsabilitate țintă, nu rename orb. Păstrează identitățile entităților, tabelelor, migrărilor și referințele DI până la revizie aprobată.

## Handoff

Agentul citește AGENTS, acest document și fișierele relevante. Începe strict cu Slice 0, propune Task Contract și raportează baseline. La final: SHA, fișiere, teste/comenzi reale, CI la SHA exact, riscuri, ce rămâne. Nu porni automat următorul slice, nu publica și nu schimba stack-ul.
