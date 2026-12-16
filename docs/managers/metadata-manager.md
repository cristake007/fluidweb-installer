# Metadata Manager

**Stare: DRAFT — contract funcțional; deciziile aprobate sunt păstrate, implementarea Java în FluidWeb trebuie verificată.**

> Sursă: [contractul anterior](https://github.com/cristake007/springbot-test/blob/e6ce193d73ac0298ed033021044ce1b09efb4ae3/docs/managers/metadata-manager.md). Deciziile funcționale nu constituie dovadă de implementare în FluidWeb. Detaliile de implementare ale stack-ului istoric Spring Boot/PF4J/JPA sau PHP sunt supersedate de [technology-baseline.md](../technology-baseline.md).

## Scop
Gestionarea definițiilor platformei.

## Responsabilități
Compunere deterministă a metadata core, extensii și configurări administrative.

## Limite
Nu implementează funcții de business și nu duplică responsabilitățile altor manageri. Contractele și dependențele se aprobă explicit.

## Criterii preliminare de acceptare
Contribuții activate/dezactivate fără pierdere de configurări; conflicte respinse.

## Cerințe aprobate din contractele altor manageri

- [TEAM-018](organization-manager.md): extensibilitatea prin metadata este un principiu general al FluidWeb. Extensiile pot contribui câmpuri, relații, operațiuni și definiții UI la entitățile core-ului, inclusiv entitățile organizaționale, prin contractele oficiale, fără modificarea codului core. Regulile fundamentale de securitate, integritate, proprietate a datelor și protecție a credențialelor rămân obligatorii. Regulile de compunere, personalizare și conflict se definitivează în acest manager împreună cu Entity Manager și Extension Manager.

## Decizii aprobate

### META-001 — Sursele metadata și definițiile efective

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Metadata Manager reprezintă sursa centrală a definițiilor platformei, provenite din trei straturi distincte: Core Metadata, Extension Metadata și Organization Metadata (personalizările organizației).
- Managerul colectează, compune și validează contribuțiile, furnizând Effective Metadata prin contractele oficiale către backend și frontend. Fiecare manager interpretează și utilizează definițiile aferente propriilor responsabilități.
- Sursele își păstrează propriile definiții, fără modificarea fișierelor sursă ale altor straturi. Actualizarea core-ului nu suprascrie personalizările organizației. Dezactivarea extensiilor retrage contribuțiile lor din definițiile efective, respectând cerințele de compatibilitate și autorizare din ROL-016 și ROL-016-A.
- Compunerea este deterministă; conflictele incompatibile sunt identificate explicit. Definițiile fundamentale și regulile obligatorii de securitate și integritate nu pot fi suprascrise necontrolat.
- Metadata poate descrie entități, câmpuri, relații, interfețe, operațiuni autorizabile, roluri și politici furnizate de extensii, traduceri și definiții de setări, fără a transfera responsabilitățile funcționale ale managerilor către Metadata Manager.
- Datele operaționale, inclusiv atribuirea unui rol unui utilizator, nu devin metadata doar pentru că sunt configurabile. Persistența și regulile lor aparțin managerului responsabil, conform USR-030.
- Formatul, precedența, mecanismul de compunere, validarea contribuțiilor, limitele personalizării și contractele tehnice se definitivează prin decizii distincte.

### META-002 — Compunerea straturilor și validarea obligatorie

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Compunerea metadata pornește de la Core Metadata, aplică contribuțiile Extension Metadata și apoi personalizările Organization Metadata, conform META-001.
- Protecțiile fundamentale ale core-ului nu constituie un al patrulea strat de metadata, ci restricții obligatorii pe care toate contribuțiile trebuie să le respecte.
- Compunerea și validarea sunt responsabilități distincte. Înainte de publicarea Effective Metadata se validează definițiile protejate, compatibilitatea contribuțiilor, dependențele și conflictele. Prioritatea unei surse nu justifică încălcarea unei restricții obligatorii sau a unui contract necesar funcționării unei extensii.
- Conflictele incompatibile între extensii nu sunt rezolvate implicit prin ordinea instalării. Rezultatul compunerii trebuie să fie determinist.
- Effective Metadata se publică numai după validare, respectând cerințele de diagnosticare și activare din ROL-016. Mecanismele exacte de merge, identificare a conflictelor, tratare a dependențelor și publicare atomică se definitivează separat.

### META-003 — Formatul metadata și separarea evaluării politicilor

**Stare: ACCEPTED — alegerea formatului aprobată condiționat de product owner la 2026-12-15; verificarea tehnică integrată rămâne obligatorie.**

- JSON este formatul declarativ comun al metadata FluidWeb; JSON Schema validează structura definițiilor, cu scheme distincte și versionate pentru categoriile de metadata. Validarea semantică, referințele, compatibilitatea și restricțiile obligatorii rămân responsabilitatea managerilor competenți.
- JSON este format de reprezentare și schimb de date, nu motor de autorizare. Politicile Role Manager trebuie să aibă o reprezentare structurată, versionabilă, adecvată Policy Builder, Impact Preview, Effective Access Summary și Access Inspector, fără a impune prin această decizie un evaluator propriu sau un anumit limbaj de politici.
- Documentația tehnică examinată: [JSON Schema — validare structurală și semantică](https://json-schema.org/understanding-json-schema/about), [Cedar JSON policy format](https://docs.cedarpolicy.com/policies/json-format.html), [OPA/Rego](https://www.openpolicyagent.org/docs/policy-language), [CEL](https://cel.dev/). Acestea susțin separarea reprezentării, validării și evaluării, dar nu demonstrează compatibilitatea completă cu FluidWeb.
- Înaintea implementării definitive a contractului de politici se verifică prin prototipuri și teste reprezentarea fără pierderi a condițiilor și relațiilor, validarea semantică, evaluarea RBAC/ABAC/ReBAC/SoD, precedența, permisiunile pe câmpuri, filtrarea autorizată a listelor și agregărilor în PostgreSQL, explicațiile, versionarea, simularea, revocarea dinamică și performanța. Se compară un evaluator propriu cu soluții existente relevante, fără a adăuga dependențe preventiv.
- Nu se aprobă prin META-003 Cedar, Rego, CEL sau un alt motor de evaluare; selecția acestuia rămâne deschisă. Dacă testele infirmă alegerea formatului sau a contractului de reprezentare, decizia se revizuiește explicit înainte de implementarea definitivă.

### META-004 — Organizarea modulară a definițiilor metadata

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Definițiile JSON se organizează modular pe categorii, nu într-un singur document monolitic pentru fiecare extensie.
- Categoriile conceptuale includ entități, câmpuri, relații, layout-uri, operațiuni, permisiuni, roluri, politici, setări, navigație și traduceri, fără a impune prin această decizie lista finală sau structura directoarelor.
- Fiecare categorie are o schemă de validare versionată, reguli explicite de compunere, identificatori stabili și un manager responsabil de interpretarea definițiilor, conform META-001–META-003.
- Structura exactă a fișierelor, granularitatea definițiilor și convențiile de denumire se definitivează după stabilirea responsabilităților tuturor managerilor. Nu se introduc categorii sau directoare fără o responsabilitate concretă aprobată.

### META-005 — Operațiuni explicite de compunere a metadata

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Contribuțiile exprimă explicit intenția: Add (adăugare), Extend (completare), Override (suprascriere), Remove (eliminare din definiția efectivă, numai unde este permisă) și Disable (dezactivare fără eliminarea definiției). Nu se utilizează un merge recursiv generalizat cu semantică implicită pentru toate categoriile.
- Operațiunile sunt supuse restricțiilor obligatorii din META-001 și META-002. Remove nu permite eliminarea definițiilor fundamentale protejate, a identificatorilor obligatorii sau a mecanismelor de securitate și integritate. Credențialele User Manager nu sunt câmpuri metadata generice editabile.
- Eliminarea unei definiții cu dependențe incompatibile este blocată până la remediere. Contribuțiile nepermise sunt respinse și conflictele blocante sunt comunicate administratorului prin mecanismul de diagnosticare Extension Manager aprobat în ROL-016.
- Remove la nivel de metadata nu autorizează implicit ștergerea fizică a datelor sau a coloanelor din baza de date; asemenea operațiuni necesită contractele managerilor responsabili și respectarea regulilor de lifecycle și retenție. Disable păstrează definițiile sursă și datele.
- Sintaxa JSON, regulile precise de compunere pe categorii, granularitatea protecțiilor, proprietatea definițiilor și criteriile verificabile se definitivează separat.

### META-006 — Niveluri granulare de protecție a definițiilor

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

| Nivel | Extend | Override | Remove | Disable |
|---|---|---|---|---|
| Protected | Nu | Nu | Nu | Nu |
| Extensible | Da | Nu | Nu | Nu |
| Customizable | Da | Da | Nu | Nu |
| Flexible | Da | Da | Da | Da |

- Nivelurile se aplică granular definițiilor și proprietăților individuale, atât pentru core, cât și pentru definițiile furnizate de extensii.
- De exemplu, tipul, unicitatea și obligativitatea username sunt protejate, în timp ce eticheta și descrierea pot fi personalizate, iar validările suplimentare pot fi extinse.
- Nivelul Flexible nu anulează verificarea dependențelor, compatibilității și integrității din META-002 și META-005. Add rămâne supus validării definiției și a containerului vizat.
- Contribuțiile nu pot relaxa indirect protecțiile obligatorii prin modificarea metadatelor de protecție sau a unei definiții părinte. Regulile exacte de declarare, moștenire și validare a nivelurilor rămân de stabilit înainte de implementare.

### META-007 — Namespace-uri și identificatori stabili

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Toate definițiile metadata sunt identificate prin identificatori stabili, calificați prin namespace. Fiecare extensie are un namespace unic și permanent; core-ul și personalizările organizației utilizează namespace-uri distincte.
- Identificatorii tehnici sunt independenți de denumirile afișate, care pot fi personalizate și traduse fără afectarea referințelor, datelor sau permisiunilor. Identificatorii rămân stabili între actualizări.
- Extensiile pot referi și extinde definițiile altor extensii prin identificatorul complet, cu dependențe declarate explicit și respectarea nivelurilor de protecție din META-006.
- Role Manager și ceilalți manageri utilizează identificatorii stabili pentru referințe. Namespace-urile nu acordă implicit drepturi de acces sau de modificare.
- Exemple conceptuale: core.User, crm.Customer, autoservice.Customer, hrm.Employee, organization.InternalRequest. Sintaxa exactă, rezervarea namespace-urilor, prevenirea coliziunilor, tratarea redenumirilor și migrărilor și contractul de dependențe se definitivează împreună cu Extension Manager și ceilalți manageri responsabili.

### META-008 — Validarea extensiilor și respingerea incompatibilităților

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- Flexibilitatea funcțională a platformei nu implică libertate arbitrară în structura și implementarea extensiilor. Toate extensiile respectă convențiile, structura și contractele oficiale FluidWeb.
- Contribuțiile independente sau identice și compatibile se compun automat. Conflictele incompatibile, referințele obligatorii nerezolvate și încălcările protecțiilor metadata sunt erori blocante, nu situații rezolvate prin ordinea instalării.
- Validarea începe în development; build-ul nu generează un pachet distribuibil dacă verificările obligatorii eșuează. Viitorul SDK trebuie să reutilizeze regulile de validare ale platformei. Structura exactă a SDK-ului și a pachetului se aprobă la proiectarea Extension Manager.
- La instalare și actualizare se verifică compatibilitatea cu starea reală a instanței, inclusiv extensiile și personalizările existente. Un pachet cu erori blocante de metadata este respins înaintea aplicării modificărilor; starea funcțională precedentă rămâne intactă. Activarea necesită validare completă.
- Administratorul primește un mesaj clar cu cauza respingerii; remedierea defectelor pachetului aparține dezvoltatorului. Nu se introduce Metadata Conflict Inspector, editor de conflicte sau posibilitatea de a forța suprascrierea incompatibilităților.
- META-008 precizează limita ROL-016: erorile structurale și incompatibilitățile blocante ale unui pachet împiedică instalarea acestuia. Mecanismele deja aprobate pentru extensii instalate valid și ulterior indisponibile din cauza configurațiilor sau dependențelor rămân aplicabile; nu permit ocolirea validării pachetului.

### META-009 — Persistența unificată a metadata în PostgreSQL

**Stare: ACCEPTED — aprobată de product owner la 2026-12-15.**

- JSON rămâne formatul declarativ de dezvoltare, versionare și distribuție pentru core și extensii, conform META-003. La instalare și actualizare, definițiile validate sunt înregistrate sau actualizate în PostgreSQL.
- PostgreSQL reprezintă sursa unică persistentă a metadata la runtime. Core Metadata, Extension Metadata și Organization Metadata sunt persistate în format JSONB, cu proveniența și versiunea fiecărei definiții identificabile. Straturile rămân distincte logic.
- Personalizările organizației sunt administrate prin contractele oficiale și nu modifică fișierele originale ale core-ului sau extensiilor. Persistența în baza de date nu conferă drepturi suplimentare de modificare a definițiilor protejate.
- Effective Metadata se obține prin compunerea și validarea surselor persistente și poate fi utilizată dintr-un cache intern regenerabil. Cache-ul nu este sursă de adevăr și nu necesită Redis sau alt serviciu suplimentar.
- Actualizările metadata sunt tranzacționale și trebuie să păstreze starea validă anterioară în cazul respingerii unei contribuții, conform META-008. Backup-ul și restaurarea metadata persistente se realizează împreună cu baza de date; recuperarea completă a instanței necesită și pachetele executabile, fișierele și configurația corespunzătoare.
- Schema exactă de persistență, bootstrap-ul inițial, reconcilierea versiunilor la actualizare, publicarea și invalidarea cache-ului se definitivează înaintea implementării.

## Decizii deschise
Format, precedență, proveniență, cache.

## De completat înainte de implementare
Cazuri de utilizare, date deținute, API/SDK, colaboratori, securitate, erori, concurență, tranzacții, interfață administrativă și teste. Structura claselor și tabelelor nu este aprobată implicit.

## Granița cu Model Engine

Metadata Manager deține compunerea metadata întregii platforme (inclusiv UI, navigație, traduceri, permisiuni și definiții). Model Engine deține compunerea modelului de date și validarea semantică a contribuțiilor sale. Contractul de integrare este DRAFT: o singură sursă de adevăr, fără două modele care pot diverge. META-010 (revizii atomice și coordonarea DDL) rămâne deschis.

## Revizie tehnologică Java

JSON, JSON Schema, PostgreSQL JSONB, cele trei straturi și toate deciziile META aprobate rămân normative. Probele Java din [raportul PoC](../java-feasibility.md) confirmă compunerea restrânsă, materializarea dinamică și recuperarea tranzacțională. Nu se importă formatul fixture sau compilerul PoC ca specificație; META-010 și contractul comun cu Model Engine se definitivează înainte de implementare.
