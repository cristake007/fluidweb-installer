# Extension Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/extension-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Instalare, activare, dezactivare, actualizare, dezinstalare și dependențe.

## Responsabilități
Registru, manifest, versiuni, compatibilitate și istoric tehnic.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Instalare independentă fără restart; recuperare la eșec; dependențe validate.

## Cerințe aprobate din contractele altor manageri

- [ROL-016](role-manager.md): Extension Manager prezintă la instalare și ulterior rezultatele validării, inclusiv conflictele de autorizare, motivele și remedierea necesară. O extensie instalată poate rămâne neutilizabilă; conflictele blocante împiedică activarea până la remediere și revalidare. Avertizările neblocante sunt diferențiate explicit. Administratorul trebuie să poată accesa funcționalitatea de remediere a managerului responsabil. Stările exacte, contractul diagnosticelor, compatibilitatea, actualizarea și rollback-ul se definitivează la proiectarea Extension Manager.

- [ROL-016-A](role-manager.md): Deactivate, Uninstall și Purge sunt operațiuni distincte. Uninstall păstrează datele și configurațiile necesare reinstalării; Purge elimină definitiv doar datele/configurațiile eligibile, după analiză de impact, remedierea dependențelor și confirmare explicită, fără ștergerea utilizatorilor sau istoricului protejat. Implicațiile complete și contractele de rollback, retenție și dependențe se verifică prin teste pe baza stabilă de development.

- [META-008](metadata-manager.md): extensiile respectă o structură și contracte oficiale obligatorii; verificările de development/build și cele de instalare/actualizare utilizează aceleași reguli de validare. Un pachet cu erori blocante de metadata este respins înaintea aplicării modificărilor, fără afectarea stării funcționale precedente. Administratorul primește cauza respingerii, iar defectele pachetului sunt remediate de dezvoltator, nu printr-un editor de conflicte sau o suprascriere forțată. Cerința ROL-016 pentru extensii deja instalate valid și ulterior indisponibile rămâne distinctă. Convențiile, SDK-ul și contractul exact de instalare se aprobă în acest manager.

## Decizii deschise
Semnare, migrări, rollback, cereri în curs, SDK.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.

## Validare înainte de implementare

Open Liberty găzduiește un WAR stabil cu Apache Felix/OSGi integrat. Extensiile furnizează bundle-uri JAR și metadata JSON, active Angular independente și contracte SDK versionate. Registrul persistent și metadata activă sunt autoritative; restaurarea reconstruiește serviciile din artefactele comise. [PoC Java și frontend](../java-feasibility.md) a demonstrat install/enable/disable/upgrade/uninstall fără restart/redeploy/rebuild al core-ului, dependențe/SDK, retenție, rollback restrâns și încărcare independentă Angular. Nu reprezintă Extension Manager complet. În FluidWeb se validează integrarea reală a registrului cu metadata, schema, acces, active frontend, cereri în curs și resurse. Semnarea, rezoluția completă a dependențelor, migrările arbitrare și activarea atomică rămân contracte de definit. Purge rămâne distinct de Uninstall. OSGi nu este sandbox.
