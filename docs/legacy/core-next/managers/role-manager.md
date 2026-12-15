# Role Manager

**Stare:** DRAFT — necesită discuție și aprobare înainte de implementare.

## Scop

Gestionarea rolurilor și aplicarea centralizată a politicilor de acces.

## Responsabilități și date deținute

Roluri, asocieri, permisiuni de entitate, operațiune, înregistrare și câmp; reguli de combinare și decizii ACL.

## Contracte și colaboratori propuși

User, Team, Metadata și Entity Manager; SDK public pentru extensii.

## Limite

Nu se bazează pe ascunderea butoanelor; nu oferă implicit acces la date prin servicii inter-extensii.

## Criterii preliminare de acceptare

Default deny; acces own/team/all, permisiuni de câmp, revocare și propagarea identității între extensii.

## Decizii deschise

Semantica exactă a refuzurilor, sharing, ierarhii, politici contextuale, filtrare eficientă și audit tehnic.

## De completat înainte de implementare

- Cazuri de utilizare și operațiuni publice; erori și stări.
- Model de date și contracte de integrare, compatibilitate și migrare.
- Reguli de acces, concurență, tranzacții și comportament la eșec, unde se aplică.
- Interfață administrativă și criterii de testare unitare, integrare și end-to-end.
- Dependențe aprobate și responsabilități care aparțin altor manageri.

Nu există încă aprobare pentru alegerea structurii claselor, tabelelor sau API-urilor.
