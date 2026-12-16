# FluidWeb — documentația core-ului

**Stare:** proiect nou, pornit de la zero, 2026-12-16. Repository-ul conține documentația și installerul incremental; aplicația nu este încă inițializată. Nu migrăm codul, schema sau installerul din FluidWeb-old. Păstrăm deciziile funcționale aprobate; Java + Open Liberty + Felix + jOOQ sunt selectate după PoC; realizarea lor în FluidWeb trebuie demonstrată. Installerul include etapa backend Java minimală; validarea reală și lifecycle-ul complet rămân deschise.

## Documentație activă

- [Limitele core-ului](core-boundary.md)
- [Stack tehnologic](technology-baseline.md)
- [Decizia Java și dovezile PoC](java-feasibility.md)
- [Runtime și distribuție — decizii acceptate](runtime-distribution.md)
- [Structura repository-ului](repository-structure.md)
- [Installer, medii și deployment](installation.md)
- [Planul fundației — Etapa 0](foundation-plan.md)
- [Catalogul managerilor](core-managers.md)
- [Catalogul engines](core-engines.md)
- [Decizii deschise](open-decisions.md)
- [Procesul de documentare](documentation-process.md)
- [Engineering harness](engineering-harness.md)
- [Fluxul de dezvoltare](development-execution.md)

[Istoric](legacy/README.md): referință, nu specificație activă. Planul anterior de migrare este supersedat. Deciziile funcționale din [springbot-test](https://github.com/cristake007/springbot-test/tree/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs) sunt preluate cu sursa fixată; detaliile istorice Spring Boot/PF4J/JPA nu sunt automat contracte pentru Java/Open Liberty/Felix/jOOQ. Deciziile ACCEPTED rămân normative în limitele lor, nu dovezi de implementare. Contractele DRAFT și detaliile tehnice neaprobate trebuie discutate înainte de codul dependent.
