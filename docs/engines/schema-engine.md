# Schema Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

PostgreSQL, introspecție jOOQ/JDBC și comparație de schemă controlată de engine; engine gestionează intenția, proprietatea și siguranța evoluției tabelelor fizice.

## Referință de implementare

Codul FluidWeb-old rămâne exclusiv referință istorică în legacy; nu este candidat la import. Vezi [PoC Java](../java-feasibility.md) pentru dovezi restrânse și limite.

## Criterii preliminare de acceptare

Preview fără mutații, redenumire explicită, idempotent, protecția obiectelor neadministrate inclusiv în tabele administrate, retenție la disable, confirmare ștergeri, rollback. Teste cu date, concurență și tabele mari.

## Decizii deschise

Identitatea fizică, registrul de ownership, obiecte native PG, stale plan, locks și moduri de execuție. Prefixele din prototip nu sunt contract.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
