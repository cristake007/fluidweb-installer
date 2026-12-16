# User Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/user-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Utilizatori și autentificare.

## Responsabilități
Identități, conturi, autentificare și sesiuni.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Revocare, conturi active/inactive, identitate consistentă.

## Decizii aprobate

### USR-001 — Natura entității User

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- User rămâne o entitate statică fundamentală a core-ului, cu schema statică versionată. Implementarea Java/jOOQ și integrarea cu extensiile necesită validare în FluidWeb (revizie tehnică USR-001). PoC-ul confirmă extensibilitatea unei entități fundamentale fără schimbarea core-ului, nu modelul complet User.
- Identitatea și autentificarea nu depind de disponibilitatea Entity Manager sau de metadata dinamică.
- Entitatea User trebuie să poată beneficia ulterior de câmpuri personalizate, metadata și layout-uri dinamice, în limitele contractelor aprobate. Câmpurile fundamentale de identitate și securitate rămân protejate.
- Mecanismul concret de extensibilitate, câmpurile statice și contractele API rămân de stabilit. Decizia nu se extinde automat la Role sau Team.
- Documentul User Manager rămâne DRAFT până la aprobarea contractului complet.

### USR-002 — Tipurile fundamentale de conturi

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Administrator: identitate privilegiată pentru administrarea platformei, cu autentificare interactivă.
- Regular User: identitate pentru utilizarea interactivă a aplicației, supusă politicilor de autorizare.
- API User: identitate neinteractivă pentru integrări și automatizări externe, cu autentificare API și permisiuni restrictive; nu primește implicit privilegii administrative.
- Tipul contului definește natura identității și comportamentul de autentificare; rolurile și permisiunile sunt responsabilitatea Role Manager. Statutul de Administrator este un tip privilegiat al platformei, nu un rol personalizabil obișnuit.
- Portal User și Guest nu sunt introduse în fundația inițială. Contractele exacte de autentificare, privilegiile administratorului, lifecycle-ul conturilor și eventualele conversii între tipuri rămân de stabilit explicit.

### USR-003 — Câmpurile fundamentale ale entității User

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

| Câmp | Tip logic | Obligatoriu |
|---|---|---|
| id | UUID | Da, generat automat |
| username | String, unic | Da |
| firstName | String | Nu |
| lastName | String | Nu |
| email | String | Nu |
| phone | String | Nu |
| type | Administrator / Regular User / API User | Da |
| isActive | Boolean | Da |
| createdAt | Timestamp | Da |
| updatedAt | Timestamp | Da |
| lastLoginAt | Timestamp | Nu |

- UUID este identificatorul stabil al contului; modificarea username-ului nu schimbă identitatea.
- Credențialele sunt gestionate separat de profilul User și nu sunt expuse în reprezentarea publică a entității.
- Rolurile și apartenența la echipe sunt relații ale utilizatorului, nu câmpuri scalare de tip role/team. Role Manager și Organization Manager dețin responsabilitățile aferente; cardinalitatea, persistența relațiilor, regulile de atribuire și API-urile sunt decizii deschise pentru contractele respective.
- Preferințele individuale și câmpurile personalizate vor avea contracte separate. Regulile de normalizare, validare, unicitate și expunere a datelor de contact rămân de stabilit.

### USR-004 — Identificatorul autentificării interactive

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Username este identificatorul unic pentru autentificarea interactivă prin username și parolă.
- Emailul și telefonul sunt date de contact, nu identificatori de autentificare în fundația inițială. Unicitatea emailului nu este impusă de autentificare.
- Normalizarea și compararea username-ului, politica parolelor, SSO, MFA și autentificarea API User se stabilesc separat.

### Clarificare USR-003 — Validarea telefonului

Tipul String al câmpului phone permite reprezentarea prefixelor internaționale și a zerourilor inițiale; nu implică acceptarea textului arbitrar. Validarea trebuie aplicată în frontend și obligatoriu în backend. Formatul canonic E.164 este recomandat, iar regulile exacte de interpretare a numerelor naționale, inclusiv regiunea implicită, rămân de stabilit.

### USR-005 — Sesiuni interactive persistente

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Autentificarea interactivă utilizează sesiuni server-side persistente în PostgreSQL; Open Liberty sessionDatabase-1.0 este mecanismul de persistență JDBC probat cu PostgreSQL; integrarea autentificării și autorizării reale trebuie validată (revizie tehnică USR-005).
- Browserul utilizează cookie-uri de sesiune protejate; tokenurile de autentificare nu sunt păstrate în localStorage. Protecția CSRF rămâne obligatorie pentru cererile relevante.
- Logout-ul invalidează sesiunea. Revocarea individuală și invalidarea sesiunilor la dezactivarea contului trebuie implementate explicit și verificate, nu presupuse ca efect automat al persistenței JDBC.
- Sesiunile pot supraviețui repornirii backendului, în limitele expirării și compatibilității release-ului.
- Nu se introduce Redis sau alt serviciu pentru sesiuni. Schema de sesiuni se gestionează prin migrările statice ale core-ului; mecanismul nativ Liberty și schema controlată se validează în implementarea FluidWeb; nu se presupune auto-DDL implicit în Production.
- Durata sesiunilor, politica sesiunilor simultane, configurația cookie-urilor și mecanismul de autentificare API User rămân de stabilit separat.

### USR-006 — Politica sesiunilor interactive

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Expirare implicită după 30 de minute de inactivitate; durată absolută implicită de 24 de ore pentru fiecare sesiune, independent de activitate.
- Sesiunile simultane sunt permise implicit, cu opțiune administrativă de dezactivare. Comportamentul exact la autentificarea din alt dispozitiv când sesiunile simultane sunt dezactivate rămâne de stabilit.
- Duratele sesiunilor și politica sesiunilor simultane vor fi configurabile prin Settings Manager, fără restart; contractul aplicării modificărilor asupra sesiunilor existente rămâne deschis.
- Remember me este disponibil din prima versiune a autentificării interactive. Durata, mecanismul de reautentificare persistentă și relația cu expirarea absolută a sesiunii necesită o decizie separată. Remember me nu trebuie să permită ocolirea revocării sau dezactivării contului.
- Administratorul poate consulta și revoca sesiunile utilizatorilor; utilizatorul poate consulta și revoca propriile sesiuni. Revocarea individuală și a tuturor sesiunilor sunt suportate.
- Dezactivarea contului și schimbarea parolei invalidează toate sesiunile și credențialele Remember me aferente. Regulile de logout și revocare pentru credențialele persistente vor fi definite în contractul Remember me.

### USR-007 — Remember me

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Opțiunea Remember me este disponibilă de la prima versiune a autentificării interactive și este debifată implicit.
- Durata implicită a autentificării persistente este de 30 de zile, configurabilă prin Settings Manager; administratorul poate dezactiva global funcționalitatea.
- Autentificarea persistentă folosește credențiale persistente în PostgreSQL și cookie protejat; implementarea Jakarta/Open Liberty și contractul de token persistent trebuie validate. La expirarea sesiunii normale, o credențială Remember me încă validă poate iniția o nouă sesiune; limitele de 30 de minute și 24 de ore se aplică fiecărei sesiuni conform USR-006.
- Logout-ul și revocarea unei sesiuni trebuie să împiedice reautentificarea automată prin credențiala persistentă asociată dispozitivului. Schimbarea parolei, dezactivarea contului și revocarea tuturor sesiunilor invalidează toate credențialele persistente aferente.
- Durata de 30 de zile reprezintă politica aprobată; semantica exactă a expirării (absolută sau glisantă), rotația credențialelor, efectul dezactivării globale și corelarea sesiunilor cu credențialele persistente trebuie definite și testate înainte de implementare. Nu se presupune că toate aceste comportamente sunt oferite automat de Open Liberty sau de persistența HTTP a sesiunii.

### USR-008 — Politica parolelor

**Stare: SUPERSEDED — înlocuită de USR-008-R1 la 2026-12-15. Conținut istoric, fără valoare normativă.**

- Lungime minimă implicită de 9 caractere; cel puțin o majusculă, o cifră și un caracter special obligatorii; spațiile nu sunt permise implicit.
- Politica funcțională a parolelor, inclusiv expirarea periodică și opțiunea de schimbare obligatorie la prima autentificare, este configurabilă prin Settings Manager. Expirarea periodică este dezactivată implicit conform propunerii inițiale, până la configurarea explicită a unei durate.
- Parolele comune și cele cunoscute ca fiind compromise sunt respinse. Mecanismul de verificare rămâne de stabilit, preferabil fără transmiterea parolelor către servicii externe.
- Schimbarea obligatorie la prima autentificare trebuie să țină cont de existența unui generator securizat de parole inițiale aleatorii; administratorul poate configura această politică. Alegerea mecanismului de generare, distribuire și a valorii implicite pentru schimbarea obligatorie rămâne deschisă.
- Parolele nu se stochează în clar și nu se expun prin API sau loguri. Lungimea maximă de 128 de caractere și algoritmul Argon2id rămân propuneri tehnice de confirmat; algoritmul nu va fi o setare modificabilă din interfață.
- Observație de securitate: politica implicită de 9 caractere și regulile de compoziție diferă de NIST SP 800-63B-4, care cere minimum 15 caractere pentru autentificarea exclusiv prin parolă și nu impune reguli de compoziție sau expirare periodică de rutină. Cerința de produs nu constituie o declarație de conformitate NIST. Referință: https://pages.nist.gov/800-63-4/sp800-63b.html. Politica va fi reevaluată în contextul MFA și înainte de release.

### USR-008-R1 — Politica parolelor conform NIST SP 800-63B-4

**Stare: ACCEPTED — revizuire aprobată de product owner la 2026-12-15.**

- Lungime minimă de 15 caractere pentru autentificarea exclusiv prin parolă; păstrăm această limită implicită și dacă ulterior introducem MFA. Standardul permite minimum 8 caractere când parola este utilizată exclusiv ca parte a MFA; reducerea limitei FluidWeb necesită o decizie separată.
- Nu se impun clase obligatorii de caractere, reguli artificiale de compoziție sau expirare periodică. Spațiile sunt permise; se acceptă caractere ASCII imprimabile și Unicode. Limita maximă trebuie să permită cel puțin 64 de caractere; 128 rămâne propunerea tehnică.
- Parolele comune, previzibile sau cunoscute ca fiind compromise sunt respinse; schimbarea este obligatorie când există dovezi de compromitere. Se permit managerii de parole, autofill și paste. Încercările eșuate sunt limitate; politica exactă se aprobă separat.
- Settings Manager poate configura politica în limitele aprobate, fără să reactiveze cerințele de compoziție sau expirarea periodică de rutină ori să reducă minimul aplicabil sub cerința de securitate.
- Stocare exclusiv prin hashing de parole rezistent la atacuri offline, cu salt și factor de cost adecvat; algoritmul concret și mecanismul blocklist rămân de stabilit. Nicio parolă în clar în stocare, API de citire sau loguri.
- Referință normativă pentru politica parolelor: https://pages.nist.gov/800-63-4/sp800-63b.html, secțiunea Passwords. Această decizie nu certifică întreaga aplicație conform NIST și nu reprezintă o declarație de conformitate NIS2.

### USR-009 — Stabilirea parolei inițiale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- La crearea conturilor interactive, administratorul poate genera o parolă aleatorie securizată sau introduce manual o parolă; ambele variante respectă politica activă USR-008-R1.
- Opțiunea de schimbare obligatorie la următoarea autentificare este disponibilă în ambele cazuri, activată implicit și configurabilă prin Settings Manager. Schimbarea unei parole inițiale temporare nu constituie expirare periodică.
- Parola generată este afișată o singură dată la creare, nu poate fi recuperată ulterior și nu este jurnalizată. Nu se persistă în clar.
- Mecanismul de transmitere securizată către utilizator, comportamentul exact al sesiunii înainte de schimbarea obligatorie și recuperarea parolei rămân de stabilit. API User are un contract separat.

### USR-010 — Schimbarea și recuperarea parolei

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- User Manager oferă din prima versiune schimbarea propriei parole de către utilizatorul autentificat, resetarea administrativă a parolei și recuperarea parolei prin email (Forgot password), dacă serviciul de email este configurat.
- Recuperarea prin email utilizează un link de unică folosință, cu expirare implicită după 15 minute, configurabilă prin Settings Manager. Resetarea reușită invalidează toate sesiunile existente și credențialele Remember me.
- Instalarea, autentificarea obișnuită și resetarea administrativă nu depind de disponibilitatea serviciului de email.
- Contractul concret de recuperare trebuie să prevină enumerarea conturilor și să limiteze încercările; utilizarea adresei de contact pentru recuperare necesită verificarea apartenenței acesteia la cont. Deoarece emailul nu este obligatoriu sau unic conform USR-003 și USR-004, identificarea contului și verificarea adresei rămân de definit explicit.
- User Manager deține logica și starea recuperării parolelor. Livrarea mesajelor aparține [Email Manager](email-manager.md), aprobat ulterior prin EML-001; contractul exact de integrare rămâne de stabilit.
- Product owner-ul a reconfirmat politica NIST din USR-008-R1; aceasta rămâne aplicabilă tuturor fluxurilor de schimbare și resetare.

### USR-012 — Autentificarea conturilor API User

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- API User este o identitate neinteractivă, fără autentificare prin interfața web, sesiuni interactive sau Remember me. Autentificarea integrărilor se realizează prin API Keys.
- Un cont API User poate avea mai multe chei active, pentru separarea integrărilor și rotația credențialelor fără întreruperi. Cheile sunt generate automat printr-un mecanism criptografic securizat, afișate o singură dată și stocate numai sub formă de hash securizat; nu sunt expuse în loguri sau prin API-uri de citire.
- Cheile au expirare configurabilă, revocare imediată, posibilitate de regenerare/rotație și înregistrarea ultimei utilizări. Dezactivarea contului împiedică autentificarea prin toate cheile asociate.
- Autentificarea cheii nu conferă privilegii implicite. Autorizarea este centralizată prin Role Manager, conform politicilor contului API User.
- Formatul cheii, durata implicită, limitele, contractul de administrare și regulile exacte de rotație rămân de stabilit. Decizia nu aprobă implicit OAuth2 sau alte mecanisme de autentificare pentru integrări.
- Numerotarea USR-011 corespunde discuției despre Email Manager, a cărei decizie este documentată separat ca EML-001.

### USR-013 — Ciclul de viață al conturilor și protecția datelor personale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

| Situație | Comportament FluidWeb |
|---|---|
| Angajatul părăsește compania | Dezactivare și revocarea accesului |
| Angajatul revine | Reactivarea contului existent, fără restaurarea credențialelor revocate |
| Solicitare GDPR | Evaluarea datelor și a obligațiilor de retenție |
| Date personale fără temei de păstrare | Ștergere sau anonimizare |
| Înregistrări supuse obligațiilor legale | Păstrarea datelor strict necesare, cu acces restricționat |
| Expirarea perioadei de retenție | Ștergere sau anonimizare |
| Referințe istorice fără obligație de identificare | Transfer către Ghost User, acolo unde este adecvat |

- Ghost User este o identitate tehnică protejată, fără posibilitatea autentificării.
- Referințele din jurnalele de audit nu sunt rescrise dacă identificarea autorului trebuie păstrată legal.
- Extensiile trebuie să participe la operațiunile de ștergere și anonimizare a datelor personale. Transferul referințelor către Ghost User nu constituie singur anonimizare dacă persoana rămâne identificabilă.
- Administrarea conturilor nu declanșează automat ștergerea înregistrărilor de business. Operatorul datelor evaluează temeiurile de păstrare și solicitările de ștergere; decizia nu presupune retenție nelimitată.
- Nu se introduce preventiv un GDPR Manager, un motor complex de retenție sau un sistem automat de Legal Hold. Contractele tehnice de ștergere, anonimizare și retenție se stabilesc împreună cu managerii responsabili. Protejarea ultimului administrator activ se tratează separat.
- Referințe legislative: Regulamentul (UE) 2016/679, art. 5 și 17; Regulamentul delegat (UE) 2024/1774, art. 12, 20 și 21, ca referință pentru sectorul financiar. Aceste principii nu reprezintă o declarație de conformitate GDPR sau DORA a produsului.

### USR-014 — Privilegiile administratorului

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Administrator are acces complet la administrarea platformei, la toate extensiile instalate și active, la toate funcționalitățile, entitățile și câmpurile de business, independent de rolurile și echipele configurate prin Role Manager și Organization Manager.
- Administrator poate administra utilizatori, roluri, echipe, extensii, configurații și sesiuni, precum și crea alți administratori. Sunt permise mai multe conturi Administrator; nu se introduce un tip suplimentar Super Administrator.
- Privilegiile administrative nu permit ocolirea regulilor fundamentale de securitate, integritate, protecție a datelor sau lifecycle. Accesul complet nu activează extensii dezactivate și nu elimină condițiile funcționale de validare.
- Administrator nu poate recupera sau vizualiza parolele ori cheile API existente în clar; poate utiliza numai mecanismele aprobate de stabilire, resetare, emitere și rotație a credențialelor. Afișarea unică a unei credențiale nou generate rămâne permisă conform USR-009 și USR-012.
- Administrator nu poate modifica jurnalele de audit protejate, dezactiva ultimul administrator activ sau șterge Ghost User. Protecția ultimului administrator se aplică și ștergerii, schimbării tipului contului și altor operațiuni care ar elimina ultimul administrator activ, inclusiv în condiții de concurență.
- Extensiile respectă contractul centralizat de autorizare și limitele obligatorii ale core-ului; nu pot bloca arbitrar accesul Administrator prin roluri proprii. Contractele de autorizare și criteriile de verificare se definitivează împreună cu Role Manager și Extension Manager.

### USR-015 — Inițializarea primului administrator

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Primul Administrator este configurat prin installerul existent, atât în Development, cât și în Production. Nu se introduce un wizard web de instalare în această etapă.
- Installerul solicită username, prenume și nume, date de contact opționale și o parolă introdusă manual sau generată securizat conform USR-008-R1 și USR-009.
- Bootstrap-ul administratorului este o operațiune unică, autorizată, permisă exclusiv pentru o instanță neinițializată. Verificarea și crearea trebuie să fie atomice; mecanismul de bootstrap nu devine un endpoint public reutilizabil.
- Reinstalarea cu păstrarea datelor nu creează alți administratori și nu resetează parolele. O instalare curată cu resetarea datelor necesită un nou bootstrap.
- Parolele nu se transmit prin argumente de comandă, nu se persistă în clar și nu se jurnalizează. După instalare, administratorul accesează pagina normală de login.
- Un wizard web ar putea fi analizat ulterior, fără să modifice implicit responsabilitatea installerului pentru configurarea infrastructurii și a bazei de date.

### USR-016 — Protecția autentificării interactive

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Limitarea încercărilor consecutive eșuate per cont: implicit 5; blocare temporară implicită de 15 minute. Pragul și durata sunt configurabile prin Settings Manager, în limitele politicii de securitate.
- Deblocarea automată la expirarea perioadei este activată implicit și configurabilă; administratorul poate debloca manual un cont. Autentificarea reușită resetează contorul încercărilor consecutive eșuate.
- Limitarea cererilor per adresă IP este activată implicit și configurabilă. Parametrii concreți și identificarea sigură a adresei clientului în spatele proxy-ului rămân de stabilit.
- Încercările eșuate sunt înregistrate fără parole, chei sau alte secrete. Răspunsurile nu dezvăluie existența contului. Mecanismele trebuie să limiteze riscul blocării abuzive a utilizatorilor legitimi.
- Blocarea temporară a autentificării este distinctă de dezactivarea administrativă a contului. Nu se introduce CAPTCHA în fundația inițială.
- Persistența și concurența contoarelor, aplicarea modificărilor politicii și criteriile de testare se definitivează înainte de implementare.

### USR-017 — Autentificare multifactor și suport viitor pentru passkeys

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- MFA prin TOTP și coduri de recuperare este disponibilă din prima versiune a User Manager, fără dependență de servicii externe. Codurile prin SMS sau email nu sunt introduse în această etapă.
- Settings Manager permite politicile Disabled, Optional (implicit), Required for Administrators și Required for All Users (conturi interactive).
- Suportul pentru passkeys prin WebAuthn este o cerință explicită pentru o etapă ulterioară, nu o funcționalitate obligatorie a primului milestone. Contractul de autentificare și MFA trebuie să permită adăugarea acestei metode fără înlocuirea fundației de identitate și sesiuni.
- TOTP nu este o metodă rezistentă la phishing în sensul NIST; disponibilitatea sa nu implică automat conformitatea cu un anumit nivel de asigurare.
- Protejarea secretelor TOTP, codurile de recuperare de unică folosință, înrolarea, revocarea, recuperarea accesului, interacțiunea MFA cu Remember me și aplicarea politicilor obligatorii rămân de definit înainte de implementare.

### USR-018 — Extensibilitatea autentificării și suportul viitor pentru SSO

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Autentificarea locală și MFA TOTP sunt implementate în prima versiune conform deciziilor anterioare. Passkeys/WebAuthn și SSO sunt cerințe explicite pentru o etapă ulterioară; OIDC, SAML 2.0 și LDAP/Active Directory sunt direcții de integrare, fără aprobare implicită a implementării tuturor simultan.
- Identitatea internă User, identificată prin UUID stabil, este independentă de username, credențiale și furnizorul/metoda de autentificare. Identitățile externe și credențialele suplimentare trebuie să poată fi asociate ulterior unui cont intern, fără înlocuirea lui.
- Autentificarea, identitatea, autorizarea și gestionarea sesiunilor au responsabilități distincte. Adăugarea unei metode de autentificare nu trebuie să necesite rescrierea modelului User, a autorizării prin Role Manager sau a mecanismului comun de sesiuni.
- Se utilizează punctele de extensie și mecanismele oficiale Jakarta/Open Liberty, cu fezabilitatea verificată, fără dezvoltarea preventivă a unui framework propriu de autentificare și fără introducerea unor dependențe SSO/WebAuthn neutilizate.
- Fluxurile de login și contractele frontend-backend nu trebuie să presupună că fiecare autentificare interactivă necesită username și parolă locală. Politicile MFA, recuperarea, asocierea sigură a identităților externe și deconectarea federată se vor particulariza pentru metodele viitoare.
- Criteriu arhitectural de acceptare: înainte de aprobarea implementării User Manager, se verifică prin revizuirea contractelor și a punctelor de extensie că Passkeys/WebAuthn și SSO pot fi integrate ulterior fără refactorizarea fundamentală a identității, sesiunilor și autorizării. Nu se pretinde validare funcțională a integrărilor încă neimplementate.

### USR-019 — Preferințe individuale

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Preferințele individuale sunt gestionate prin Settings Manager, cu scope per utilizator, nu prin coloane statice în User. Acestea includ limba, fusul orar, formatul datei, orei și numerelor, tema și prima zi a săptămânii.
- Precedență: preferință individuală, setare globală, valoare implicită a core-ului. Extensiile pot defini ulterior preferințe proprii conform contractului Settings Manager.
- Schimbarea fusului orar individual nu trebuie să modifice retroactiv momentele înregistrate, duratele măsurate, expirarea sesiunilor sau să reprogrameze implicit taskurile existente.
- Distincția dintre preferința de afișare, momentele absolute, duratele și programările raportate la ora locală trebuie tratată explicit în contractele Settings Manager și Job Manager. Semantica programărilor recurente, fusurile orare ale programărilor și tranzițiile orei de vară rămân de aprobat cu Job Manager.

### USR-020 — Profilul personal și administrarea contului

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

| Câmp / Funcționalitate | Utilizator (propriul cont interactiv) | Administrator |
|---|---|---|
| Username | Nu | Da |
| Prenume și nume | Da | Da |
| Email | Da, cu verificare | Da |
| Telefon | Da | Da |
| Fotografie de profil | Da | Da |
| Parolă | Schimbare proprie | Resetare |
| MFA | Conform politicii globale | Resetare |
| Preferințe individuale | Da | Da |
| Sesiuni proprii | Consultare și revocare | Administrarea sesiunilor utilizatorilor |
| Tip cont | Nu | Da |
| Roluri și echipe | Nu | Da |
| Stare cont | Nu | Da |

- Fotografia de profil va fi gestionată prin File Manager, nu prin stocarea conținutului binar în tabela User. Disponibilitatea funcționalității depinde de contractul File Manager.
- Autorizarea este verificată în backend, inclusiv pentru modificări la nivel de câmp. Operațiunile administrative respectă USR-014, protecția ultimului administrator și celelalte constrângeri aprobate.
- Schimbarea adresei email nu trebuie să permită utilizarea unei adrese neverificate pentru recuperarea parolei. Contractul verificării și efectele modificării adresei rămân de stabilit.
- Contractele pentru schimbarea tipului contului, resetarea MFA și verificarea identității înainte de operațiuni sensibile rămân deschise.

### USR-021 — Evenimentele de securitate și jurnalizarea centralizată

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- User Manager furnizează evenimentele relevante de securitate: autentificări reușite/eșuate, logout, modificări ale conturilor și stării lor, schimbări și resetări de parole, modificări MFA, emiterea și revocarea cheilor API, revocarea sesiunilor, schimbarea tipului contului și blocarea/deblocarea autentificării.
- Contextul evenimentelor include, după caz, identitatea subiectului și a autorului, momentul, tipul operațiunii, rezultatul și informațiile necesare trasabilității. Nu se includ parole, chei API, tokenuri, coduri MFA sau alte secrete.
- User Manager nu implementează un mecanism de audit propriu, paralel cu restul platformei. Contractul centralizat de distribuție a evenimentelor și jurnalizare persistentă se proiectează împreună cu Event Manager. Nu se introduce preventiv un Audit Manager separat.
- Jurnalizarea obligatorie de securitate nu poate depinde de livrarea nesigură a unui eveniment asincron. Nu toate evenimentele interne sunt evenimente de audit.
- Persistența, garanțiile de livrare, accesul, exportul, retenția și interfața istoricului de securitate rămân de stabilit cu managerii responsabili, cu respectarea USR-013 și USR-014.

### USR-022 — Amânarea impersonării utilizatorilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Impersonarea utilizatorilor nu face parte din prima versiune stabilă a core-ului. Funcționalitatea va fi evaluată ulterior, pentru a evita complexitatea prematură și riscurile de securitate.
- În versiunea inițială nu se introduc endpointuri, mecanisme de schimbare a identității sau permisiuni de impersonare.
- La proiectarea ulterioară se vor verifica explicit izolarea datelor, aplicarea rolurilor și permisiunilor utilizatorului impersonat, prevenirea escaladării privilegiilor, atribuirea corectă a operațiunilor în audit și separarea sesiunilor. Nu se aprobă implicit un anumit mecanism de implementare.

### USR-023 — Organizarea interfeței profilului personal

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- My Profile reprezintă punctul unic de acces la datele personale, preferințe, securitate și sesiuni proprii, cu navigare internă între secțiuni.
- Meniul avatarului pentru un utilizator obișnuit nu conține linkuri separate pentru Preferences, Security sau Sessions; acestea se accesează din My Profile. Logout rămâne o acțiune distinctă.
- Secțiunile administrative Users, Active Sessions, API Keys, Authentication Settings și Security History rămân distincte de profilul personal; organizarea lor concretă se definitivează împreună cu managerii responsabili.
- Rail menu, tabs, sidebar și celelalte aspecte vizuale nu sunt aprobate implicit. Alegerea se face la proiectarea interfeței și a Layout Manager.
- Interfața utilizează permisiunile și contractele backend aprobate, fără să constituie mecanismul de autorizare.

### USR-024 — Vizibilitatea utilizatorilor și atribuirea către echipe

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

| Informație despre alți utilizatori | Regular User | Administrator |
|---|---|---|
| Prenume, nume, fotografie de profil | Da | Da |
| Username | Nu implicit | Da |
| Email și telefon | Configurabil, autorizat | Da |
| Echipe | Conform permisiunilor | Da |
| Roluri, ultima autentificare, sesiuni active, configurație MFA, preferințe individuale | Nu implicit | Da, fără expunerea secretelor |

- User Manager oferă o reprezentare limitată pentru liste, selectoare și relații; accesul suplimentar se autorizează în backend prin Role Manager.
- Utilizatorii obișnuiți și utilizatorii cu responsabilități manageriale pot crea și atribui un task unei echipe întregi atunci când au permisiunile necesare. Nu este necesar ca fiecare membru să fie selectat individual.
- Organization Manager trebuie să permită referințe către echipe ca destinatari ai atribuirilor, fără expunerea nejustificată a profilurilor membrilor. Role Manager va stabili drepturile de creare, atribuire și acces.
- Semantica taskului comun versus taskuri individuale, responsabilitatea de finalizare și efectele modificării componenței echipei rămân de stabilit cu managerii și extensiile responsabile. Nu se introduce implicit un tip de cont Manager sau o entitate de business Task în core.

### USR-025 — Separarea Remember me de dispozitivele de încredere

**Stare: ACCEPTED — principiu aprobat de product owner la 2026-12-15.**

- Remember me și Trust this device sunt două mecanisme distincte. Remember me permite reautentificarea persistentă conform USR-007; nu reprezintă, prin el însuși, verificarea MFA.
- Trust this device este o funcționalitate dorită explicit de product owner, pentru reducerea solicitărilor MFA repetate pe dispozitive recunoscute. Momentul implementării, durata încrederii, politica de activare și contractul de securitate se definitivează separat.
- În absența unei încrederi valide și autorizate de politica MFA, reautentificarea prin Remember me nu ocolește verificarea multifactor.
- Încrederea într-un dispozitiv trebuie să poată fi revocată; schimbarea sau resetarea parolei ori MFA și dezactivarea contului trebuie să împiedice reutilizarea încrederii revocate. Operațiunile sensibile pot necesita o autentificare recentă, indiferent de starea dispozitivului.
- Un dispozitiv memorat nu constituie automat un factor independent de autentificare și nu justifică declararea conformității cu un nivel NIST de asigurare.

### USR-026 — Politica dispozitivelor de încredere

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Trust this device este disponibil din prima versiune User Manager, separat de Remember me, conform USR-025.
- Durata implicită a încrederii este de 30 de zile; activarea globală și durata sunt configurabile prin Settings Manager. Numărul de dispozitive de încredere este nelimitat implicit.
- Utilizatorul poate consulta și revoca individual propriile dispozitive de încredere din My Profile. Administratorul poate revoca încrederea acordată dispozitivelor utilizatorilor.
- Schimbarea sau resetarea parolei ori resetarea MFA revocă toate dispozitivele de încredere aferente. Dezactivarea contului împiedică reutilizarea credențialelor asociate.
- Operațiunile sensibile, inclusiv schimbarea parolei și dezactivarea MFA, necesită reverificarea recentă a identității indiferent de starea dispozitivului.
- Mecanismul concret de identificare și protecție a credențialelor dispozitivului, expirarea, revocarea și compatibilitatea cu politicile MFA obligatorii rămân de validat înainte de implementare. Nu se presupune că un cookie de dispozitiv reprezintă un factor MFA independent sau că permite depășirea limitelor de reautentificare aplicabile.

### USR-027 — Schimbarea tipului de cont și protecția ultimului administrator

**Stare: SUPERSEDED — înlocuită de USR-027-R1 la 2026-12-15.**

- Conversia tipului de cont este permisă exclusiv între Regular User și Administrator. API User rămâne o identitate tehnică distinctă; conversiile către sau dinspre acest tip sunt interzise.
- Promovarea sau retrogradarea invalidează toate sesiunile existente și credențialele Remember me și Trust this device, astfel încât utilizatorul să se autentifice din nou înainte de utilizarea noului nivel de acces.
- Se reafirmă protecția din USR-014: ultimul Administrator activ nu poate fi șters, dezactivat sau retrogradat, nici prin operațiuni asupra propriului cont, nici prin operațiunile altui administrator. Invarianta trebuie aplicată în backend, atomic, inclusiv pentru cereri concurente și operațiuni în masă.
- Primul administrator creat de installer nu trebuie să devină un cont privilegiat permanent doar datorită originii sale. Protejarea ultimului administrator activ este abordarea recomandată pentru a permite înlocuirea administratorului inițial; această particularizare și recuperarea accesului administrativ în cazul pierderii credențialelor tuturor administratorilor se clarifică separat.

### USR-027-R1 — Conversia conturilor și System Administrator protejat

**Stare: ACCEPTED — revizuire aprobată de product owner la 2026-12-15.**

- Conversia tipului de cont este permisă exclusiv între Regular User și Administrator, cu excepția System Administrator. API User rămâne o identitate tehnică distinctă.
- Promovarea sau retrogradarea invalidează sesiunile existente și credențialele Remember me și Trust this device, impunând o nouă autentificare.
- Administratorul inițial creat de installer conform USR-015 este System Administrator: o identitate tehnică unică, permanentă și protejată a instanței. Nu reprezintă un tip suplimentar de cont; este Administrator cu statut protejat de core, atribuit exclusiv la instalare.
- System Administrator are privilegiile Administrator definite în USR-014 și respectă regulile fundamentale de securitate. Nu poate fi șters sau retrogradat. Este destinat configurării inițiale, administrării tehnice și situațiilor de recuperare, nu utilizării zilnice partajate. Administratorii operaționali utilizează conturi nominale distincte pentru trasabilitate.
- Protecția ultimului Administrator activ din USR-014 rămâne obligatorie, inclusiv pentru operațiuni concurente, în masă sau asupra propriului cont.
- Politica de dezactivare a System Administrator, recuperarea accesului prin installer și detaliile credențialelor tehnice rămân de stabilit explicit în următoarea decizie. Nu se introduc conturi ascunse, parole universale sau excepții implicite de la MFA.

### USR-028 — Recuperarea accesului administrativ

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- System Administrator nu poate fi șters, retrogradat sau dezactivat. Schimbarea parolei și configurarea MFA sunt permise conform politicilor de securitate aprobate.
- Installerul oferă operațiunea Recover Administrator Access, destinată exclusiv operatorului autorizat al serverului și exclusiv recuperării contului System Administrator.
- Recuperarea permite resetarea parolei și a MFA, cu revocarea sesiunilor, a credențialelor Remember me și a dispozitivelor de încredere existente. Operațiunea este jurnalizată obligatoriu, fără expunerea secretelor.
- Recuperarea se realizează prin mecanismul autorizat al aplicației, nu prin modificări manuale ale bazei de date. Nu se introduc endpointuri publice de recuperare administrativă, conturi ascunse, parole universale sau excepții permanente de la MFA.
- Politicile MFA obligatorii rămân aplicabile după recuperare. Contractul tehnic, autorizarea operatorului și criteriile de verificare se definitivează împreună cu installerul înainte de implementare.

### USR-029 — Operațiuni în masă, import și export

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Entity Manager deține mecanismul generic pentru operațiuni în masă, import și export; implementarea acestuia este amânată până la etapa Entity Manager. User Manager definește și aplică regulile specifice conturilor, fără mecanisme paralele.
- Operațiunile în masă permise pentru User: activare/dezactivare, atribuire/eliminare roluri și echipe, revocare sesiuni, impunerea schimbării parolei, import și export. Ștergerea în masă, conversia tipului de cont și resetarea MFA în masă sunt interzise.
- Role Manager autorizează fiecare operațiune și înregistrare; Layout Manager gestionează selecția și prezentarea acțiunilor disponibile. Operațiunile sunt executate prin contractele managerilor responsabili, nu prin modificări generice care ocolesc validările User Manager.
- Protecția System Administrator și a ultimului Administrator activ, revocarea accesului, protecția credențialelor și jurnalizarea obligatorie rămân aplicabile. Importul și exportul nu expun secrete și nu permit modificarea câmpurilor protejate prin ocolirea regulilor de securitate.
- Formatul importului/exportului, tratarea erorilor, atomicitatea și contractul generic se aprobă odată cu Entity Manager.

### USR-030 — Contractele dintre manageri și proprietatea datelor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- User Manager deține datele și regulile specifice identității, conturilor și autentificării. Ceilalți manageri și extensiile utilizează serviciile și contractele oficiale, fără a modifica direct datele gestionate de User Manager sau a ocoli validările, revocarea accesului și jurnalizarea obligatorie.
- Role Manager utilizează identitatea pentru autorizare; Organization Manager gestionează apartenența la echipe; Settings Manager gestionează politicile și preferințele; Metadata Manager definește contribuțiile de extensibilitate; Entity Manager furnizează mecanismele generice aprobate; Layout Manager gestionează prezentarea.
- Event Manager colaborează pentru evenimentele de securitate; Email Manager pentru recuperarea parolei și mesajele de securitate; File Manager pentru fotografiile de profil; Job Manager pentru operațiuni periodice; Extension Manager pentru accesul controlat al extensiilor la contractele core-ului.
- Dependențele se definesc prin contracte explicite, fără dependențe circulare obligatorii la pornire. Identitatea și autentificarea fundamentală nu depind de managerii dinamici sau de extensiile de business.
- Principiul proprietății datelor și al modificărilor prin contractele managerului responsabil se aplică întregului core. Nu se impune o separare în microservicii sau baze de date distincte; API/SDK, tranzacțiile și detaliile colaborării rămân de definit.

### USR-031 — Autoritatea excepțională a System Administrator

**Stare: ACCEPTED — aprobată de product owner prin ROL-002 la 2026-12-15.**

- În completarea USR-014 și USR-027-R1, System Administrator poate interveni excepțional asupra regulilor funcționale, inclusiv workflow-uri și restricții SoD, prin mecanismul Administrative Override aprobat în [ROL-002](role-manager.md).
- Administratorii operaționali nu beneficiază de acest drept de override. Identitatea tehnică protejată rămâne supusă regulilor de autentificare, integritate tehnică, protecție a credențialelor și jurnalizare obligatorie.
- Intervenția remediază situații neprevăzute fără modificări manuale ale bazei de date și nu permite ștergerea auditului protejat. Contractul tehnic comun se definitivează împreună cu Role Manager și managerii responsabili de date.

## Revizie tehnică obligatorie

USR-001, USR-005, USR-007 și USR-018 păstrează scopul funcțional; implementările JPA, Flyway, Spring Security și Spring Session JDBC din versiunea istorică nu mai sunt contracte active. PoC-ul Java a demonstrat persistența sesiunii, CSRF, expirarea și revocarea în fixture sintetic; mecanismul complet de autentificare FluidWeb rămâne neimplementat. Migrarea identificatorilor ULID, modelului de sesiuni și conturilor existente necesită o decizie separată. Nu schimba comportamentul autentificării în slice-ul de reorganizare.

## Decizii deschise
SSO, MFA, sesiuni/tokenuri, recuperare.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.
