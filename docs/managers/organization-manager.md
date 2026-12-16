# Organization Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/organization-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Structura organizațională, echipele și relațiile organizaționale ale utilizatorilor.

## Responsabilități
Unități organizaționale și ierarhii, echipe și subechipe, apartenențe dinamice și istorice, subordonare ierarhică și funcțională, transferuri și istoricul organizațional.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Apartenență multiplă reflectată în autorizare.

## Decizii aprobate

### TEAM-001 — Unități organizaționale și echipe operaționale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Organization Manager gestionează două concepte distincte: Organizational Unit, reprezentând structura organizațională (departament, divizie, sucursală, birou), și Team, reprezentând grupurile operaționale permanente sau temporare (echipă de proiect, audit, comercială etc.).
- Echipele operaționale pot reuni utilizatori din mai multe unități organizaționale fără a modifica organigrama. Apartenența la o echipă nu implică automat subordonare ierarhică.
- Organization Manager deține relațiile organizaționale și apartenențele; Role Manager utilizează aceste relații prin contractele oficiale pentru autorizare, conform ROL-003 și ROL-006. Nu se introduc sisteme paralele de autorizare.
- Ambele concepte aparțin aceluiași Organization Manager; nu se introduce un manager separat pentru echipe. Regulile ierarhiei, apartenenței, responsabilităților manageriale și ciclului de viață se definitivează prin decizii distincte.

### TEAM-002 — Apartenența utilizatorilor și schimbarea unității organizaționale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Un utilizator poate avea maximum o unitate organizațională principală, multiple unități secundare și multiple echipe operaționale. Echipă implicită este opțională. Apartenența la o echipă sau unitate organizațională nu este obligatorie.
- Apartenențele pot fi permanente, temporare sau programate. Apartenența nu conferă implicit privilegii administrative; autorizarea este evaluată de Role Manager.
- Organization Manager permite schimbarea unității organizaționale a unui utilizator, inclusiv transferul între unități principale și modificarea apartenențelor secundare, prin operațiuni autorizate, fără recrearea identității utilizatorului.
- Schimbarea apartenenței trebuie reflectată în autorizare conform ROL-014. Nu se presupune transferul automat al înregistrărilor de business sau al responsabilităților operaționale ale utilizatorului.
- Efectele transferului asupra vechilor apartenențe, echipelor, responsabilităților, istoricului organizațional și programării transferului se definitivează separat.

### TEAM-003 — Transferul organizațional, analiza impactului și timeline-ul

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Transferul păstrează identitatea utilizatorului, rolurile directe, echipele operaționale implicit și înregistrările și taskurile atribuite. Unitatea principală anterioară poate fi eliminată sau păstrată ca secundară, la alegerea operatorului autorizat. Istoricul apartenențelor se păstrează.
- Transferurile pot fi imediate sau programate. Accesul dobândit prin apartenențe se reevaluează conform ROL-014. Impact Preview din Role Manager este reutilizat pentru identificarea drepturilor dobândite și pierdute.
- Organization Manager trebuie să ofere o reprezentare cronologică (timeline) a transferului și să permită planificarea tranziției în raport cu responsabilitățile și activitățile în derulare, inclusiv taskuri și proiecte. Transferul nu trebuie să întrerupă necontrolat activitățile existente.
- Informațiile privind responsabilitățile de business sunt furnizate de extensiile și managerii care le dețin, prin contracte oficiale. Organization Manager nu implementează preventiv entități Task, Project sau alte funcții specifice domeniilor de business și nu transferă automat înregistrările.
- Regulile exacte pentru activitățile deschise, predarea responsabilităților, eventualele apartenențe tranzitorii, condițiile blocante și intervenția excepțională necesită o decizie distinctă. Impactul și dependențele se revalidează înaintea aplicării unui transfer programat.

### TEAM-004 — Organizational Transfer Timeline și accesul tranzitoriu

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Timeline-ul transferului prezintă evoluția apartenențelor, rolurilor, permisiunilor și responsabilităților utilizatorului: situația anterioară, situația tranzitorie și situația finală, cu datele relevante și consecințele dobândirii sau pierderii accesului pe termen scurt.
- Se reutilizează Impact Preview și Effective Access Summary din Role Manager, inclusiv rolurile temporare și programate aprobate prin ROL-003. Organization Manager nu implementează un motor paralel de autorizare sau un motor general de workflow.
- Operatorul autorizat poate planifica păstrarea temporară și controlată a unor roluri și permisiuni, cu expirare explicită, prin contractele Role Manager și cu respectarea politicilor aplicabile. Transferul nu acordă automat privilegii suplimentare și nu relaxează interdicțiile existente.
- Activitățile deschise și responsabilitățile de business furnizate de extensii reprezintă informații suplimentare pentru analiza impactului, nu fundamentul timeline-ului. Existența unei activități deschise nu blochează automat transferul.
- Istoricul se păstrează; proiecțiile viitoare diferențiază accesul cert de accesul condiționat și se revalidează înaintea aplicării modificărilor programate. Detaliile de planificare, consistență și testare se definitivează înainte de implementare.

### TEAM-005 — Ierarhia și reorganizarea unităților organizaționale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Unitățile organizaționale formează o structură arborescentă: fiecare unitate are maximum un părinte și poate avea mai multe unități subordonate. Nu se impune o limită funcțională prestabilită de adâncime.
- Mutarea unei unități, inclusiv a întregii ramuri descendente, este permisă. Relațiile circulare sunt interzise. Reorganizarea necesită Impact Preview înainte de confirmare.
- Poziția în organigramă definește relații organizaționale, nu conferă implicit acces la unitățile subordonate. Role Manager evaluează permisiunile pe baza relațiilor și politicilor aprobate.
- FluidWeb este o platformă generică, independentă de domeniul de business. Auditurile sunt exemple de validare conceptuală a complexității autorizării, nu domeniul exclusiv al platformei. Aceleași mecanisme trebuie să poată susține extensii din alte domenii, inclusiv service-uri auto, fără logică specifică acestora în core.
- Validarea concurentă a ierarhiei, efectele reorganizării asupra relațiilor, permisiunilor și istoricului, precum și criteriile de verificare se definitivează înainte de implementare.

### TEAM-006 — Responsabilități manageriale și coordonare operațională

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Organization Manager diferențiază responsabilitățile Unit Manager și Deputy Unit Manager la nivelul unităților organizaționale, respectiv Team Leader și Deputy Team Leader la nivelul echipelor operaționale, precum și apartenența obișnuită (Member).
- Aceste responsabilități sunt relații organizaționale, nu tipuri suplimentare de cont și nici roluri RBAC predefinite. Nu acordă automat permisiuni; Role Manager le poate utiliza în evaluarea politicilor.
- Desemnarea înlocuitorilor poate fi temporară sau programată, inclusiv în perioade de absență. Modificările relațiilor relevante pentru autorizare se reflectă conform ROL-014.
- Numărul titularilor și înlocuitorilor, regulile de subordonare, limitele responsabilităților și criteriile de verificare se definitivează separat.

### TEAM-007 — Relații de subordonare matricială

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Un utilizator poate avea maximum un superior ierarhic direct și mai mulți superiori funcționali. Desemnarea unui superior nu este obligatorie; relațiile pot fi temporare.
- Subordonații direcți și indirecți sunt determinați din relațiile de subordonare. Relațiile circulare de subordonare sunt interzise.
- Relațiile sunt independente de apartenența la echipe și unități organizaționale. Superiorul direct nu se deduce automat din unitatea organizațională.
- Role Manager diferențiază relațiile ierarhice de cele funcționale în politicile de acces. Niciuna nu conferă implicit drepturi administrative sau acces la datele subordonaților.
- Contractele de traversare a relațiilor, valabilitatea temporală, validarea concurentă și criteriile de verificare se definitivează înainte de implementare.

### TEAM-008 — Catalogul dinamic de tipuri organizaționale și operaționale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Tipurile de unități organizaționale și tipurile de echipe sunt clasificări configurabile de organizație; completarea tipului este opțională.
- Sunt permise echipe permanente, temporare și interdisciplinare. Extensiile pot furniza tipuri prin contractele oficiale de metadata, fără a impune clasificări de business în core.
- Denumirile tipurilor nu conferă implicit comportamente, responsabilități sau permisiuni. Role Manager și extensiile pot utiliza clasificările declarate în propriile politici și reguli.
- Core-ul nu conține tipuri de business predefinite. Identificatorii stabili, localizarea, referințele și lifecycle-ul tipurilor furnizate de extensii se definitivează împreună cu Metadata Manager și Extension Manager.

### TEAM-009 — Ierarhia echipelor operaționale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Echipele operaționale pot forma ierarhii cu maximum o echipă părinte și multiple subechipe. Relațiile circulare sunt interzise.
- Apartenența la o subechipă nu implică automat apartenența la echipa părinte. Rolurile și permisiunile nu se moștenesc implicit între echipe.
- Subechipele pot avea coordonatori proprii. Mutarea subechipelor este permisă, cu Impact Preview înainte de confirmare.
- Role Manager poate utiliza explicit relațiile ierarhice dintre echipe în politicile de autorizare, prin contractele oficiale ale Organization Manager. Ierarhia operațională nu implică automat subordonare personală sau acces suplimentar.
- Validarea concurentă a relațiilor, efectele reorganizării, istoricul și criteriile de verificare se definitivează înainte de implementare.

### TEAM-010 — Ciclul de viață al echipelor și unităților organizaționale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Echipele și unitățile organizaționale au stările Draft (configurare fără efect operațional), Scheduled (activare programată), Active (disponibile pentru utilizare), Inactive (suspendate temporar) și Archived (retrase, păstrate pentru istoric).
- Dezactivarea și arhivarea necesită Impact Preview înainte de confirmare, cu identificarea utilizatorilor, unităților și subechipelor, rolurilor și permisiunilor, relațiilor de subordonare și responsabilităților de business afectate. Extensiile furnizează informațiile despre înregistrările și responsabilitățile pe care le dețin.
- Dezactivarea sau arhivarea nu șterge automat utilizatorii, apartenențele istorice, subechipele sau înregistrările de business. Efectele asupra accesului se reevaluează prin Role Manager conform ROL-014, fără relaxarea implicită a restricțiilor.
- Ștergerea definitivă prin operațiuni obișnuite este permisă numai pentru echipele și unitățile care nu au fost niciodată utilizate și nu au referințe active sau istorice.
- Tranzițiile de stare, efectele asupra unităților descendente, validarea dependențelor, reactivarea, concurența și criteriile de verificare se definitivează înainte de implementare.

### TEAM-011 — Administrarea delegată și limitele acordării privilegiilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Administrarea echipelor și unităților organizaționale poate fi delegată granular: adăugare/eliminare membri, creare subechipe, modificare informații, desemnare coordonatori, programare apartenențe, transferuri, reorganizare, dezactivare și arhivare, în limitele autorității acordate.
- Organization Manager reutilizează mecanismele de autorizare și delegare din Role Manager (ROL-012), fără un sistem paralel. Statutul de Team Leader sau Unit Manager nu acordă implicit drepturi administrative.
- Un coordonator delegat nu poate desemna un utilizator într-o funcție sau apartenență care îi conferă roluri ori privilegii pe care coordonatorul însuși nu le deține și nu este autorizat să le acorde. Limita este dată atât de accesul propriu, cât și de autoritatea explicit delegată, inclusiv domeniul și perioada de valabilitate.
- Verificarea obligatorie în backend include efectele indirecte ale apartenenței, relațiilor organizaționale, rolurilor moștenite și politicilor contextuale. Nu se permite extinderea propriilor privilegii prin administrarea echipelor. Operațiunile care depășesc autoritatea delegată sunt refuzate cu mesaje clare, fără divulgarea informațiilor protejate.
- Administratorii și System Administrator păstrează autoritatea distinctă aprobată în ROL-002 și User Manager. Impact Preview și regulile de actualizare dinamică a autorizării rămân aplicabile.
- Contractele tehnice de verificare a efectelor indirecte, inclusiv atribuirile programate și modificările concurente, se definitivează înainte de implementare.

### TEAM-012 — Echipele ca destinatari ai responsabilităților

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- În completarea USR-024, extensiile pot utiliza atribuiri de tip Individual (responsabilitate atribuită unui utilizator), Collective (responsabilitate comună atribuită unei echipe) și Distributed (responsabilități individuale pentru membrii echipei).
- Organization Manager furnizează referințele către echipe, membrii și coordonatorii acestora, prin contractele oficiale. Extensia responsabilă de activitatea de business gestionează înregistrările, atribuirea efectivă, preluarea, coordonarea și regulile de finalizare.
- Atribuirea colectivă poate fi gestionată de extensie prin preluarea de către un membru, coordonarea de către Team Leader sau contribuția mai multor membri. Nu se introduce o entitate Task sau un sistem de workflow de business în core.
- Atribuirile respectă autorizarea centralizată, inclusiv drepturile de atribuire, limitele de vizibilitate și delegarea aprobate în USR-024, ROL-005 și TEAM-011. Apartenența sau desemnarea ca destinatar nu ocolește politicile de acces.
- Semantica apartenenței la momentul atribuirii versus apartenența dinamică, efectele schimbării componenței echipei și contractele tehnice de integrare se definitivează separat.

### TEAM-013 — Apartenență dinamică și snapshot al componenței echipelor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Organization Manager furnizează două mecanisme distincte: Dynamic membership, care utilizează componența efectivă curentă a echipei, și Membership snapshot, care păstrează componența echipei la momentul relevant pentru o atribuire sau activitate.
- Extensiile aleg mecanismul adecvat contextului prin contractele oficiale. Apartenența dinamică este adecvată responsabilităților curente; snapshot-ul este adecvat trasabilității istorice și distribuirii responsabilităților individuale la un moment determinat.
- Modificarea componenței curente nu rescrie snapshot-urile istorice și nu transferă automat responsabilitățile individuale deja atribuite. Extensia responsabilă definește efectele de business ale schimbărilor.
- Prezența într-un snapshot istoric nu acordă automat acces curent la înregistrări. Role Manager evaluează autorizarea actuală conform ROL-014 și politicilor aplicabile.
- Reprezentarea temporală, consistența snapshot-urilor, referințele istorice, protecția datelor personale și criteriile de verificare se definitivează înainte de implementare.

### TEAM-014 — Atribuirea rolurilor prin unități și ramuri organizaționale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- În completarea ROL-003, rolurile pot fi atribuite prin unități organizaționale și ramuri organizaționale, pe lângă atribuirea directă și prin echipe.
- Atribuirile pot viza membrii principali, membrii principali și secundari, unitatea și descendenții săi sau utilizatorii cu responsabilități manageriale selectate.
- Aceste atribuiri utilizează Dynamic Membership. Schimbările organizaționale determină reevaluarea accesului conform ROL-014, cu respectarea atribuirilor temporare și a perioadelor tranzitorii aprobate în TEAM-004.
- Apartenența sau ierarhia nu acordă implicit roluri: administratorul trebuie să configureze explicit atribuirea, iar Role Manager evaluează politicile, interdicțiile și limitele de delegare aplicabile.
- Organization Manager furnizează relațiile organizaționale; Role Manager deține atribuirea rolurilor și evaluarea autorizării. Contractele tehnice și criteriile de verificare se definitivează înainte de implementare.

### TEAM-015 — Denumirea Organization Manager

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Managerul de structură organizațională și echipe se numește Organization Manager. Noua denumire reflectă responsabilitățile aprobate în TEAM-001–TEAM-014; nu se adaugă un manager nou.
- Contractele, responsabilitățile și identificatorii TEAM-001–TEAM-014 rămân valabili. Referințele documentației și numele fișierului sunt actualizate consecvent.
- Contractele de muncă, salariile, concediile și evaluările profesionale rămân în extensiile de business, nu în acest manager.

### TEAM-016 — Organigrama interactivă

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Organization Manager oferă din prima versiune trei perspective vizuale distincte: Organizational Structure (unități organizaționale și ierarhia lor), Reporting Lines (superiori ierarhici și funcționali) și Operational Teams (echipe, subechipe, coordonatori și membri).
- Interfața permite navigarea prin structură, căutarea utilizatorilor, extinderea și restrângerea ramurilor și consultarea apartenențelor și responsabilităților manageriale, în limitele autorizării.
- Prima versiune include organigrama interactivă pentru consultare și formulare dedicate modificărilor; un editor grafic complex cu drag-and-drop nu face parte din scopul inițial.
- Modificările respectă contractele Organization Manager, autorizarea centralizată, validările și Impact Preview deja aprobate. Prezentarea interfeței se coordonează cu Layout Manager, iar mesajele și denumirile sunt localizabile.
- Designul concret, reprezentarea relațiilor matriciale, scalarea pentru organizații mari și criteriile de verificare se definitivează înainte de implementare.

### TEAM-017 — Istoricul organizațional și organigrama temporală

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Se păstrează istoricul apartenențelor, transferurilor, relațiilor de subordonare, coordonatorilor și înlocuitorilor, reorganizărilor, denumirilor și stărilor unităților și echipelor.
- Interfața de consultare istorică reutilizează organigrama interactivă din TEAM-016, conectată la un slider temporal cu puncte de snapshot la modificările efective ale structurii. Deplasarea sliderului actualizează reprezentarea vizuală la starea organizațională corespunzătoare, nu doar statisticile sau totalurile.
- Snapshot-ul reprezintă starea logică la un moment determinat; nu se impune stocarea fizică a unei copii integrale a organigramei la fiecare modificare. Strategia de persistență și reconstrucție se stabilește înainte de implementare.
- Istoricul este disponibil pentru consultare autorizată, fără restaurarea automată integrală a unei organigrame anterioare în prima versiune. Consultarea istorică nu modifică apartenențele sau permisiunile curente și nu acordă acces la date protejate.
- Granularitatea temporală, diferențierea momentului înregistrării de momentul intrării în vigoare, tratarea modificărilor simultane, retenția datelor personale și performanța se definitivează prin contracte și teste.

### TEAM-018 — Extensibilitatea prin metadata

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Entitățile fundamentale Organization Manager, inclusiv Organizational Unit, Team și Membership, sunt extensibile prin Metadata Manager și Entity Manager. Extensiile pot adăuga câmpuri, relații, operațiuni și contribuții UI prin contractele oficiale, fără modificarea codului core.
- Extensibilitatea metadata-driven reprezintă un principiu general al FluidWeb, nu o facilitate limitată la Organization Manager. Definițiile platformei trebuie să permită contribuții și personalizări controlate ale extensiilor.
- Câmpurile fundamentale, regulile obligatorii de integritate, autorizarea, protecția credențialelor și responsabilitatea managerilor asupra datelor rămân protejate conform deciziilor existente. Metadata nu constituie o autorizare implicită pentru ocolirea acestor reguli.
- Formatul, compunerea contribuțiilor, limitele personalizării, conflictele și lifecycle-ul se definitivează împreună cu Metadata Manager, Entity Manager și Extension Manager.

## Decizii deschise
Ierarhii, delegare, echipă implicită.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.
