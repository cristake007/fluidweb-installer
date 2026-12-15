# Query Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

Compilează filtre structurale la nivel de entități/relații în SQL parametrizat cu DBAL QueryBuilder. Nu recreează generator SQL general.

## Cod existent de evaluat (app/src/)

Platform/Metadata/NormalizedQuery.php, QuerySelectContract.php, QuerySelectValidator.php; Platform/Record/PostgreSqlRecordStore.php; Controller/Api/RecordController.php (limit simplu).

## Criterii preliminare de acceptare

AND/OR/NOT, to-one/to-many, sort/paginare deterministă fără duplicate, count/agregări corecte, parametri tipizați. Restricții în filtre, sortare, relații și agregări; fără inferențe neautorizate.

## Decizii deschise

AST, null semantics, operatori, tipuri, pagination contract, cost, ACC-001.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
