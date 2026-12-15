# Layout Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea PHP trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/layout-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile legate de fostul stack Java sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Liste, formulare și panouri.

## Responsabilități
Definiții de layout și contribuții UI/navigare bazate pe metadata.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Layout dinamic, câmpuri autorizate, contribuții ale extensiilor.

## Decizii deschise
Format layout, registry de componente, runtime frontend.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.

## Frontend nou

Angular + NG-ZORRO + SCSS. Layout Manager publică metadata de prezentare, consumată de renderere generice (list/detail/edit); nu introduce HTML Twig, CSS arbitrar din metadata sau componente duplicate pentru fiecare entitate. Component Registry are chei stabile. Încărcarea componentelor compilate furnizate ulterior de extensii este un PoC separat.
