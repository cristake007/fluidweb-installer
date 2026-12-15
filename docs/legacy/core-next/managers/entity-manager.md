# Entity Manager

**Stare:** DRAFT — necesită discuție și aprobare înainte de implementare.

## Scop

Gestionarea entităților, câmpurilor, relațiilor și operațiunilor generice asupra înregistrărilor.

## Responsabilități și date deținute

Contractele entităților și relațiilor, validarea tipurilor, materializarea controlată a modelului și operațiunile generice.

## Contracte și colaboratori propuși

Metadata Manager, Role Manager, Event Manager; infrastructura de persistență.

## Limite

Nu conține entități precum Company, Contact, Certificate sau Employee; nu decide singur autorizarea.

## Criterii preliminare de acceptare

Creare și extindere de entități la runtime; validare, persistență, relații, filtrare și acces autorizat.

## Decizii deschise

Tabele fizice vs JSONB vs hibrid; migrări; integritate referențială; tranzacții și concurență.

## De completat înainte de implementare

- Cazuri de utilizare și operațiuni publice; erori și stări.
- Model de date și contracte de integrare, compatibilitate și migrare.
- Reguli de acces, concurență, tranzacții și comportament la eșec, unde se aplică.
- Interfață administrativă și criterii de testare unitare, integrare și end-to-end.
- Dependențe aprobate și responsabilități care aparțin altor manageri.

Nu există încă aprobare pentru alegerea structurii claselor, tabelelor sau API-urilor.
