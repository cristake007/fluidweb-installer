# Job Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/job-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Sarcini programate și asincrone.

## Responsabilități
Programări, execuții, stări și erori.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Joburile extensiei nu mai pornesc după dezactivare.

## Constrângeri din contractele aprobate

- Conform [USR-019](user-manager.md), schimbarea fusului orar individual nu reprogramează implicit taskurile existente și nu modifică momentele absolute sau duratele măsurate.
- La proiectarea Job Manager se vor distinge explicit taskurile cu durată, execuțiile la un moment absolut și programările raportate la ora locală. Propunere de evaluat: momente absolute în UTC, fus IANA explicit pentru programări locale/recurente, reguli documentate pentru tranzițiile orei de vară. Semantica exactă și posibilitatea urmăririi preferinței individuale numai la cererea explicită rămân de aprobat.

## Decizii deschise
Scheduler, locking, retry, anulare, identitate.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.

## Dovadă PoC

Execuția callbackurilor și retragerea lor la dezactivare au fost probate. Alegerea schedulerului de producție, execuția gestionată de runtime, persistența și garanțiile de execuție rămân deschise; executorul PoC nu este baseline Production. Vezi [raportul PoC](../java-feasibility.md).
