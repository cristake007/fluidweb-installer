# Record Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

Persistență explicită, CRUD și relații, tipuri, tranzacții, operațiuni bulk și concurență optimistă. Fără Unit of Work, Identity Map sau clase generate ca cerință inițială.

## Cod existent de evaluat (app/src/)

Platform/Record/RecordStore.php, PostgreSqlRecordStore.php, RecordDefinition.php, GenericRecordService.php (granița aplicației), RecordMetadataProjector.php (consum UI).

## Criterii preliminare de acceptare

CRUD cu câmpuri runtime, integritate, restricții atomice la scriere, versiuni optimiste, rollback, bulk și lifecycle referințe polimorfice. Teste de contract înainte de înlocuire.

## Decizii deschise

Forma record, ULID actual vs UUID propus, tipuri, lifecycle/events, tranzacții și integrare Access.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
