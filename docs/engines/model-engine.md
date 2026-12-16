# Model Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

ORM-001 DRAFT al echivalentului Java independent al Morph Data. Compune modelul relațional din contribuții independente; identități stabile, proprietate, dependențe și conflicte deterministe. Nu deține metadata de UI.

## Referință de implementare

Codul FluidWeb-old rămâne exclusiv referință istorică în legacy; nu este candidat la import. Vezi [PoC Java](../java-feasibility.md) pentru dovezi restrânse și limite.

## Criterii preliminare de acceptare

Două extensii pot contribui câmpuri/relații; ordinea de descoperire nu schimbă rezultatul; conflictele sunt explicite; revizia invalidă nu devine activă. Un singur model semantic cu Metadata Manager.

## Decizii deschise

Forma modelului, proveniența granulară, dependențe, compatibilitate, revizii active.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
