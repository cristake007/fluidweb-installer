# Access Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

FluidWeb deține evaluarea politicilor; Role și Organization Manager furnizează politici/subiecți; Echivalentul Java independent al Morph Data aplică restricții fără să cunoască rolurile.

## Referință de implementare

Codul FluidWeb-old rămâne exclusiv referință istorică în legacy; nu este candidat la import. Vezi [PoC Java](../java-feasibility.md) pentru dovezi restrânse și limite.

## Criterii preliminare de acceptare

Respectă ROL/USR/TEAM, default deny, deny explicit, politici obligatorii, row/field. Aceeași semantică în citire, relații, agregare, scriere, bulk și export. Restricții atomice și revocare conform reviziei active. UI nu autorizează.

## Decizii deschise

Algebra restricțiilor, combinare row/field, revocare, audit și operații de sistem. ACC-001 DRAFT; nici codul istoric, nici PoC-ul nu sunt production-approved.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
