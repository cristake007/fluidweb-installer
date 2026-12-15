# FluidWeb installer — UI preview

Run from the repository root:

```bash
bash install.sh
```

Plain text mode: `bash install.sh --plain`. Set NO_COLOR to disable colors. The interactive interface uses native ANSI terminal sequences and restores the terminal on exit.

This is an interface prototype, not an installer. All instances, configuration values and statuses are illustrative. No discovery, Docker, sudo, package installation, configuration writes or lifecycle operations are executed. Confirmation screens deliberately do not execute actions.

The original Admin Kit libraries and action scripts remain imported for later review. The preview sources only the existing log/menu helpers and the new platform UI. Legacy action scripts are not connected to the menu. Do not execute them directly as FluidWeb operations.

Run the preview navigation tests with `bash installer/tests/menu-preview.sh`. The functional contract remains [installation.md](../docs/installation.md).

## Host Nginx and installation flow

Select **Install** from the review screen to enter the installation screen directly in either mode, without a second confirmation. This remains a preview. The domain is requested separately from the local frontend upstream port; Development defaults to fluidweb.localhost and 8080, Production requires a domain and proposes 8081. The host Nginx templates in templates/nginx/ are reference files, not deployed configuration. The HTTP vhost is not a production TLS configuration; TLS and domain resolution are future implementation requirements. No host files are modified. The separate Repair installation action was removed; safe recovery after failures remains a lifecycle requirement.
