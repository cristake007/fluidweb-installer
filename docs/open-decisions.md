# Decizii deschise

Nu redeschide deciziile funcționale aprobate fără motiv și acordul product owner-ului. Contractele complete sunt DRAFT; ID-urile aprobate se păstrează.

| Temă | Decizie |
|---|---|
| Morph | ORM-001 model/contribuții; ACC-001 restricții; PRD și vertical slice |
| Metadata | META-010 revizii atomice, cache, coordonare DDL și operațiuni în curs |
| Extensii PHP | PoC autoload, servicii, rute, upgrade/disable fără restart |
| Extensii Angular | PoC pachet compilat după build host; SDK/versioning, teme, upgrade și rollback |
| Auth | Revizie USR-001/005/007/018; JSON API, sesiuni PostgreSQL, CSRF, revocare, identificatori |
| Infrastructură | app/ → backend/, Docker/installer/CI/harness, PG18 |
| API | Contractele administrative, paginare, erori, versiuni, permisiuni |
| UI | Shell fresh, componente generice, registry, tokenuri/layout |

Discută și validează doar ce blochează slice-ul următor. Niciun DRAFT nu autorizează implementarea arbitrară.
