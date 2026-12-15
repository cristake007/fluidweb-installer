# Model Engine

**Stare: DRAFT — contract țintă, nu dovadă de implementare.**

Morph ORM-001 DRAFT. Compune modelul relațional din contribuții independente; identități stabile, proprietate, dependențe și conflicte deterministe. Nu deține metadata de UI.

## Cod existent de evaluat (app/src/)

Platform/Metadata/ResolvedMetadataBuilder.php, ResolvedMetadataModel.php, MetadataMergeEngine.php, MetadataIdentityPolicyRegistry.php, ResolvedMetadataValidator.php.

## Criterii preliminare de acceptare

Două extensii pot contribui câmpuri/relații; ordinea de descoperire nu schimbă rezultatul; conflictele sunt explicite; revizia invalidă nu devine activă. Un singur model semantic cu Metadata Manager.

## Decizii deschise

Forma modelului, proveniența granulară, dependențe, compatibilitate, revizii active.

Nu începe implementarea înainte de aprobarea contractului; vezi [catalogul engines](../core-engines.md) și [planul](../migration-plan.md).
