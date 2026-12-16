# Structura repository-ului

**Stare:** structură țintă pentru proiectul nou. Convențiile de implementare se definitivează la Etapa 0; structura nu reprezintă fișiere deja create.

```text
FluidWeb/
├── backend/                 # workspace Symfony/PHP/Composer
│   ├── config/
│   ├── public/
│   ├── src/
│   │   ├── Managers/
│   │   ├── Engines/
│   │   ├── Controller/
│   │   ├── Security/
│   │   ├── Infrastructure/
│   │   ├── Command/
│   │   └── EventSubscriber/
│   └── tests/
├── frontend/             # workspace Angular CLI nativ
│   └── src/
├── installer/            # instalare și lifecycle, logică separată de UI
├── docker/               # Dockerfiles și configurații specifice mediilor
├── tests/                # instalare, integrare transversală și end-to-end
├── docs/                 # contracte și decizii
├── compose.yaml
├── install.sh
├── AGENTS.md
└── README.md
```

Fișierele Compose suplimentare, organizarea internă a installerului și amplasarea harness-ului se stabilesc la Etapa 0. Directorul backend/ este denumirea fizică aprobată; Core rămâne concept arhitectural. Nu există nivel suplimentar backend/src/Core/ sau Platform/. Composer, Angular CLI și lockfiles păstrează structura nativă a workspace-urilor.

## Convenții de cod

- Convenție propusă pentru namespace-ul PHP: FluidWeb\\Core\\ mapat prin PSR-4 la backend/src/. PHP PascalCase, un tip principal per fișier și nume coerente cu responsabilitatea. Se validează la inițializare.
- Managerii folosesc denumirile canonice din [catalog](core-managers.md), de exemplu Managers/User/UserManager.php și Managers/Role/RoleManager.php. Limitele și proprietatea datelor sunt determinate de documentele respective, nu de denumirile unor clase vechi.
- FluidWeb deține AccessEngine (Engines/Access/AccessEngine.php). ModelEngine, SchemaEngine, QueryEngine și RecordEngine aparțin Morph Data, nu sunt implementate din nou în FluidWeb.
- Controllerele și adaptoarele Symfony gestionează transportul și integrarea frameworkului. Nu dețin regulile funcționale sau accesul direct de scriere care ocolește managerul responsabil.
- Clasele auxiliare se introduc numai când au o responsabilitate reală, cu denumiri descriptive. Fără directoare goale, manageri fictivi, registry/store/service paralele sau straturi speculative.
- Frontend Angular standalone, fișiere conform convențiilor CLI validate, SCSS, NG-ZORRO. Shell-ul, layout-urile și componentele reutilizabile se proiectează înaintea paginilor funcționale, fără un framework UI propriu paralel.
- Sursele extensiilor de business și Morph Data rămân în repository-uri separate. Nu se adaugă cod de business în core.

Vezi [stack](technology-baseline.md), [limitele core](core-boundary.md) și [installer](installation.md).
