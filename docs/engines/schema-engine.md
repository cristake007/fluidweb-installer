# Schema Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

PostgreSQL, DBAL comparator/introspecție; engine gestionează intenția, proprietatea și siguranța evoluției tabelelor fizice.

## Cod existent de evaluat (app/src/)

Platform/Metadata/DynamicSchemaManager.php, RelationshipSchemaManager.php, ResolvedSchemaMaterializer.php, MaterializationStateStore.php; Platform/Database/PostgreSqlSchemaDialect.php.

## Criterii preliminare de acceptare

Preview fără mutații, redenumire explicită, idempotent, protecția obiectelor neadministrate inclusiv în tabele administrate, retenție la disable, confirmare ștergeri, rollback. Teste cu date, concurență și tabele mari.

## Decizii deschise

Identitatea fizică, registrul de ownership, obiecte native PG, stale plan, locks și moduri de execuție. Prefixele din prototip nu sunt contract.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
