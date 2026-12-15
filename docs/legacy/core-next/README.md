# FluidWeb — noua arhitectură Core

**Stare:** documentare înainte de implementare · 2026-12-14.

Acest director descrie noua direcție Spring Boot / Angular a FluidWeb. Documentele existente din `docs/`, implementarea Symfony și regulile aferente rămân intacte ca referințe ale generației anterioare. Nu presupunem că ele sunt automat aplicabile noului core. Conflictele se rezolvă explicit înainte de implementare.

## Documente

- [Principii și limite ale core-ului](core-boundary.md)
- [Stack tehnologic și dovezi](technology-baseline.md)
- [Catalogul managerilor](core-managers.md)
- [Registrul deciziilor deschise](open-decisions.md)
- [Procesul de documentare și aprobare](documentation-process.md)

Fiecare manager are un document separat în [managers/](managers/). Aceste fișiere sunt contracte inițiale de discuție, nu specificații finale de implementare. Nu se introduc entități sau extensii de business în această etapă.

Convenție: toate componentele fundamentale sunt denumite **Manager**. Termenul nu impune o singură clasă Java sau un singur serviciu Spring; reprezintă o responsabilitate arhitecturală. Mecanismele interne de execuție pot avea alte nume, fără a crea manageri suplimentari implicit.
