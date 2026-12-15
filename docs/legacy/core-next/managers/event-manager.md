# Event Manager

**Stare:** DRAFT — necesită discuție și aprobare înainte de implementare.

## Scop

Publicarea și distribuirea evenimentelor platformei și extensiilor.

## Responsabilități și date deținute

Contractele de evenimente, abonamente și ciclul de viață al handlerelor.

## Contracte și colaboratori propuși

Extension Manager, Entity Manager, Job Manager; SDK.

## Limite

Nu conține reguli de business; nu presupune că un eveniment este autorizat doar fiindcă a fost publicat.

## Criterii preliminare de acceptare

O extensie se poate abona fără dependență inversă din core; abonamentele sunt retrase la dezactivare.

## Decizii deschise

Sincron vs asincron, outbox, ordonare, retry, idempotency și identitate.

## De completat înainte de implementare

- Cazuri de utilizare și operațiuni publice; erori și stări.
- Model de date și contracte de integrare, compatibilitate și migrare.
- Reguli de acces, concurență, tranzacții și comportament la eșec, unde se aplică.
- Interfață administrativă și criterii de testare unitare, integrare și end-to-end.
- Dependențe aprobate și responsabilități care aparțin altor manageri.

Nu există încă aprobare pentru alegerea structurii claselor, tabelelor sau API-urilor.
