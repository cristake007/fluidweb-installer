# Structura repository-ului

**Stare:** structură țintă Java pentru proiectul nou. Convențiile de implementare se definitivează la Etapa 0; structura nu reprezintă fișiere deja create.

```text
FluidWeb/
├── backend/                 # workspace Java/Maven
│   ├── pom.xml
│   └── src/
│       ├── main/
│       │   ├── java/        # namespace Java de definit
│       │   ├── resources/
│       │   └── liberty/
│       │       └── config/  # configurație Open Liberty
│       └── test/
│           └── java/
├── frontend/                # workspace Angular CLI nativ
│   └── src/
├── installer/               # instalare și lifecycle, logică separată de UI
├── docker/                  # Dockerfiles și configurații specifice mediilor
├── tests/                   # instalare, integrare transversală și end-to-end
├── docs/                    # contracte și decizii
├── compose.yaml
├── install.sh
├── AGENTS.md
└── README.md
```

Fișierele Compose suplimentare, modulele Maven, organizarea internă a installerului și amplasarea harness-ului se stabilesc la Etapa 0. Core rămâne concept arhitectural. Nu există nivel fizic obligatoriu Core sau Platform. Maven și Angular păstrează structura nativă. Modulul SDK și separarea API/SPI se proiectează înaintea implementării extensiilor; nu se creează module goale preventiv.

## Convenții de cod

- Namespace Java propus ro.fluidweb, lowercase pentru pachete, PascalCase pentru clase; namespace-ul final se validează la inițializare. Un tip public per fișier, nume coerente cu responsabilitatea.
- Managerii folosesc denumirile canonice din [catalog](core-managers.md), de exemplu UserManager și RoleManager. Limitele și proprietatea datelor sunt determinate de contracte, nu de denumirile claselor vechi.
- FluidWeb deține AccessEngine. ModelEngine, SchemaEngine, QueryEngine și RecordEngine aparțin echivalentului Java independent al Morph Data; nu se implementează din nou în FluidWeb.
- Controllerele/servlet-urile și adaptoarele Jakarta/Open Liberty gestionează transportul și integrarea runtime-ului, nu dețin regulile funcționale și nu ocolesc managerii.
- SDK-ul extensiilor expune numai contracte aprobate, nu clase interne, conexiuni JDBC brute sau acces direct la datele protejate. Contractele nu oferă sandbox pentru cod trusted.
- Clasele auxiliare se introduc numai cu responsabilitate reală. Fără directoare goale, manageri fictivi, registry/store/service paralele sau straturi speculative.
- Frontend Angular standalone, convenții CLI validate, SCSS, NG-ZORRO, Native Federation. Shell, layout și componente reutilizabile înainte de pagini funcționale, fără framework UI propriu paralel.
- Sursele extensiilor de business și proiectul de persistență Java rămân în repository-uri separate. Nu se adaugă cod de business în core.

Vezi [stack](technology-baseline.md), [limitele core](core-boundary.md) și [installer](installation.md). Structura PHP existentă este supersedată, nu migrată încă.
