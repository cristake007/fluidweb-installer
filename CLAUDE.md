# FluidWeb Installer

Installer Bash care instalează și administrează platforma FluidWeb pe un server Linux. Pornește cu `bash install.sh`.

- **Development:** clonează `cristake007/fluidweb` (branch `dev`) și construiește imaginile pe server.
- **Production:** descarcă imaginea compilată `ghcr.io/cristake007/fluidweb`. Nu clonează și nu compilează nimic.

Codul aplicației (Java, Angular, Dockerfile-uri) este în repo-ul `fluidweb`, nu aici.

## Cum lucrezi cu mine

- Nu sunt programator. Vorbește în română, scurt și fără jargon.
- Implementează direct ce am cerut. Nu cere aprobare pentru plan și nu mă întreba detalii tehnice: alege varianta simplă și spune-mi ce ai ales.
- Întreabă-mă numai dacă pot pierde date, dacă se schimbă ce văd pe ecran față de ce am cerut sau dacă cererea contrazice o decizie ACCEPTED.
- Fă doar ce am cerut. Problemele găsite pe lângă le notezi în raport, nu le repari.
- Preferă soluția cea mai simplă. Reper: installerul EspoCRM, un pas clar, un rezumat clar.
- Dacă propun ceva greșit, spune-mi direct și explică de ce.

## Git

Lucrez local, cu commituri locale, și fac push pe GitHub când decid eu.

- Lucrăm pe `dev`; `main` este pentru versiuni stabile.
- La început rulează `git status`. Dacă există modificări necomise care nu sunt ale tale, nu le atinge și nu le include în commit; spune-mi de ele.
- Fă un commit local după fiecare pas terminat, cu testele trecute. Un commit conține o singură schimbare și un mesaj scurt, în engleză.
- Adaugă fișierele pe nume, nu cu `git add .` sau `git add -A`. Verifică să nu intre secrete, loguri sau fișiere temporare.
- **Nu face push niciodată din proprie inițiativă.** Nici după teste trecute, nici la finalul sarcinii. O aprobare de push este valabilă o singură dată.
- Dacă local și GitHub au commituri diferite, nu face merge sau rebase singur; explică-mi situația.
- Fără `push --force`, `reset --hard`, `clean -fd`, `commit --amend` sau rescrierea istoricului fără cererea mea explicită.
- Development clonează aplicația de pe GitHub, deci commiturile locale din `fluidweb` nu ajung într-o instalare până nu fac push. Amintește-mi când un test depinde de asta.

## Reguli care nu se încalcă

### Date și instanțe reale
- `/opt/fluidweb` conține instanțe reale. Nu modifica nimic acolo și nu rula Uninstall, Clean reinstall, Restore sau Update pe ele fără cererea mea explicită.
- Interzis: `docker system prune`, `docker volume prune`, `docker compose down -v` și orice curățare globală.
- Operațiile care șterg date cer tastarea numelui instanței. Nu elimina și nu ocoli confirmarea.
- Înainte de orice modificare, verifică faptul că resursa aparține instanței: etichete Docker, căi, proprietar, volum, rețea. Dacă nu poți verifica, refuză operația.
- La eșec păstrează datele, oprește-te și arată cauza și calea logului.

### Secrete
- Parolele nu apar în argumente, variabile de mediu, loguri, `.env` sau Git. Se transmit prin stdin sau prin fișiere din `secrets/`.
- Directoarele private au `0700`, fișierele cu secrete `0600`. Excepție: `secrets/production-database-password` este `0644`, protejat de directorul părinte, ca să poată fi citit din container.
- Nu afișa conținutul fișierelor din `secrets/`, nici la depanare.
- Parola inițială a lui `admin` va fi afișată o singură dată, în rezumat, și nu se salvează.

### Server
- Pe server nu se instalează Java, Maven sau Node. Totul rulează în Docker.
- Porturile containerelor ascultă numai pe `127.0.0.1`; PostgreSQL nu are port public. Accesul trece prin Nginx-ul de pe server.
- Nginx este comun cu alte aplicații. Modifică doar vhost-ul instanței, rulează `nginx -t` înainte de reload și revino la configurația veche dacă eșuează.
- Nu modifica firewall-ul, sursele APT sau grupul `docker`.
- Installerul trebuie să meargă și ca root, și ca utilizator obișnuit cu `sudo`.

## Structura

| Loc | Rol |
|---|---|
| `install.sh` | Punctul de pornire |
| `scripts/admin_menu.sh` | Încarcă modulele și gestionează terminalul |
| `scripts/menus/` | Ecrane, întrebări și confirmări |
| `scripts/lib/` | Operațiile efective: Docker, baza de date, Nginx, backup, update |
| `scripts/templates/` | Configurațiile Compose și Nginx |
| `scripts/tests/` | Teste; `fixtures/` simulează serverul |
| `compose.yaml` | Doar PostgreSQL |

Nu pune operații Docker sau de bază de date în `menus/`, nici meniuri în `lib/`. Un fișier nou din `lib/` sau `menus/` trebuie încărcat în `scripts/admin_menu.sh`.

Există cel mult două instanțe pe server: Development (`fluidweb-dev`) și Production (`fluidweb-prod`), implicit în `/opt/fluidweb/<nume>`.

## Capcane

- **Template-urile Compose sunt comparate exact cu fișierele instanțelor instalate.** Dacă schimbi un template, instanțele vechi pot fi refuzate la pornire, update, backup sau dezinstalare. Păstrează recunoașterea versiunii vechi și adaugă un test pentru ea.
- `compose.yaml` este verificat și prin SHA-256 în `scripts/lib/reinstall.sh`. Orice modificare, chiar și un spațiu, cere actualizarea verificării.
- `instance.conf` și fișierele `.env` sunt date. Le citești cu `instance_conf_value`; nu folosi `source` sau `eval` pe ele.
- Versiunile sunt fixate. Nu folosi `latest`; imaginea Production are tag și digest SHA-256.
- Fișierele `*.ready` înseamnă că etapa a fost verificată real. Nu le crea înainte de verificare.
- Aplicația își creează și actualizează singură tabelele. Nu scrie SQL pentru tabelele aplicației în Bash.

## Stil Bash

- Păstrează stilul existent: `set -Eeuo pipefail` la pornire, variabile `local`, ghilimele la variabile, `--` înainte de căi.
- Folosește funcțiile existente: `docker_install_command` și funcțiile `*_compose` pentru Docker, `host_dependencies_root` pentru comenzi cu drepturi de root.
- Interfața folosește doar componentele din `scripts/lib/ui.sh`. Fără `whiptail`, `dialog`, `tput` sau biblioteci noi.
- Progresul arată etape terminate, nu procente inventate.
- Textele de pe ecran, mesajele de commit și comentariile din cod sunt în engleză. Comentariile explică motivul, nu evidentul.

## Teste

După orice modificare în `scripts/`, `install.sh` sau `compose.yaml`, rulează din rădăcina repo-ului:

```bash
for t in scripts/tests/*.sh; do
  case "$t" in */backend-docker.sh) continue ;; esac
  bash "$t" || { echo "FAILED: $t"; break; }
done
```

- Aceste teste simulează Docker și Nginx. Dacă trec, **nu** înseamnă că o instalare reală merge. Spune asta clar.
- Testul cu Docker real este `bash scripts/tests/backend-docker.sh --disposable`. Creează și șterge o instanță temporară; rulează-l numai când îl cer.
- Un bug reparat primește un test care ar fi picat înainte.
- Un ecran nou primește test pentru acțiune și pentru Cancel/Back. Vezi `docs/installer-screen-contract.md`.
- Nu slăbi și nu șterge un test doar ca să treacă.

## Documentație

Citește numai ce ține de sarcina curentă:

- `docs/installation.md`: cum trebuie să funcționeze installerul. Partea de sus și reviziile de la final au prioritate față de descrierile mai vechi.
- [`bootstrap.md` din repo-ul fluidweb](https://github.com/cristake007/fluidweb/blob/dev/docs/bootstrap.md): deciziile despre `admin` (BOOT-018, BOOT-019) și rollback la update (BOOT-020).
- `docs/runtime-distribution.md`: versiuni și structura Development/Production.

`docs/legacy/` și pasajele despre PHP, Symfony sau wizard web sunt istorice. Nu le implementa.

`ACCEPTED` înseamnă decizie aprobată de mine, nu cod existent. Verifică în cod ce este implementat. Dacă modificarea schimbă comportamentul, actualizează și `docs/installation.md`.

## Gata înseamnă

1. Cererea este rezolvată complet, fără cod provizoriu sau pași lăsați pe dinafară.
2. Testele trec, iar `git diff` conține doar ce era necesar.
3. Instanțele deja instalate rămân administrabile.

Încheie cu un raport de maximum 15 rânduri:

- **Ce merge acum**
- **Ce am verificat** și rezultatul real
- **Ce nu am putut verifica**
- **Cum testezi tu**, pas cu pas, pornind de la `bash install.sh`
- **Commituri locale** făcute și câte așteaptă push
- **Probleme găsite, dar nerezolvate**, dacă există
