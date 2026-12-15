# Access Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

FluidWeb deține evaluarea politicilor; Role și Organization Manager furnizează politici/subiecți; Morph aplică restricții fără să cunoască rolurile.

## Cod existent de evaluat (app/src/)

Platform/Access/AccessContextResolver.php, ResolvedAccess.php, AccessConstraint.php, AccessAdministration.php; GenericRecordService.php și PostgreSqlRecordStore.php.

## Criterii preliminare de acceptare

Respectă ROL/USR/TEAM, default deny, deny explicit, politici obligatorii, row/field. Aceeași semantică în citire, relații, agregare, scriere, bulk și export. Restricții atomice și revocare conform reviziei active. UI nu autorizează.

## Decizii deschise

Algebra restricțiilor, combinare row/field, revocare, audit și operații de sistem. ACC-001 DRAFT; codul vechi supported, nu production-approved.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
