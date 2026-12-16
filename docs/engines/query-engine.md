# Query Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

Compilează filtre structurale la nivel de entități/relații în SQL parametrizat cu jOOQ, folosind tabele și câmpuri construite la runtime fără clase generate. Nu recreează generator SQL general.

## Referință de implementare

Codul FluidWeb-old rămâne exclusiv referință istorică în legacy; nu este candidat la import. Vezi [PoC Java](../java-feasibility.md) pentru dovezi restrânse și limite.

## Criterii preliminare de acceptare

AND/OR/NOT, to-one/to-many, sort/paginare deterministă fără duplicate, count/agregări corecte, parametri tipizați. Restricții în filtre, sortare, relații și agregări; fără inferențe neautorizate.

## Decizii deschise

AST, null semantics, operatori, tipuri, pagination contract, cost, ACC-001.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
