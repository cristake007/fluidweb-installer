# Job Manager

**Stare:** DRAFT — necesită discuție și aprobare înainte de implementare.

## Scop

Gestionarea joburilor programate și execuțiilor asincrone.

## Responsabilități și date deținute

Definiții, programări, stări, execuții și controlul ciclului de viață.

## Contracte și colaboratori propuși

Extension, Event, Settings și Role Manager.

## Limite

Nu include automatizări de business; nu introduce un motor de workflow complet în core.

## Criterii preliminare de acceptare

Joburile unei extensii se înregistrează la activare și nu mai pornesc după dezactivare; erorile sunt vizibile.

## Decizii deschise

Scheduler, persistență, retry, locking, concurență, anulare și context de autorizare.

## De completat înainte de implementare

- Cazuri de utilizare și operațiuni publice; erori și stări.
- Model de date și contracte de integrare, compatibilitate și migrare.
- Reguli de acces, concurență, tranzacții și comportament la eșec, unde se aplică.
- Interfață administrativă și criterii de testare unitare, integrare și end-to-end.
- Dependențe aprobate și responsabilități care aparțin altor manageri.

Nu există încă aprobare pentru alegerea structurii claselor, tabelelor sau API-urilor.
