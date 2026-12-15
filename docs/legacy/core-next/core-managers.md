# Catalogul componentelor Core

**Stare:** catalog de lucru; responsabilitățile sunt puncte de pornire pentru aprobare individuală.

| Componentă | Responsabilitate |
|---|---|
| [Extension Manager](managers/extension-manager.md) | Instalarea, activarea, dezactivarea, actualizarea și dezinstalarea extensiilor; dependențe și compatibilitate. |
| [Metadata Manager](managers/metadata-manager.md) | Compunerea, validarea și publicarea definițiilor declarative ale platformei. |
| [Entity Manager](managers/entity-manager.md) | Gestionarea entităților, câmpurilor, relațiilor și operațiunilor generice asupra înregistrărilor. |
| [Layout Manager](managers/layout-manager.md) | Definirea și rezolvarea layouturilor, listelor, formularelor și panourilor generice. |
| [User Manager](managers/user-manager.md) | Gestionarea identităților, conturilor și autentificării. |
| [Role Manager](managers/role-manager.md) | Gestionarea rolurilor și aplicarea centralizată a politicilor de acces. |
| [Team Manager](managers/team-manager.md) | Gestionarea echipelor și a apartenenței utilizatorilor. |
| [Translation Manager](managers/translation-manager.md) | Gestionarea limbilor, traducerilor și localizării. |
| [Settings Manager](managers/settings-manager.md) | Gestionarea configurărilor globale, per utilizator și per extensie, acolo unde sunt necesare. |
| [Theme Manager](managers/theme-manager.md) | Gestionarea temelor, tokenurilor vizuale și preferințelor de aspect. |
| [Event Manager](managers/event-manager.md) | Publicarea și distribuirea evenimentelor platformei și extensiilor. |
| [Job Manager](managers/job-manager.md) | Gestionarea joburilor programate și execuțiilor asincrone. |
| [File Manager](managers/file-manager.md) | Gestionarea fișierelor și atașamentelor ca serviciu generic. |

Event Engine devine **Event Manager**; Job Engine devine **Job Manager**. Celelalte denumiri rămân. Toate folosesc aceeași convenție.

Managerii sunt limite logice, nu o decizie de microservicii, module Maven sau clase. Colaboratorii din fișele individuale descriu consumul de contracte, nu importuri directe obligatorii și nu un graf de dependențe final. Graful se decide după definirea contractelor. Nu se impune o structură de cod în faza de documentare.
