# Role Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/role-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Roluri și permisiuni.

## Responsabilități
Politici centralizate pentru entități, operațiuni, înregistrări și câmpuri.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Default deny, own/team/all, revocare, autorizare între extensii.

## Decizii aprobate

### ROL-001 — Modelul hibrid de autorizare

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager reprezintă motorul centralizat de autorizare al core-ului, bazat pe politici și pe un model hibrid RBAC (roluri), ABAC (atribute și condiții), ReBAC (relații) și SoD (separarea responsabilităților incompatibile).
- Evaluarea accesului ține cont de identitate, resursă, operațiune și context. Permisiunile pot viza funcționalități, operațiuni, înregistrări și câmpuri, cu restricții contextuale, relaționale și de separare a responsabilităților.
- Core-ul oferă mecanisme generice. Extensiile declară propriile permisiuni, atribute, relații și politici prin contractele oficiale; regulile specifice auditurilor sau altor domenii nu devin logică de business în core.
- Autorizarea se aplică centralizat în backend, inclusiv între extensii, conform limitelor core-ului și contractelor User Manager. Interfața reflectă deciziile backend, fără să le înlocuiască.
- Combinarea politicilor, prioritatea permisiunilor și interdicțiilor, relația cu privilegiile Administrator, sursele de atribute și relații, evaluarea la nivel de liste și înregistrări, administrarea politicilor și criteriile tehnice de verificare necesită decizii distincte.

### ROL-002 — Prioritatea politicilor și Administrative Override

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Pentru Regular User, politicile aplicabile au efect Allow, Deny sau Not specified; Deny prevalează asupra Allow, iar lipsa unei permisiuni aplicabile conduce la refuz (Default deny). API User utilizează autorizarea explicită, fără privilegiile identităților administrative.
- Administrator beneficiază de acces administrativ complet independent de roluri și echipe, conform USR-014, dar respectă restricțiile funcționale obligatorii, inclusiv separarea responsabilităților (SoD).
- System Administrator, identitatea tehnică protejată din USR-027-R1 și USR-028, are autoritatea de a depăși restricțiile funcționale și de flux prin Administrative Override, inclusiv SoD, pentru remedierea manuală a situațiilor neprevăzute până la corectarea logicii aplicației. Nu este necesară modificarea directă a bazei de date.
- Administrative Override este un mecanism generic disponibil entităților și extensiilor, distinct de operațiunile normale, executat prin contractele managerilor responsabili. Motivul este obligatoriu; se jurnalizează intervenția și valorile relevante anterioare/noi, cu protejarea datelor sensibile, și se cere reconfirmarea identității pentru operațiuni sensibile.
- Override-ul nu elimină integritatea tehnică, protecția credențialelor, protecția contului System Administrator sau caracterul protejat al auditului. Nu permite citirea parolelor/cheilor existente în clar ori ștergerea urmelor propriei intervenții.
- Contractele tehnice de remediere, efectele asupra datelor dependente și fluxurilor, verificarea identității și jurnalizarea obligatorie se definitivează înainte de implementare. Un override funcțional nu înseamnă acces arbitrar de scriere în baza de date sau executarea de cod.

### ROL-003 — Atribuirea rolurilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Rolurile pot fi atribuite direct utilizatorilor și indirect prin apartenența la echipe.
- Atribuirile temporare și programate sunt mecanisme native ale Role Manager, inclusiv pentru atribuiri directe sau prin echipă. Perioadele de valabilitate limitează aplicabilitatea atribuirii; permisiunile rezultate se evaluează conform ROL-001 și ROL-002.
- Role Manager utilizează relațiile de apartenență gestionate de Organization Manager prin contractele oficiale, fără duplicarea datelor.
- Policy Engine desemnează componenta de evaluare a politicilor din responsabilitatea Role Manager definită prin ROL-001, nu un manager separat. Administrarea rolurilor și politicilor și evaluarea acestora sunt responsabilități logice interne; structura concretă a componentelor rămâne de definit.
- Regulile temporale exacte, revocarea, concurența, relațiile între echipe și roluri și criteriile de verificare se definitivează înainte de implementare.

**Completare aprobată prin [TEAM-014](organization-manager.md):** rolurile pot fi atribuite și prin unități și ramuri organizaționale, prin apartenență dinamică și filtre explicite asupra membrilor sau responsabilităților. Organization Manager furnizează relațiile; Role Manager gestionează atribuirile și autorizarea.

### ROL-004 — Ierarhia rolurilor și mesaje de validare

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Un rol poate moșteni mai multe roluri. Moștenirea este tranzitivă și include atât permisiunile, cât și interdicțiile explicite, evaluate conform ROL-002.
- Relațiile circulare sunt interzise. Modificările rolurilor de bază se reflectă automat în permisiunile efective ale rolurilor derivate.
- Ierarhia rolurilor este independentă de ierarhia echipelor și de organigrama organizației.
- Erorile de configurare, validare și utilizare ale Role Manager trebuie prezentate prin mesaje clare, umane și acționabile, nu prin excepții tehnice sau mesaje brute ale bazei de date. Mesajele explică problema și, când este posibil și autorizat, cum poate fi corectată.
- Exemple: „Rolul nu poate moșteni acest rol deoarece s-ar crea o relație circulară.”; „Data de expirare trebuie să fie ulterioară datei de început.”
- Mesajele destinate interfeței trebuie să fie localizabile prin Translation Manager, să nu divulge date sau politici pentru care utilizatorul nu are drept de acces și să fie distincte de detaliile tehnice păstrate în jurnalele autorizate. Contractul comun de erori și codurile stabile se definitivează înainte de implementare.
- Verificarea ciclurilor în condiții de concurență și actualizarea permisiunilor efective, inclusiv invalidarea eventualelor cache-uri, rămân cerințe tehnice de verificat.

### ROL-005 — Catalogul extensibil al operațiunilor autorizabile

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager utilizează un catalog extensibil de operațiuni autorizabile, fără a limita permisiunile la CRUD sau la o enumerare fixă în core.
- Operațiunile standard includ listare, vizualizare, creare, modificare, ștergere și duplicare; operațiunile administrative includ import, export, modificare în masă, atribuire, partajare și restaurare, acolo unde funcționalitatea respectivă există. Existența unei permisiuni nu introduce implicit funcționalitatea corespunzătoare.
- Extensiile declară prin metadata operațiunile proprii (de exemplu aprobare audit, validare raport, emitere certificat, aprobare concediu, semnare document, redeschidere audit). Acestea apar dinamic în interfața Role Manager și pot fi configurate individual.
- Acordarea unei operațiuni nu implică automat acordarea altor operațiuni de business: modificarea unui audit nu conferă implicit dreptul de aprobare sau finalizare.
- Identificatorii stabili, localizarea denumirilor, asocierea operațiunilor cu resursele, lifecycle-ul contribuțiilor extensiilor și dependențele explicite între permisiuni se definitivează împreună cu Metadata Manager și Extension Manager. Evaluarea respectă ROL-001 și ROL-002.

### ROL-006 — Domeniile de aplicare ale permisiunilor

**Stare: ACCEPTED — model aprobat de product owner la 2026-12-15, cu înlocuirea denumirii ambigue Custom.**

- Domeniile de acces sunt multiple, combinabile și extensibile: None (nicio înregistrare), Own (înregistrări deținute), Created (înregistrări create), Assigned (înregistrări atribuite), Team (înregistrări ale echipelor relevante), Subordinate (înregistrări ale subordonaților), Shared (înregistrări partajate explicit), All (toate înregistrările), Conditional (înregistrări care satisfac condițiile unei politici de acces).
- Conditional este denumirea propusă în locul Custom, conform cerinței product owner de terminologie clară. Domeniul descrie condițiile de aplicare a permisiunii, nu proveniența acesteia; rolurile directe, moștenite sau atribuite prin echipe pot furniza politici pentru orice domeniu.
- Proprietarul, creatorul și persoana responsabilă pentru o înregistrare sunt concepte distincte. Extensiile pot declara relații și condiții specifice prin contractele oficiale.
- Mai multe domenii pot fi combinate pentru aceeași operațiune. Semantica exactă a combinațiilor, diferența dintre lipsa acordării și interdicția explicită, ierarhia subordonaților și relațiile organizaționale se definitivează separat; ROL-002 rămâne aplicabil.
- Domeniile se aplică numai operațiunilor și resurselor pentru care au semnificație; crearea și alte operațiuni fără înregistrare preexistentă necesită condiții adecvate contextului.

### ROL-007 — Permisiuni la nivel de câmp

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager permite configurarea accesului la fiecare câmp al unei entități: Hidden (inaccesibil), Masked (valoare parțial afișată), Read (consultare), Write (modificare) și Conditional (acces dependent de o politică). Read și Write pot fi acordate distinct sau împreună; accesul condiționat poate restrânge operațiunile aplicabile.
- Permisiunile la nivel de câmp completează autorizarea funcționalității, operațiunii și înregistrării; nu acordă acces independent la o înregistrare neautorizată. Evaluarea respectă ROL-001 și ROL-002, inclusiv autoritatea System Administrator și protecțiile tehnice obligatorii.
- Restricțiile se aplică în backend și în toate canalele de acces, inclusiv API, formulare, liste, exporturi, căutări, filtre, sortare și rapoarte. Datele ascunse nu trebuie expuse indirect prin operațiuni care ar permite deducerea valorilor.
- Tiparele de mascare, combinarea efectelor la nivel de câmp, condițiile de scriere și citire, autorizarea valorilor calculate și a datelor derivate și contractele de filtrare se definitivează înainte de implementare. Mascarea în interfață nu substituie protecția în backend.
- Câmpurile tehnice protejate și credențialele rămân supuse limitelor obligatorii ale managerilor responsabili; configurarea permisiunilor nu le transformă în câmpuri editabile sau accesibile arbitrar.

### ROL-008 — Partajarea explicită a înregistrărilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager furnizează un mecanism generic de partajare explicită a unei înregistrări cu un utilizator, o echipă sau un rol, disponibil extensiilor prin contractele oficiale.
- Partajarea permite selectarea operațiunilor acordate, o dată de început și o dată de expirare opționale, revocarea manuală și jurnalizarea obligatorie. Partajarea ulterioară de către destinatar necesită permisiune explicită.
- Inițiatorul trebuie să dețină permisiunea de partajare și nu poate acorda drepturi pe care el însuși nu le deține. Partajarea nu anulează interdicțiile explicite, restricțiile SoD sau restricțiile la nivel de câmp. ROL-002 și protecțiile tehnice obligatorii rămân aplicabile.
- La expirare sau revocare, destinatarul pierde drepturile conferite prin acea partajare, fără afectarea drepturilor dobândite independent prin alte surse.
- Semantica apartenenței la echipe și roluri în timp, revocarea în cascadă a partajărilor delegate, efectele pierderii drepturilor inițiatorului, prevenirea escaladării de privilegii și criteriile de verificare se definitivează înainte de implementare.

### ROL-009 — Policy Builder vizual și rezumatul accesului efectiv

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Policy Builder este o funcționalitate nativă a Role Manager, disponibilă din prima versiune, pentru configurarea vizuală a politicilor fără scriere de cod Java, JavaScript sau SQL.
- Permite condiții simple, grupuri imbricate AND, OR și NOT, compararea câmpurilor, atributelor, relațiilor și valorilor contextuale, precum și variabile dinamice (utilizator curent, echipe, dată curentă etc.). Extensiile declară atributele și relațiile disponibile prin metadata.
- Politicile sunt validate înainte de salvare și pot fi simulate pentru un utilizator și o înregistrare înainte de activare.
- La finalul configurării politicilor și atribuirii rolurilor, administratorul primește un rezumat inteligibil al accesului efectiv dobândit de utilizator: funcționalități, operațiuni, domenii de acces, restricții la nivel de câmp, condiții, interdicții și limite temporale relevante.
- Rezumatul reflectă efectul combinat al rolurilor directe, moștenite și atribuite prin echipe, al politicilor aplicabile și al partajărilor relevante; nu se limitează la enumerarea rolurilor. Trebuie să diferențieze permisiunile certe de cele condiționate de context și să nu prezinte accesul condiționat ca acces necondiționat.
- Reprezentarea rezumatului și simularea utilizează aceleași reguli de evaluare ca autorizarea backend, conform ROL-001–ROL-008. Detaliile afișate sunt supuse autorizării și localizării, cu mesaje umane clare conform ROL-004.
- Contractele de reprezentare a politicilor, validarea, simularea, performanța și interfața concretă se definitivează înainte de implementare.

### ROL-010 — Impact Preview pentru modificarea rolurilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager include din prima versiune un mecanism Impact Preview, disponibil înainte de salvarea modificărilor unui rol.
- Administratorul poate consulta numărul utilizatorilor, echipelor și rolurilor afectate direct sau indirect, permisiunile dobândite și pierdute, conflictele dintre politici, drepturile sensibile nou acordate și diferențele dintre configurația existentă și cea propusă.
- Analiza ia în considerare atribuirea directă, prin echipe, moștenirea rolurilor și politicile aplicabile, utilizând aceleași reguli de evaluare ca autorizarea backend și rezumatul accesului efectiv din ROL-009.
- Rezultatele diferențiază efectele certe de cele condiționate de context; analiza nu pretinde că poate determina exhaustiv accesul viitor în orice context dinamic. Sunt respectate autorizarea informațiilor afișate și cerințele de mesaje clare din ROL-004.
- Administratorul poate consulta impactul înainte de confirmarea modificării. Simularea nu modifică politicile active sau atribuirea rolurilor.
- Contractele de performanță, consistența între simulare și salvare în condiții de concurență, clasificarea drepturilor sensibile și criteriile verificabile se definitivează înainte de implementare.

### ROL-011 — Versionarea rolurilor și politicilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager păstrează versiunile configurațiilor rolurilor și politicilor, distinct de jurnalul evenimentelor de securitate.
- Istoricul identifică autorul și momentul modificării, motivul obligatoriu al modificării și versiunea activă. Configurațiile anterioare pot fi consultate și comparate de utilizatorii autorizați.
- Restaurarea unei versiuni anterioare creează o versiune nouă, fără rescrierea istoricului. Istoricul este protejat împotriva modificării.
- Restaurarea necesită validarea configurației față de catalogul actual de permisiuni, resurse și extensii, precum și Impact Preview obligatoriu conform ROL-010 înainte de confirmare.
- Versiunile respectă contractele de autorizare, jurnalizare și proprietate a datelor aprobate. Versionarea nu permite ocolirea restricțiilor tehnice obligatorii.
- Granularitatea versiunilor, reprezentarea dependențelor dintre roluri și politici, retenția istoricului, concurența și criteriile de verificare se definitivează înainte de implementare.

### ROL-012 — Administrarea delegată a rolurilor și politicilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager permite delegarea granulară către Regular User a administrării rolurilor și politicilor: atribuirea și revocarea rolurilor, administrarea rolurilor și politicilor, consultarea permisiunilor efective și consultarea istoricului, conform autorității acordate.
- Delegarea poate fi restrânsă la echipe, roluri, extensii și perioade determinate. Administratorii funcționali nu devin un tip suplimentar de cont.
- Utilizatorul delegat nu poate acorda privilegii care depășesc autoritatea delegată, nu își poate extinde propriile privilegii, nu poate crea conturi Administrator și nu poate modifica System Administrator.
- Restricțiile se aplică inclusiv efectelor indirecte ale modificării rolurilor, politicilor, moștenirii și atribuirilor prin echipe. Rămân obligatorii validarea backend, jurnalizarea, Impact Preview și regulile ROL-002, ROL-010 și ROL-011, după caz.
- Contractele exacte de delegare, evaluarea efectelor indirecte, revocarea și criteriile verificabile pentru prevenirea escaladării privilegiilor se definitivează înainte de implementare.

### ROL-013 — Ciclul de viață al rolurilor și politicilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Rolurile și politicile au stările Draft (fără efect asupra accesului), Active (aplicate), Scheduled (activare programată), Inactive (dezactivate temporar) și Archived (retrase și păstrate pentru istoric).
- Modificarea unei configurații active creează o versiune Draft fără a modifica versiunea activă. Activarea necesită validare și Impact Preview conform ROL-010 și respectă versionarea din ROL-011.
- Dezactivarea retrage drepturile conferite prin rolul respectiv, inclusiv prin moștenire, fără a elimina drepturile dobândite independent. Reactivarea necesită o nouă validare.
- Configurațiile utilizate anterior pot fi arhivate, dar nu șterse definitiv prin operațiuni administrative obișnuite. Configurațiile Draft care nu au fost niciodată activate pot fi șterse cu respectarea integrității referințelor.
- Activarea programată, tranzițiile între stări, dependențele dintre roluri și politici, efectele dezactivării asupra interdicțiilor explicite, concurența și criteriile de verificare se definitivează înainte de implementare. Stările și versiunile inactive nu participă implicit la autorizarea activă.

### ROL-014 — Aplicarea dinamică a modificărilor de autorizare

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Atribuirea și revocarea rolurilor, activarea modificărilor de politici, modificarea apartenenței la echipe și expirarea atribuirilor temporare sau partajărilor se reflectă în autorizare fără a necesita delogarea utilizatorului. Conversia tipului de cont respectă reautentificarea obligatorie aprobată în User Manager.
- Backend-ul aplică politicile efective după confirmarea modificării, la următoarea evaluare a accesului; expirarea temporală nu depinde exclusiv de executarea unui job periodic. Cache-urile nu pot menține drepturi revocate până la expirarea sesiunii sau a unui TTL arbitrar.
- Interfața Angular actualizează automat meniurile, acțiunile, butoanele și câmpurile afectate, fără reîncărcare manuală a paginii. Autorizarea backend nu depinde de recepționarea notificării de către client.
- SSE (Server-Sent Events) este o opțiune tehnică de evaluat pentru notificarea modificărilor; protocolul nu este încă aprobat ca decizie de implementare. Reconectarea și resincronizarea trebuie să reflecte configurația curentă.
- Datele deja consultate sau descărcate nu pot fi retrase retroactiv. Tratarea cererilor în curs, tranzacțiilor concurente, invalidării cache-urilor, notificărilor, indisponibilității și criteriilor verificabile rămâne de definit înainte de implementare.
- Colaborarea respectă contractele Role Manager, User Manager, Organization Manager și Event Manager, fără duplicarea responsabilităților.

### ROL-015 — Roluri și politici furnizate de extensii

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Extensiile pot furniza roluri și politici preconfigurate prin contractele oficiale de metadata și instalare, reutilizabile și personalizabile prin copii locale.
- Catalogul distinge configurațiile System (furnizate și protejate de core, dacă vor fi necesare și aprobate ulterior), Extension (furnizate de extensii) și Organization (create și administrate de organizație).
- Prima implementare a core-ului nu introduce niciun rol predefinit. Nu se creează preventiv roluri sau politici de business pentru extensii viitoare. Rolurile de audit, certificare și alte domenii vor fi furnizate numai când extensia responsabilă va exista. Administrator și System Administrator sunt tipul, respectiv statutul protejat de cont aprobate în User Manager, nu roluri RBAC predefinite.
- Instalarea unei extensii poate înregistra configurațiile furnizate, dar nu atribuie automat roluri utilizatorilor. Actualizarea extensiei nu suprascrie personalizările organizației.
- Identitatea stabilă a contribuțiilor, versionarea, copierea, compatibilitatea la actualizare, dezactivarea/dezinstalarea și validarea dependențelor se definitivează împreună cu Metadata Manager și Extension Manager. ROL-010–ROL-014 rămân aplicabile.

### ROL-016 — Ciclul de viață al permisiunilor extensiilor și conflictele de activare

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Dezactivarea și dezinstalarea extensiei fac indisponibile permisiunile asociate; configurațiile de autorizare ale organizației sunt păstrate, dar contribuțiile indisponibile nu conferă acces. Reactivarea și reinstalarea restaurează configurațiile compatibile numai după validare.
- Actualizarea păstrează permisiunile compatibile, fără a suprascrie personalizările sau a acorda automat permisiunile nou introduse. Eliminarea ori modificarea incompatibilă a unei permisiuni generează avertizări înainte de actualizare, când acestea pot fi determinate.
- Role Manager identifică explicit configurațiile indisponibile sau incompatibile și explică motivul, rolurile/politicile afectate și remedierea necesară, conform ROL-004.
- Extension Manager trebuie să prezinte administratorului rezultatul validării într-o interfață disponibilă la instalare și ulterior, inclusiv faptul că o extensie poate fi instalată fără a fi utilizabilă. Conflictele blocante împiedică activarea/utilizarea până la rezolvare și revalidare; nu se activează configurații de autorizare incompatibile și nu se elimină tacit restricții pentru a permite accesul.
- Interfața distinge problemele blocante de avertizările neblocante. Administratorul trebuie să poată identifica problemele, accesa funcționalitatea de remediere a managerului responsabil și revalida extensia.
- Contractele exacte de compatibilitate, severitate, stare de activare, remediere, actualizare și rollback se definitivează împreună cu Extension Manager și Metadata Manager. Evaluarea politicilor rămâne fail-closed în caz de incompatibilitate relevantă pentru autorizare.

### ROL-016-A — Clarificarea dezactivării, dezinstalării și eliminării definitive

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Deactivate suspendă utilizarea extensiei; Uninstall elimină componenta instalată, păstrând datele și configurațiile necesare reinstalării; Purge elimină definitiv extensia și datele/configurațiile asociate care pot fi eliminate legal și tehnic.
- Dezactivarea și dezinstalarea nu șterg utilizatorii, rolurile sau atribuirile. Rolurile mixte își păstrează permisiunile valide pentru celelalte extensii, dacă evaluarea rămâne sigură; permisiunile indisponibile nu acordă acces. Politicile cu dependențe indisponibile nu sunt relaxate implicit.
- La reactivare/reinstalare, configurațiile compatibile sunt restaurate după validare, respectând valabilitatea temporală și politicile curente.
- Purge elimină din catalogul activ rolurile furnizate de extensie și contribuțiile sale; rolurile organizației sunt păstrate, cu rezolvarea explicită a referințelor și dependențelor afectate. Nu se lasă configurații orfane active și nu se elimină tacit interdicții care ar extinde accesul. Utilizatorii nu sunt șterși; istoricul protejat se păstrează conform politicii de retenție.
- Înainte de Purge este obligatorie analiza impactului și confirmarea explicită, cu identificarea rolurilor, politicilor, atribuirilor, utilizatorilor și datelor afectate. Conflictele blocante necesită remediere. Operațiunea respectă regulile de integritate și retenție ale managerilor responsabili.
- Product owner aprobă principiile, nu pretinde acoperirea exhaustivă a implicațiilor. Contractele de lifecycle, dependențele între extensii, păstrarea datelor, rollback-ul și scenariile de testare se definitivează împreună cu Extension Manager și se validează pe o bază de test stabilă înainte de acceptarea implementării.

### ROL-017 — Politici obligatorii independente de roluri

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Policies sunt asociate rolurilor și se aplică identităților care le dobândesc; Mandatory Policies se aplică tuturor identităților vizate de condițiile și domeniul politicii, independent de atribuirea rolurilor.
- Politicile obligatorii pot fi declarate de extensii sau de organizație. O atribuire suplimentară de rol nu poate anula o restricție obligatorie.
- Politicile obligatorii se aplică inclusiv administratorilor operaționali. System Administrator poate interveni excepțional asupra restricțiilor funcționale numai conform Administrative Override din ROL-002 și limitelor tehnice obligatorii.
- Evaluarea respectă ROL-001, ROL-002 și ROL-016, inclusiv protecția împotriva relaxării implicite a restricțiilor în caz de dependențe indisponibile. Contractele privind domeniul politicii, activarea, versionarea, conflictele și testele se definitivează înainte de implementare.

### ROL-018 — Access Inspector și explicarea deciziilor de autorizare

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager include un instrument administrativ nativ Access Inspector, prin care administratorul autorizat selectează o identitate, o resursă/înregistrare și o operațiune pentru a determina dacă accesul este permis sau refuzat și din ce motive.
- Rezultatul explică inteligibil rolurile și sursele de atribuire relevante, permisiunile, relațiile, condițiile contextuale, interdicțiile și politicile obligatorii care contribuie la decizie, inclusiv restricțiile la nivel de câmp când sunt relevante.
- Access Inspector, Policy Builder, Effective Access Summary și Impact Preview utilizează același motor de evaluare ca autorizarea backend, fără implementări paralele ale regulilor.
- Inspectarea este o simulare fără executarea operațiunii evaluate și nu acordă acces identității inspectate. Detaliile afișate sunt supuse autorizării administratorului care inspectează; nu sunt divulgate secrete, valori protejate sau politici inaccesibile acestuia. Explicațiile sunt clare și localizabile conform ROL-004.
- Contractele tehnice de simulare contextuală, reprezentare a explicațiilor, protecție a datelor, performanță și criterii verificabile se definitivează înainte de implementare.

### ROL-019 — Aprobarea opțională a modificărilor sensibile

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager oferă un mecanism minimal de aprobare a modificărilor sensibile conform principiului celor patru ochi, dezactivat implicit și configurabil prin Settings Manager.
- Când este activat, mecanismul acoperă activarea rolurilor noi, modificarea permisiunilor rolurilor active, atribuirea rolurilor sensibile, modificarea politicilor obligatorii și restaurarea versiunilor anterioare. Revocarea urgentă a accesului nu este blocată de acest mecanism.
- Fluxul de bază include propunerea unei modificări, validarea și Impact Preview, aprobarea sau respingerea de către o altă identitate autorizată și aplicarea configurației aprobate. Autorul nu își poate aproba propria propunere. Administrative Override rămâne aplicabil conform ROL-002.
- Prima versiune implementează strict mecanismul minimal necesar, reutilizând stările și versionarea deja aprobate, fără un motor general de workflow, niveluri multiple de aprobare, escaladări sau automatizări suplimentare. Contractele trebuie să permită extinderea ulterioară fără rescrierea sistemului de autorizare.
- Clasificarea drepturilor sensibile, revalidarea propunerilor în caz de modificări concurente și criteriile de verificare se definitivează înainte de implementare. Product owner solicită limitarea explicită a complexității inițiale.

### ROL-020 — Jurnalizarea autorizării

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Role Manager furnizează evenimente de audit obligatorii pentru crearea și modificarea rolurilor, atribuirea și revocarea rolurilor, modificarea politicilor, partajarea și revocarea accesului, aprobarea și respingerea modificărilor și Administrative Override.
- Încercările de acces neautorizat sunt jurnalizate obligatoriu, cu agregarea evenimentelor repetitive fără pierderea informațiilor necesare trasabilității. Verificările obișnuite de permisiuni nu sunt jurnalizate individual implicit.
- Diagnosticarea detaliată poate fi activată temporar de un administrator autorizat, fără divulgarea credențialelor sau a datelor protejate.
- Mecanismul centralizat de jurnalizare și persistență se proiectează împreună cu Event Manager. Role Manager nu implementează un sistem paralel de audit. Evenimentele obligatorii trebuie să beneficieze de garanții de persistență adecvate, iar istoricul protejat nu poate fi modificat prin Administrative Override.
- Schema evenimentelor, agregarea, retenția, autorizarea consultării, tratarea erorilor de persistență și criteriile de verificare se definitivează înainte de implementare.

## Decizii deschise
Sharing, ierarhii, combinarea politicilor și audit tehnic.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.

## Granița cu Access Engine

Role Manager administrează roluri și politici. Access Engine le evaluează; Query/Record Engine aplică restricțiile furnizate de host. Nu confunda permisiunile din UI cu autorizarea server-side. Contractul ACC-001 al echivalentului Java independent al Morph Data rămâne DRAFT. Scenariile de bază jOOQ și evaluare politici sunt probate separat, nu implementarea completă a Access Engine. Regulile aprobate aici nu sunt dovedite de implementarea veche.
