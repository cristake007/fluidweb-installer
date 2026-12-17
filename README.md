# FluidWeb Installer

Instalează și administrează platforma FluidWeb pe un server Linux.

## Înainte de instalare

- Server Debian 13 sau Ubuntu 24.04 / 26.04.
- Cont `root` sau utilizator cu `sudo`.
- Docker și Nginx pe server. Dacă lipsesc, installerul îți propune să le instaleze și așteaptă acordul tău.
- **Development:** acces Git la repo-ul privat `cristake007/fluidweb` pentru utilizatorul care rulează installerul.
- **Production:** acces Docker la imaginea `ghcr.io/cristake007/fluidweb`, dacă imaginea este privată.
- HTTPS se configurează separat, într-un proxy extern. Installerul creează doar site-ul HTTP din Nginx.

## Pornire

```bash
git clone https://github.com/cristake007/fluidweb-installer.git
cd fluidweb-installer
bash install.sh
```

În meniu te miști cu săgețile sus/jos, alegi cu Enter și revii cu Esc. Într-un câmp de text, scrie `:back` ca să revii.

## Instalare nouă

1. Alege **New installation**.
2. Alege mediul:
   - **Development**: sursele aplicației sunt descărcate și compilate pe server, iar modificările se încarcă automat.
   - **Production**: se descarcă versiunea publicată a aplicației, fără compilare pe server.
3. Completează domeniul (sau adresa) și portul. Pentru valorile propuse apasă Enter.
4. Verifică rezumatul și alege **Install**.
5. La final apar adresa, utilizatorul `admin` și parola. **Parola apare o singură dată**: noteaz-o.

Instanțele sunt în `/opt/fluidweb/fluidweb-dev` și `/opt/fluidweb/fluidweb-prod`. Poți avea cel mult o instanță Development și una Production.

## Administrare

Alege **Manage installations**, apoi instanța:

| Opțiune | Ce face |
|---|---|
| Start / Stop / Restart | Pornește, oprește sau repornește aplicația. |
| Health check | Arată ce funcționează și ce nu: baza de date, aplicația, Nginx. |
| View logs | Logurile instalării și ale containerelor (ultimele 100 de linii sau în timp real). |
| Backup & restore | Creează, verifică, restaurează sau șterge backupuri. Backupurile sunt în `/opt/fluidweb/backups`. |
| Update | Verifică dacă există o versiune nouă și o instalează. Înainte de update se face automat un backup. Dacă update-ul eșuează, Production revine singură la versiunea veche; Development revine la sursele vechi, dar poate lăsa aplicația oprită până o verifici. |
| Reset password | Generează o parolă nouă pentru `admin` și o afișează o singură dată. |
| Resume installation | Apare doar dacă o instalare Production s-a întrerupt. Continuă de unde a rămas, fără să șteargă date. |
| Clean reinstall | Doar Development: șterge baza de date și reinstalează. |
| Uninstall | Șterge definitiv instanța, inclusiv datele. Backupurile rămân. |

Operațiile care șterg date cer să tastezi numele instanței pentru confirmare.

**System requirements**, din meniul principal, verifică serverul: Docker, Nginx, porturi, spațiu și memorie.

## Dacă ceva nu merge

- Rulează **Health check**: arată exact care parte nu funcționează.
- Deschide **View logs**. Mesajele de eroare arată și calea fișierului de log.
- La o eroare, installerul se oprește și păstrează datele.

## Stare

Installerul este complet. Singura funcție care lipsește este **Disable MFA**: va fi adăugată după ce MFA va exista în platformă.

Detalii tehnice: [`docs/installation.md`](docs/installation.md) și [`scripts/README.md`](scripts/README.md).
