# Translation Manager

**Stare:** DRAFT — necesită discuție și aprobare înainte de implementare.

## Scop

Gestionarea limbilor, traducerilor și localizării.

## Responsabilități și date deținute

Cataloge de traduceri, namespace-uri, fallback și contribuții ale extensiilor.

## Contracte și colaboratori propuși

Metadata Manager și Settings Manager; consumatori backend și frontend.

## Limite

Nu duplică definițiile semantice sau traduce valori de business arbitrare.

## Criterii preliminare de acceptare

Traduceri livrate de extensie disponibile la activare și eliminate din modelul activ la dezactivare; fallback determinist.

## Decizii deschise

Formatul cataloagelor, override-uri administrative, locale și versiuni.

## De completat înainte de implementare

- Cazuri de utilizare și operațiuni publice; erori și stări.
- Model de date și contracte de integrare, compatibilitate și migrare.
- Reguli de acces, concurență, tranzacții și comportament la eșec, unde se aplică.
- Interfață administrativă și criterii de testare unitare, integrare și end-to-end.
- Dependențe aprobate și responsabilități care aparțin altor manageri.

Nu există încă aprobare pentru alegerea structurii claselor, tabelelor sau API-urilor.
