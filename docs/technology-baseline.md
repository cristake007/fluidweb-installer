# Stack tehnologic

**Stare:** direcție selectată; versiunile minime și contractele detaliate se validează separat.

| Strat | Țintă | Realitate |
|---|---|---|
| Backend | PHP + Symfony | app/ existent; PHP ^8.4, Symfony ^8.1 |
| Frontend | Angular standalone, SCSS | nou, fără Twig |
| UI | NG-ZORRO | versiune compatibilă de verificat |
| Database | PostgreSQL 18 | development vechi PG17; migrare necesară |
| SQL | Doctrine DBAL | ^4.3 actual, Morph testează 4.6 |
| Persistență | Morph Data independent | prototip; integrarea nu există |
| Auth | Symfony Security, sesiuni server-side, CSRF | form login vechi; JSON și persistența sesiunilor de validat |
| Runtime | Docker Compose, Nginx, PHP | installer existent, adaptare necesară |

Nu portăm Java, Spring Boot, Hibernate, PF4J, Maven, Twig, CSS sau JS vechi în noul frontend. Nu Tailwind/Spartan. Reutilizăm DBAL; Morph include Model, Schema, Query, Record, fără mecanisme ORM tradiționale inutile. PostgreSQL exclusiv în V1, câmpuri fizice (JSONB pentru metadata, nu stocare generică a datelor arbitrare). API same-origin, backendul autorizează. Extensii PHP și UI instalabile la runtime fără restart/rebuild sunt cerințe încă de demonstrat. Nu schimba stack-ul fără decizie explicită și probe.

Referințe: [FluidWeb baseline](https://github.com/cristake007/FluidWeb/tree/7a3a2fcdd9d8d3f1b85a74e86a8a8f2a0c07855f), [Morph Data](https://github.com/cristake007/morph-orm), [decizii anterioare](https://github.com/cristake007/springbot-test/tree/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs). PoC Java este istoric, nu dovadă PHP/Angular.
