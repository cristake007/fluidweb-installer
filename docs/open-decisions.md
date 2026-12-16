# Decizii deschise

Nu redeschide deciziile funcționale ACCEPTED fără motiv și acordul product owner-ului. Contractele complete sunt DRAFT; ID-urile aprobate se păstrează.

| Temă | Decizie |
|---|---|
| Fundație | Patch-uri TypeScript/Native Federation, lockfiles, build/test; namespace PHP, test runner și organizare harness; baseline acceptat în runtime-distribution.md |
| Runtime | Topologia frontend/backend/db, transport HTTP/FastCGI, proxy intern Angular/frontend, reload PHP și integrare Nginx pe host (aprobat ca punct de acces) |
| Installer | Configurații Compose, identificare instanțe, directoare runtime, volume, secrete, preflight și lifecycle; detalii în installation.md |
| Production | Matrice Linux/CPU, release OCI, TLS și DNS, integritate, backup/restore și upgrade |
| Migrări | Mecanism static PHP, ownership, tranzacții, recuperare și contractele separate pentru schema dinamică/extensii |
| Morph | ORM-001 model/contribuții; ACC-001 restricții; PRD și vertical slice |
| Metadata | META-010 revizii atomice, cache, coordonare DDL și operațiuni în curs |
| Extensii PHP | PoC autoload, servicii, rute, upgrade/disable fără restart |
| Extensii Angular | Native Federation ales; PoC pachet precompilat independent, SDK/versioning, teme, upgrade și rollback |
| Auth | Revizie USR-001/005/007/018; JSON API, sesiuni PostgreSQL, CSRF, revocare, identificatori |
| API | Contractele administrative, paginare, erori, versiuni, permisiuni |
| UI | Shell fresh, componente generice, tokenuri/layout și mecanism de extensibilitate |

Discută și validează doar ce blochează etapa următoare. Niciun DRAFT nu autorizează implementarea arbitrară. Prioritatea este [Etapa 0](foundation-plan.md).
