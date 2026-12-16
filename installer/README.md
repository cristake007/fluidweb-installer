# FluidWeb installer — foundation

> **Java transition (2026-12-16):** [Runtime and distribution](../docs/runtime-distribution.md) supersedes the PHP/Composer/FastCGI backend target. This README still records the installer code as it exists before the Java adaptation. The PHP backend provisioning instructions below are historical implementation details, not the next implementation contract. PostgreSQL, instance management, menu and safety requirements remain. Do not initialize a new Symfony workspace. The next task adapts the installer to Maven/Open Liberty and HTTP loopback.

Run from the repository root:

```bash
bash install.sh
```

Use Up/Down to highlight an option in bold using the same terminal color as informational messages, Enter to select, and Esc to go back (or exit from the main menu). Selection stops at the first and last options. The menu updates only changed rows, with no redraw on ignored keys or blocked moves. The header subtitle follows the current screen; no navigation legend is printed. Forms use Enter to accept a value and :back to return. Plain text mode: `bash install.sh --plain`; enter an action name instead of a number. This also applies automatically without a compatible terminal. Set NO_COLOR to disable colors. The interactive interface uses native ANSI terminal sequences and restores the terminal on exit.

System Requirements performs read-only host checks; automatic package preparation runs only during a new installation. Install prepares private instance configuration and secrets, starts PostgreSQL and validates connectivity. Management discovers real instances and supports DB-only Clean reinstall. Other lifecycle actions remain unimplemented.

The active installer uses a single Bash/ANSI UI library and the original color/message helpers. Disconnected Admin Kit actions and their libraries were removed from the working tree; the original import remains available in Git history (adcc9f1) and the admin-kit repository.

Run the preview navigation tests with `bash installer/tests/menu-preview.sh`. The functional contract remains [installation.md](../docs/installation.md).

## Host Nginx and installation flow

Select **Install** from the review screen to enter the installation screen directly in either mode, without a second confirmation. The original increment prepared configuration only; current Install also provisions PostgreSQL. The domain is requested separately from the local frontend upstream port; Development defaults to fluidweb.localhost and 8080, Production requires a domain and proposes 8081. The host Nginx templates in templates/nginx/ are reference files, not deployed configuration. The HTTP vhost is not a production TLS configuration; TLS and domain resolution are future implementation requirements. No Nginx files are modified. The separate Repair installation action was removed; safe recovery after failures remains a lifecycle requirement.

## Installation progress

The shared UI exposes `ui_progress_init`, `ui_progress_update` and `ui_progress_end`. Interactive terminals with sufficient space display waiting rows and update one status in place; plain or small terminals print successive status lines. The real preparation flow marks only completed checks and configuration OK. Remaining deployment stages stay WAITING; no application URL is reported as verified. These functions only render status: the future installer must execute and verify each stage, handle failures, and capture detailed logs before marking real steps OK. Only after a real end-to-end health check may the application URL be reported as verified. No service installation or log file creation is performed in this increment.

## System requirements (implemented)

Open System Requirements to run host inventory immediately; Refresh checks repeats it. The same page presents System Requirements and Host Dependencies, including actual local TCP listener checks and a read-only Docker daemon probe. Bash and privileges are internal. Resource minimums and supported architecture/version policies are open. Run `bash installer/tests/requirements.sh` for inventory and fixture tests.

## Instance configuration (initial implementation)

System Requirements checks local TCP listeners on 80/443 (shared host ports) and 8080/8081 (default upstreams), and queries the local system Docker daemon without sudo. A permission failure during Install offers explicit interactive sudo consent; sudo owns password entry. No group membership is modified. Only the local system socket is supported in this increment; remote contexts/rootless sockets are not selected automatically. Originally missing Docker or Compose blocked preparation. The Host Dependencies increment below now handles missing packages with explicit approval.

Install now validates Linux, the selected upstream port (1024–65535), domain and new runtime path outside Git worktrees. For custom runtime paths, the parent must already exist, be canonical (no symlink traversal) and allow creation of the target, or the target must already be a user-owned empty directory. The standard /opt/fluidweb/<instance-name> path supports a missing or root-owned nonwritable parent under a root-controlled hierarchy: after Install and explicit sudo consent, create the base if absent and create only the new instance directory with mode 0700 and the current user's UID/GID. Existing directories are never taken over through sudo; the parent ownership is unchanged. The rest of the configuration runs as the invoking user. A new instance directory or an existing empty directory owned by the current user is accepted. Nonempty directories, including hidden files and subdirectories, are refused without overwriting data. Existing empty directories are secured to mode 0700 only after Install. Other instance directories under the parent are not affected. The permitted path format is absolute and uses letters, digits, dot, underscore, hyphen and slash. Invalid configuration returns to the form without changing the host. It creates a private directory (0700), instance.conf (0600) and two separate random secret files (0600), without starting services or changing Nginx. Partial state is preserved on failure. No successful application URL is reported before actual deployment. Nginx domain conflicts, Docker resource ownership, exact supported versions, TLS, and service installation remain open. Local TCP listener results are advisory, not a reservation. Run `bash installer/tests/instance-config.sh` as well as the existing tests.

## Automatic upstream suggestion and cancellation

New installation probes the local TCP listeners immediately before prompting for an upstream port. It prefers 8080 in Development and 8081 in Production, searches at most 100 consecutive candidates, and permits manual entry if no candidate can be verified. No persistent free-port cache is used. A candidate is not a reservation; the selected port is revalidated before writing configuration. Prepared but stopped instances are not yet considered in port allocation. Ctrl+C cancels the foreground new-installation flow and returns to the main menu with `Installation canceled.`; the parent owns terminal restoration. Cancellation does not delete any already-created runtime files. Root-menu Ctrl+C still exits.

The System Requirements screen groups the same checks under System, Resources, Network & Ports and Host Dependencies, using a common aligned status renderer.

## PostgreSQL infrastructure

Install now starts only the `db` service from the runtime copy of the root `compose.yaml`. The official image is version-pinned to `postgres:18.7-trixie` (not a digest pin). The persistent Compose volume mounts `/var/lib/postgresql` as required by PostgreSQL 18; port 5432 is not published to the host. The bootstrap postgres administrator has a separate random secret; the `fluidweb` login owns database `fluidweb` without superuser, role creation, database creation or replication privileges. The application uses `db:5432` on the Compose network. No application tables, migrations or application administrator are created. The future web setup wizard will initialize the application separately. A health check and authenticated TCP query must both succeed before `database.ready` is written. `instance.conf` remains `STATE=prepared`, not installed. Runtime files and resources are preserved on failure; `database.log` contains startup diagnostics without the role password. Existing Docker project resources and nonempty directories are refused. Automatic resume and lifecycle, concurrent project locking, and image digest pinning remain open. Sudo mode uses the previously approved local Docker access noninteractively; expired authorization fails safely. Tests use a Docker stub; PostgreSQL startup has been verified on the product owner's Docker host.

## Clean reinstall v1 (database stage)

The runtime `.env` contains the exact `POSTGRES_IMAGE=postgres:18.7-trixie` selection; the installer passes it explicitly to Compose. Instance identity and connection metadata remain in `instance.conf`, and passwords remain separate files under `secrets/`. Manage Installations discovers real instances under `/opt/fluidweb`; an alternate canonical runtime directory whose basename matches the recorded instance name can also be selected. Clean reinstall is limited to Development, prepared metadata and the known database-only Compose configuration. After verifying the project, container identity, volume and network ownership, it requires typing the exact instance name. It recreates the database and replaces only database-generated files (`compose.yaml`, `.env`, `database.log`, `database.ready`), preserving `instance.conf`, existing secrets, source files and other projects. The old database-only template without `.env` is recognized. If no resources remain, the same path can retry the database installation; orphaned or unverifiable resources are refused. No global pruning, Production reset or automatic recovery is implemented. Do not run competing Docker/installer operations during reset; cross-process locking remains open. Test coverage uses Docker stubs; PostgreSQL installation/reset has been validated on the product owner's Docker host.

## Next increment — Backend

Accepted topology and versions: [Runtime and distribution](../docs/runtime-distribution.md). Use `backend/` and service `backend` for Development; Production service `fluidweb` uses the single release image. PostgreSQL and DB-only Clean reinstall remain supported. Backend integration must preserve existing DB-only runtime compatibility, use a locked Symfony Skeleton workspace and prove readiness before marking Backend OK. No application migrations or manager implementation in this increment.

## Development backend increment

The installer now calls the backend provisioning step directly after PostgreSQL. No manual Docker commands are required. The initial Development installation creates the Symfony workspace and lockfiles via Composer/Flex if no composer.lock is present; later installations use composer install. PHP-FPM uses a per-instance local socket. A successful backend stage requires a healthy FPM socket, Symfony console and authenticated DBAL connection. Nginx and HTTP routing are not yet implemented. Production remains at the database stage until a release image is available.

Clean reinstall is the full application reinstall action, implemented incrementally as infrastructure stages become available. DB-only was the previous test increment, not a separate permanent reset feature. Existing verified DB-only instances can use Clean reinstall to exercise the new backend stage. The current reset recognizes the known backend configuration and verified container identity. It preserves instance configuration, secrets, source and dependency caches. Frontend and future application resources must be included as those stages are implemented. The new backend integration has not been run on a Docker host yet.

The backend overlay uses a separate generated `backend.env` for non-secret paths and the development UID/GID, so Compose can resolve them even when Docker requires sudo. The root database `.env` remains unchanged.

## Host Dependencies — automatic package installation

System Requirements remains read-only. New Installation plans missing packages and requests explicit approval before invoking APT. Initial automatic package support is Debian 13 and Ubuntu 24.04/26.04; existing hosts with compatible dependencies can continue without package installation. Use configured signed distribution repositories for new Docker installations (docker.io plus the distribution-specific Compose plugin, and Buildx for Development). Existing Docker CE uses its configured package source for missing plugins. Unknown origins are refused; no repository/key changes, package removal, general upgrade, Docker group change or restart of an existing daemon. Missing Nginx is not installed if port 80 or 443 is occupied or uncheckable. A new Docker daemon is started; existing unavailable daemons require administrator diagnosis. Initial minimum baseline: Docker Engine 24.0, Compose 2.24, working host Nginx and Buildx in Development. Check actual versions after installation with the selected Docker access mode. New packages may start their services through package scripts. Test with `bash installer/tests/host-dependencies.sh`; real clean-host APT installation must be validated separately. Nginx vhost configuration is a later stage.

## Operation logs

The installer displays progress and status in one terminal column. Detailed operation logs remain in their normal files (including database.log, backend.log and host-dependency logs). Failures retain the existing diagnostics and log paths. No temporary session journal or sidebar is created.

## Menu structure — approved refactor

The root entry point remains `bash install.sh`. `admin_menu.sh` loads libraries and menu modules, parses arguments, and owns terminal setup/cleanup. It does not contain page implementations.

| File | Responsibility |
|---|---|
| menus/main.sh | Root navigation and cancellation notice |
| menus/configuration.sh | New installation environment, configuration form and review |
| menus/installation.sh | Interactive approvals, installation stages and interrupt handling shared with management |
| menus/requirements.sh | System Requirements page |
| menus/management.sh | Instance discovery/selection, management and Clean reinstall confirmation |
| lib/ | Existing UI components and actual operations |
| templates/ and tests/ | Runtime configuration and regression tests |

Menu modules are sourced, not separate processes. The existing installation subprocess boundary, terminal traps, action IDs, prompts, validation and operation ordering are unchanged. Add new pages to the appropriate module; do not put Docker or database implementations in menus. The Java backend migration remains a separate task. No empty frontend provisioning library is introduced before that stage exists.

Regression entry point: `bash installer/tests/menu-preview.sh` (includes syntax checks for all menu and library scripts). Run the remaining installer tests and verify the terminal on a real host before declaring the refactor accepted.

### Root and standard-user operation (Java transition)

Both host invocation modes are required. No extra host account is mandatory. Root uses direct privileged operations; a standard user uses approved sudo only when necessary. Container runtime identity is independent of host operator identity. Preserve ownership, secret permissions, resource checks and destructive confirmations. Java/Maven/Node remain Docker-only. The current transitional PHP backend explicitly refuses UID 0; this is a known blocker to be removed by the Java backend replacement, not a supported PHP root mode. Test actual Development install and Clean reinstall in both modes before marking the requirement complete. See [installation contract](../docs/installation.md).

## Java backend increment — root and standard-user support

The active backend provisioning now builds a Java 21/Maven/Open Liberty Development container, selects a separate HTTP loopback port (9080–9179, excluding frontend), and verifies real HTTP/JDBC readiness. The former UID 0 rejection is removed. The Java process never runs as UID 0; the container bootstrap uses privileged access only to prepare dedicated mounts and a private temporary secret, then drops privileges. Host source permissions and original secret permissions are unchanged. Cache/build data live under backend-work, whose private parent remains owned by the operator. The original source must be readable by the runtime identity. No host toolchain is installed.

Existing DB-only installations can use the normal verified Clean reinstall action; it deletes Development DB data after explicit confirmation and then provisions Java. The exact old PHP Compose overlay is recognized only for safe cleanup. No migration of existing business data or production deployment is claimed. Docker stub and CI tests are evidence only after execution; real host install and hot reload remain to be verified.

### Shared installation progress

Database and Backend use the same milestone observer in `lib/progress.sh` and the existing row renderer in `lib/ui.sh`. Operations report completed/total steps through an optional callback; the shared helper calculates the percentage. `ui_progress_capture` starts the row at 0% and keeps diagnostics separate from display. New installation and Clean reinstall use the same mechanism. During Clean reinstall the database row stays at 0% until preparation of the new database begins. Frontend and later stages can use this contract when implemented. Percentages describe completed milestones, not estimated time or bytes downloaded. No additional CI or test suite is introduced.

### Existing-instance lifecycle

Manage Installations now reads live Docker container states for the selected instance. Start, Stop and Restart operate only on existing containers verified by the shared project/volume/network ownership checks. Start waits for Database health before Backend health; Stop reverses the order; Restart is Stop followed by Start. Database-only instances remain manageable, with Backend reported as not provisioned. Neither containers nor volumes are recreated, no image is rebuilt, and configuration and secrets remain unchanged. Production currently supports existing database infrastructure only. Missing or foreign resources are refused; failures preserve state and report the current status. Root and standard users follow the existing Docker access contract. The status is infrastructure status, not a complete platform health check. Frontend and Nginx will be incorporated when those services exist. Other management actions are unchanged. Real host verification remains open.

The instance management menu does not expose a separate read-only Configuration preview. `instance.conf` and other runtime configuration files remain required and unchanged; the New Installation configuration form is retained.

## Development end-to-end installation

New Installation and Clean reinstall provision PostgreSQL, Java/Open Liberty, the original Angular CLI welcome page, a host Nginx virtual host, and a final host-network HTTP check of both the Angular entry page and the Java/JDBC readiness API. Enter a DNS name or VPS IPv4 address for Development; Nginx listens on port 80. Backend and frontend ports bind only to 127.0.0.1, and PostgreSQL has no host port. External access depends on DNS and host/provider firewall; the installer does not change firewall rules. This public HTTP Development endpoint is for temporary testing, not a secured production deployment.

The native Angular workspace and lockfile are generated in Docker on first installation and must be committed after successful initialization. Source and public assets plus Angular/TypeScript configuration are bind-mounted from the host; Angular watches source changes with polling. Node/npm and node_modules stay in Docker; dependency changes require image rebuild. NG-ZORRO, Native Federation, web setup wizard, TLS and Production deployment remain separate. Existing instance domain/IP is retained during Clean reinstall; use New installation for a different address. Start/Stop/Restart now include Frontend; Nginx is a shared host service and is not stopped. Clean reinstall preserves the managed vhost snapshot for safe replacement, deletes development DB data after confirmation and preserves source/configuration/secrets. Existing test fixtures may need updating after implementation; no new CI is added. Real server/browser verification remains open.

## Uninstall

Manage Installations > Uninstall permanently removes the verified instance's Nginx vhost, containers, database volume, network, runtime directory, configuration, logs and secrets. Type the exact instance name to approve. The optional full removal is offered only when the checkout safety checks succeed before displaying the menu; otherwise only instance removal and Cancel are available. Full removal deletes the current source checkout (including Git history, uncommitted changes and untracked files) only after typing its canonical path, checking that it is the actual standalone checkout, checking other standard-location instances, host mounts and bind mounts of other local Docker containers, and rechecking after instance removal. Custom-path unprovisioned instances cannot be comprehensively discovered; the operator must confirm that they do not depend on the checkout. The installer exits after successful source removal. Shared images, host packages and the shared Nginx service remain. Unrecognized or orphaned resources are refused; failures can leave a partially removed instance for manual inspection. Do not run competing Docker or installer operations. Real-host validation is outstanding; no new CI is added.

## Fixed Development and Production slots

The supported installer creates and manages at most one Development and one Production installation per host: `fluidweb-dev` at `/opt/fluidweb/fluidweb-dev`, and `fluidweb-prod` at `/opt/fluidweb/fluidweb-prod`. These names also identify the Compose projects. Name and path selection and arbitrary-instance management are removed. A populated or otherwise invalid slot is refused; existing Docker conflict checks remain. Domain/IP and local upstream port settings remain configurable. The management screen reports both slots and offers actions only for verified configured slots. Legacy arbitrary instances are not automatically deleted, renamed, or adopted; use the previous installer revision to explicitly uninstall them before switching. Earlier descriptions of custom paths are historical. The source checkout safety checks still account for other standard-path instances and mounts. Production is still database-only. No new CI or tests are added; host verification remains open.

## Development access selection

Before selecting the upstream port, choose Localhost or Public IP. Localhost uses `http://127.0.0.1/` and a server-level Nginx allow-loopback/deny-all policy; the shared host listener is not changed. Public IP queries https://api.ipify.org over HTTPS using an existing curl or wget, with a bounded timeout and IPv4 validation. Detection failure returns to configuration without provisioning. No manual IP entry is required. The selected address is persisted as DOMAIN in instance.conf and used for Angular allowed-hosts, Nginx server_name and the reported URL. Public IP is the observed outbound address, not proof of inbound connectivity; NAT, firewall and provider rules remain external. Production retains its domain field and DB-only implementation. Existing instances keep their stored address; no implicit changes or destructive migration are made. Legacy .localhost vhosts receive the local-only policy when regenerated. No additional CI or tests are added.

The final installation report uses the existing ANSI palette and aligned sections for installation details, application access, configuration/log paths, and next steps. New installation and Clean reinstall share the Development report. Production reports database preparation only; successful infrastructure checks do not imply that the application schema is initialized or that external network access is verified. Progress and provisioning behavior remain unchanged.

## View logs

Manage installations > View logs separates per-instance installation logs (database, backend, frontend and Nginx provisioning) from Docker container logs (database, backend and frontend). The current database-only Production slot offers database logs only. Installation files are fixed names, owner-checked and never sourced; Docker logs require the verified container identity and existing Docker access contract. The viewer shows the last 100 lines; Docker logs additionally support a foreground live stream with timestamps and Ctrl+C to return. The normal terminal buffer is used temporarily for scrollback, then the ANSI menu is restored. ASCII control characters in log output are stripped; log contents are not otherwise redacted. Missing logs and unavailable containers report errors without changing infrastructure. No separate session log, log service, or new host dependency is introduced. Real-terminal verification remains open; no new tests or CI changes.

## Health check

Manage installations > Health check verifies the selected slot and Docker resource ownership, reports container health, executes authenticated read-only SQL with the application role (password passed on stdin and never displayed), checks Java liveness and JDBC readiness, checks the Angular HTTP entry page, checks host Nginx service and managed vhost, and probes the frontend and API through the configured virtual host. Checks continue independently after failures. Missing services are marked SKIPPED, starting/restarting or unchecked containers WARNING, failures FAILED. Only all successful checks produce PASSED. The database-only Production slot reports the application as not provisioned. The host HTTP client is preferred; if curl is missing, the existing disposable Node HTTP probe uses only the local image without pulling. No repair, service restart, schema modifications, or external reachability tests are performed. The result can be refreshed from the menu. Browser rendering and application schema are outside the current infrastructure check. No new tests or CI changes; host verification remains open.
