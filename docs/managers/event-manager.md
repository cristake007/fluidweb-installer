# Event Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea PHP trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/event-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile legate de fostul stack Java sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Evenimente interne.

## Responsabilități
Publicare, abonamente și ciclul handlerelor.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Abonamente retrase la dezactivare; core independent de business.

## Decizii deschise
Sincron/asincron, outbox, retry, idempotency.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.
