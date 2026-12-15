# Instalare și medii

**Stare: DRAFT tehnic pentru Symfony + Angular.** Principiile DEV-001–014 sunt păstrate, mecanismele Java sunt supersedate. [Contractul integral anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/installation.md).

- Docker Compose în dev/prod, installer unic, o instanță de development resetabilă cu date separate (DEV-001–004).
- Frontend Angular/Nginx, backend Symfony/PHP, PostgreSQL 18; un origin public, fără expunere directă PHP/DB; detaliile transportului se validează (DEV-005/006).
- Volume persistente și cache dev separate. Recompilare Angular/reload PHP numai în development; producție release-uri versionate (DEV-007/008).
- Migrări statice versionate, runner existent de evaluat. Schema dinamică și extensiile au contracte separate. Nu Flyway/JPA (DEV-009, revizie tehnică).
- Teste PostgreSQL18, reset explicit de test, instalare normală fără demo, numai administrator inițial (DEV-010/011).
- Monorepo backend/, frontend/, docker/, installer/, docs/, tests/, Compose la rădăcină. Secrete și infrastructură separate de Settings Manager (DEV-012/013).
- DEV-014: acceptarea infrastructurii se revalidează, nu copiem succesul PoC Java.

Actual: app/ și PG17 în development. Nu schimba tag-ul major PostgreSQL peste volumul vechi; backup/restore și upgrade documentat. Installerul actual install.sh rămâne până la migrarea verificată. Nu publica automat.

```sh
cp .env.example .env
docker compose -f compose.yaml -f compose.standalone.yaml --env-file .env up -d --build
docker compose -f compose.yaml -f compose.standalone.yaml --env-file .env exec -T php php bin/console lint:container
```

Acceptare: instalare/reinstalare, health, deep link SPA + API, session/CSRF, izolare servicii, persistență, backup/restore, build reproducibil, rollback. Vezi [planul](migration-plan.md) și [operațiuni istorice](legacy/operations.md).
