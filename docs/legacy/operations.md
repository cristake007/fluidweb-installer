# FluidWeb operations

## Production runtime

The official installer deploys published FluidWeb images from GHCR. Production
servers do not need a repository checkout, Git credentials, `rsync`, or a
source-tree marker. The default runtime directory is `/var/www/fluidweb` and
contains generated Compose/configuration files plus `command.sh`.

Use the generated command script for runtime operations:

```bash
sudo /var/www/fluidweb/command.sh status
sudo /var/www/fluidweb/command.sh logs
sudo /var/www/fluidweb/command.sh start
sudo /var/www/fluidweb/command.sh stop
sudo /var/www/fluidweb/command.sh restart
sudo /var/www/fluidweb/command.sh rebuild
```

`start` waits for a successful HTTP health response in HTTP, HTTPS,
Let's Encrypt and external-webserver modes. It fails clearly if readiness is
not reached within the bounded timeout.

## Upgrade

Upgrade pulls the configured image and recreates the running services through
the generated Compose configuration:

```bash
sudo /var/www/fluidweb/command.sh upgrade
```

The command creates a backup before pulling the new image. The shared public
volume is refreshed from the current image whenever the application container
starts, so assets removed from an image do not remain after an upgrade.

## Backup and restore

The installer command retains its Espo-derived backup and restore workflow.
Backups include a PostgreSQL dump, persistent application data, generated
configuration and the installed command script; the live PostgreSQL data
directory is excluded.

Installed extension packages are stored under the persistent application data
tree at `/var/www/html/data/extensions` inside the container. They are therefore
included with persistent application data and are not replaced by an image
upgrade. The current slice exposes an internal registry service only; package
upload/install commands and UI remain future work.

```bash
sudo /var/www/fluidweb/command.sh backup /path/to/backups
sudo /var/www/fluidweb/command.sh restore /path/to/backup.tar.gz
```

Backups can contain secrets, database records, custom metadata and TLS private
material. Store them with appropriately restricted permissions.

## Webserver and certificates

Installer-managed modes provide HTTP, Let's Encrypt HTTPS, and own-certificate
HTTPS. External-webserver mode binds a private HTTP origin (by default
`127.0.0.1:8080`) and leaves public routing and TLS to the host proxy.

Certificate commands such as `cert-generate`, `cert-renew`, `cert-cron-add` and
`cert-cron-remove` apply to Let's Encrypt installations. Run
`command.sh help` for the full installed command surface.

## Development runtime

Local development intentionally continues to use the repository Compose stack:

```bash
cp .env.example .env
docker compose -f compose.yaml -f compose.standalone.yaml --env-file .env up -d --build
```

This stack builds application source with `docker/php/Dockerfile`; it is not the
production deployment mechanism. `compose.host.yaml` and `compose.tls.yaml` are
retained as development overlays.
