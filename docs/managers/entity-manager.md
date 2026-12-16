# Entity Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/entity-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Entități, câmpuri, relații și operațiuni generice.

## Responsabilități
Validare, model semantic și materializarea controlată a datelor.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Entități și câmpuri dinamice, relații și CRUD autorizat.

## Decizii deschise
Contractul tipurilor, materializarea tabelelor/coloanelor fizice, tranzacții și integritate. JSONB rămâne pentru metadata, nu model generic de business.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.

## Granița cu engines

Entity Manager este serviciul administrativ pentru entități, câmpuri și relații. Nu execută DDL și nu dublează persistența: consumă Model/Schema/Record Engine prin contracte controlate. Datele de business folosesc coloane și tabele fizice, nu JSONB generic pentru câmpuri arbitrare. Starea actuală: proiect nou fără implementare Entity Manager. PoC-ul extern a demonstrat entități/câmpuri runtime și relații fizice; implementarea generică Java și contractele trebuie validate în FluidWeb.
