# Theme Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/theme-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Aspectul interfeței.

## Responsabilități
Tokenuri, teme, branding și integrare NG-ZORRO.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Aspect uniform pentru shell și extensii.

## Decizii deschise
Dark/light, accesibilitate, compatibilitate CSS.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.

## Frontend nou

Folosește tokenuri de design și mecanismele oficiale NG-ZORRO pentru light/dark. SCSS pentru stiluri comune. Fără Tailwind, Spartan, bibliotecă UI paralelă sau override-uri CSS locale pentru a masca inconsistențe. Testează aceleași componente în ambele teme.
