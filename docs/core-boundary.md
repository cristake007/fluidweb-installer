# Limitele core-ului

Core-ul este metadata-driven și funcționează fără extensii de business. Extensiile depind de core, niciodată invers. Instalarea, activarea, dezactivarea, actualizarea și dezinstalarea extensiilor trebuie să funcționeze fără restart JVM/server/core, redeploy/rebuild WAR sau rebuild shell Angular. Extensiile își declară metadata, traducerile, permisiunile, migrările și contribuțiile UI. Autorizarea este centralizată în backend, inclusiv între extensii. Codul extensiilor executat în același proces JVM este de încredere; contractele nu constituie un sandbox.

CRM, certificări, audituri ISO, HR, cursuri, calendar de business, facturare, DMS, rapoarte specializate și AI sunt opționale. Jurnalizarea tehnică nu implică un Audit Manager separat. Nu adăugăm manageri preventiv. O singură instanță de development este obiectivul normal; izolarea testelor este permisă când necesară.

## Proprietatea datelor și contractele dintre manageri

Principiu aprobat prin [USR-030](managers/user-manager.md): fiecare manager deține regulile și datele pentru responsabilitatea sa. Ceilalți manageri și extensiile efectuează modificările prin contractele oficiale ale managerului responsabil, fără acces direct de scriere care ocolește autorizarea, validarea, integritatea sau jurnalizarea obligatorie. Dependențele și tranzacțiile între manageri se proiectează explicit, fără dependențe circulare obligatorii la pornire. Această separare este logică și nu impune microservicii sau baze de date distincte. Codul extensiilor executat în procesul JVM nu beneficiază de izolare de securitate implicită.

## Viziunea FluidWeb

FluidWeb este o platformă modulară, compozabilă și independentă de domeniul de activitate, nu o aplicație de business predefinită. Organizațiile compun soluția necesară din extensii reutilizabile sau extensii personalizate pentru o anumită companie. Core-ul furnizează mecanismele și contractele comune, fără să impună un model de business, un set de roluri predefinite sau instalarea unor extensii de business.

Auditurile și certificările sunt scenarii de validare conceptuală pentru complexitatea autorizării, nu destinația exclusivă a platformei. Aceleași contracte trebuie să poată susține domenii diferite, precum service-uri auto, CRM sau aplicații interne personalizate, fără modificarea core-ului pentru fiecare client. Extensiile personalizate respectă aceleași contracte de compatibilitate, securitate și lifecycle ca extensiile reutilizabile. Această viziune a fost precizată de product owner la 2026-12-15; nu implică aprobarea unui marketplace, a unui generator no-code sau a altor funcționalități suplimentare.

## Disciplina dezvoltării extensiilor

Principiu confirmat de product owner la 2026-12-15 prin [META-008](managers/metadata-manager.md): FluidWeb permite compunerea liberă a funcționalităților, nu implementarea arbitrară a extensiilor. Extensiile reutilizabile și cele personalizate respectă aceeași structură oficială, convenții, contracte de integrare și verificări obligatorii. Defectele pachetelor se remediază în development; administratorul instanței nu este responsabil de reconcilierea manuală a definițiilor incompatibile. SDK-ul și procesul de build trebuie să faciliteze și să impună verificările aplicabile, iar platforma verifică din nou compatibilitatea la instalare. Structura tehnică exactă rămâne de aprobat; principiul nu implică izolare de securitate a codului executat în același proces JVM.

## Manageri și engines

Managerii dețin responsabilități funcționale; [engines](core-engines.md) execută mecanismele tehnice partajate. Echivalentul Java al Morph Data rămâne independent; biblioteca PHP nu se integrează în backend. Nu confundăm metadata întregii platforme cu modelul relațional. O singură sursă semantică; core nu depinde de extensii.
