# Stack tehnologic

**Stare:** direcție selectată pentru proiectul nou. Versiunile exacte, matricea de compatibilitate și mecanismele nevalidate rămân deschise. Nu există încă aplicație sau dependențe instalate.

| Strat | Tehnologie / direcție | Observații |
|---|---|---|
| Backend | PHP + Symfony | Workspace nativ Composer în core/; fără backend Java |
| Frontend | Angular, standalone, Angular CLI, SCSS | Workspace nativ în frontend/, routing; fără SSR/SSG în fundație |
| UI | NG-ZORRO (Ant Design pentru Angular) | Componente native; fără Tailwind, Spartan sau CSS framework paralel |
| Bază de date | PostgreSQL 18 | Exclusiv PostgreSQL în FluidWeb V1; instalare nouă |
| SQL | Doctrine DBAL | Fără ORM paralel; versiune compatibilă cu Morph |
| Persistență dinamică | Morph Data | Proiect independent: Model, Schema, Query, Record Engine; integrarea nu este implementată |
| Autorizare | Access Engine (FluidWeb) | Politici administrate prin Role Manager, evaluare centralizată, aplicarea restricțiilor prin contracte validate |
| Autentificare | Symfony Security | Contractele User Manager, sesiuni server-side în PostgreSQL, cookie protejat și CSRF; implementarea se validează separat |
| API | HTTP/JSON, same-origin | Frontendul nu este autoritate pentru autorizare; contracte și versionare de aprobat |
| Execuție | Docker Engine + Compose v2 | Development și Production; Nginx pe host ca reverse proxy pentru domeniul instanței, frontend pe loopback |
| Installer | Bash, ANSI terminal nativ | Entry point comun install.sh; fără dependențe UI externe |
| Teste | Instrumentele native PHP/Symfony, Angular și teste PostgreSQL, Docker/installer | Frameworkurile și versiunile exacte se aprobă la inițializare |
| CI și versionare | Git, GitHub Actions | Harness adaptat de la zero, release-uri versionate, lockfiles |

## Invariante

- Nu importăm cod Java, Spring Boot, Hibernate, PF4J, Maven, Twig, CSS sau JS vechi. Nu reutilizăm backendul FluidWeb-old.
- Nu introducem Doctrine ORM, o a doua implementare Morph, microservicii, Kubernetes, Redis, brokeri sau search engine fără o nevoie demonstrată și decizie explicită.
- Morph Data rămâne independent de FluidWeb. PostgreSQL este alegerea FluidWeb, nu o restricție impusă automat proiectului Morph. Câmpurile dinamice ale FluidWeb au reprezentare fizică; JSONB este permis pentru metadata conform contractelor, nu ca substitut generic al modelului relațional.
- Extensiile PHP și UI instalabile/actualizabile la runtime fără restart sau rebuild al core-ului și al shell-ului reprezintă o cerință, nu o capabilitate demonstrată. Prototipuri izolate înainte de implementarea dependentă; nu presupunem că autoloading, containerul Symfony sau Angular CLI rezolvă automat cerința.
- Build-urile reproducibile folosesc lockfiles, versiuni explicite și imagini fixate pentru release. Nu se folosește tag-ul latest pentru distribuția de producție.
- Alegerea versiunilor PHP, Symfony, DBAL, Node.js, Angular și NG-ZORRO se documentează cu compatibilitate oficială, suport și rezultate de build/test la Etapa 0. Nu introducem numere de versiuni neverificate în contract.

Referințe: [Morph Data](https://github.com/cristake007/morph-orm), [deciziile funcționale anterioare](https://github.com/cristake007/springbot-test/tree/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs), [instalare](installation.md), [fundație](foundation-plan.md). PoC-urile Java și codul vechi nu sunt dovadă de funcționare a noului stack.
