# Email Manager

**Stare: DRAFT — existența managerului și suportul pentru furnizori externi sunt ACCEPTED la 2026-12-15; contractul complet rămâne de aprobat.**

## Scop

Serviciul centralizat de email al core-ului, utilizabil de manageri și, ulterior, de extensii.

## Decizii aprobate

### EML-001 — Limitele managerului

- Email Manager este al 14-lea manager fundamental al core-ului. Nu se introduce Communication Manager.
- Responsabilitatea este limitată la email. Notificările interne, mesageria, chat-ul și campaniile de marketing nu fac parte din contractul său.
- Sunt suportați furnizori externi de email, inclusiv Brevo. Core-ul și User Manager nu trebuie să depindă obligatoriu de un furnizor comercial.
- Trimiterea mesajelor de recuperare a parolei este prima necesitate funcțională (USR-010). Instalarea și autentificarea obișnuită trebuie să funcționeze fără configurarea unui serviciu de email.

## Propuneri de analizat

- Contract comun de livrare și adaptoare pentru SMTP generic și API-uri specifice furnizorilor, inclusiv Brevo. Suportul exact al API-ului Brevo în prima versiune rămâne de aprobat.
- Configurarea furnizorului, verificarea conexiunii, expeditori, șabloane, traduceri, atașamente, coadă, retry și stare de livrare.
- Separarea acceptării mesajului de către furnizor de confirmarea livrării efective.
- Protejarea credențialelor furnizorilor și a conținutului sensibil al mesajelor, inclusiv linkurile de recuperare a parolei.
- Colaborarea cu Settings Manager, Translation Manager, Job Manager și File Manager, fără duplicarea responsabilităților.

## Decizii deschise

Furnizori și protocoale obligatorii în prima versiune, configurare, secrete, șabloane, retry, retenție, telemetrie, autorizare, contract API/SDK și teste. Nu se aprobă implicit dependențe tehnologice noi.

Referințe Brevo: https://developers.brevo.com/docs/smtp-integration și https://developers.brevo.com/docs/send-a-transactional-email.
