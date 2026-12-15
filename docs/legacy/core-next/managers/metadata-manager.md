# Metadata Manager

**Stare:** DRAFT — necesită discuție și aprobare înainte de implementare.

## Scop

Compunerea, validarea și publicarea definițiilor declarative ale platformei.

## Responsabilități și date deținute

Definiții de bază, contribuții ale extensiilor, configurări administrative, versiuni ale modelului rezolvat.

## Contracte și colaboratori propuși

Extension Manager pentru proveniență; consumatori: Entity, Layout, Role, Translation și Theme Manager.

## Limite

Nu execută CRUD de business; nu interpretează vizual formularele; nu introduce modele semantice paralele.

## Criterii preliminare de acceptare

Contribuțiile se adaugă și dispar determinist; conflictele sunt respinse; configurațiile supraviețuiesc reactivării.

## Decizii deschise

Formatul metadata, ordinea de precedență, reconcilierea modificărilor, invalidarea cache-ului.

## De completat înainte de implementare

- Cazuri de utilizare și operațiuni publice; erori și stări.
- Model de date și contracte de integrare, compatibilitate și migrare.
- Reguli de acces, concurență, tranzacții și comportament la eșec, unde se aplică.
- Interfață administrativă și criterii de testare unitare, integrare și end-to-end.
- Dependențe aprobate și responsabilități care aparțin altor manageri.

Nu există încă aprobare pentru alegerea structurii claselor, tabelelor sau API-urilor.
