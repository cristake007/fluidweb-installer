# FluidWeb — documentația core-ului

**Stare:** tranziție arhitecturală, 2026-12-15. Reutilizăm backendul Symfony existent; construim Angular + NG-ZORRO de la zero. Morph Data rămâne proiectul independent pentru persistență dinamică peste Doctrine DBAL. Nu există aprobare de producție.

- [Limitele core-ului](core-boundary.md)
- [Stack tehnologic](technology-baseline.md)
- [Instalare și medii](installation.md)
- [Catalogul managerilor](core-managers.md)
- [Catalogul engines](core-engines.md)
- [Decizii deschise](open-decisions.md)
- [Procesul de documentare](documentation-process.md)
- [Plan de migrare și predare către agent](migration-plan.md)
- [Roadmap](../ROADMAP.md), [AGENTS](../AGENTS.md), [harness](engineering-harness.md), [workflow](development-execution.md)

[Istoric](legacy/README.md): referință, nu specificație activă. Deciziile funcționale din [springbot-test](https://github.com/cristake007/springbot-test/tree/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs) sunt preluate cu sursa fixată; detaliile Java necesită revizie tehnică. Nicio specificație nouă nu demonstrează implementarea sa.
