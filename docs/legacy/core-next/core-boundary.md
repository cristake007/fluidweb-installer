# Principii și limite ale core-ului

**Stare:** principii de bază convenite; detaliile tehnice sunt deschise.

1. Core-ul este o platformă metadata-driven, nu un CRM/ERP cu module de business obligatorii.
2. Core-ul funcționează fără nicio extensie de business. Extensiile depind de contractele publice ale core-ului, niciodată invers.
3. Extensiile pot fi construite independent, instalate, activate, actualizate și dezactivate la runtime fără restart al core-ului sau rebuild al shell-ului Angular. Dezactivarea și dezinstalarea au politici de date explicite; PoC-ul a demonstrat păstrarea datelor, nu o politică universală de retenție.
4. Extensiile își declară metadata, traducerile, permisiunile, relațiile, migrările și contribuțiile UI. Dependențele sunt explicite și versionate.
5. Autorizarea este o responsabilitate backend. Identitatea apelantului trebuie păstrată la accesarea serviciilor altor extensii.
6. Metadata rezolvată este sursa semantică unică pentru consumatorii generici. UI nu redefinește modelul de date.
7. UI folosește Angular și NG-ZORRO; extensiile respectă convențiile vizuale comune.
8. Nu reutilizăm automat codul PoC sau codul Symfony. Experimentele sunt dovezi de fezabilitate, nu implementarea de producție.
9. Extensiile executate în același JVM sunt de încredere; PF4J nu reprezintă un sandbox. Modelul de securitate al distribuției trebuie decis.
10. O singură instanță de development este obiectivul normal; testele izolate rămân permise când izolarea datelor este necesară.

## În afara core-ului

CRM, certificări, audituri ISO, HR, cursuri, calendar de business, facturare, DMS, raportare specializată și asistent AI sunt extensii opționale. Nu sunt definite entități de business obligatorii în core.

Trasabilitatea tehnică a autentificării, permisiunilor și ciclului extensiilor nu este managementul auditurilor ISO. Necesitatea și granulația jurnalizării tehnice se documentează în contractele managerilor relevanți; nu aprobăm implicit un Audit Manager separat.

## Regula de includere

O responsabilitate aparține core-ului numai dacă este infrastructură generică necesară platformei ori extensiilor, fără să presupună un domeniu de business. În caz contrar, rămâne opțională. Nu adăugăm manageri preventiv pentru funcționalități viitoare.
