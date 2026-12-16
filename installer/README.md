# FluidWeb installer — UI preview

Run from the repository root:

```bash
bash install.sh
```

Use Up/Down to highlight an option in bold using the same terminal color as informational messages, Enter to select, and Esc to go back (or exit from the main menu). Selection stops at the first and last options. The menu updates only changed rows, with no redraw on ignored keys or blocked moves. The header subtitle follows the current screen; no navigation legend is printed. Forms use Enter to accept a value and :back to return. Plain text mode: `bash install.sh --plain`; enter an action name instead of a number. This also applies automatically without a compatible terminal. Set NO_COLOR to disable colors. The interactive interface uses native ANSI terminal sequences and restores the terminal on exit.

System Requirements now performs real, read-only host inventory. Installation and management remain interface prototypes; their instances, configuration values and statuses are illustrative. No instance discovery, daemon operations, sudo, package installation, configuration writes or lifecycle operations are executed. Confirmation screens deliberately do not execute actions.

The active installer uses a single Bash/ANSI UI library and the original color/message helpers. Disconnected Admin Kit actions and their libraries were removed from the working tree; the original import remains available in Git history (adcc9f1) and the admin-kit repository.

Run the preview navigation tests with `bash installer/tests/menu-preview.sh`. The functional contract remains [installation.md](../docs/installation.md).

## Host Nginx and installation flow

Select **Install** from the review screen to enter the installation screen directly in either mode, without a second confirmation. This remains a preview. The domain is requested separately from the local frontend upstream port; Development defaults to fluidweb.localhost and 8080, Production requires a domain and proposes 8081. The host Nginx templates in templates/nginx/ are reference files, not deployed configuration. The HTTP vhost is not a production TLS configuration; TLS and domain resolution are future implementation requirements. No host files are modified. The separate Repair installation action was removed; safe recovery after failures remains a lifecycle requirement.

## Installation progress

The shared UI exposes `ui_progress_init`, `ui_progress_update` and `ui_progress_end`. Interactive terminals with sufficient space display waiting rows and update one status in place; plain or small terminals print successive status lines. The preview simulates all nine stages and shows an explicitly unverified example URL. These functions only render status: the future installer must execute and verify each stage, handle failures, and capture detailed logs before marking real steps OK. Only after a real end-to-end health check may the application URL be reported as verified. No installation or log file creation is performed by this preview.

## System requirements (implemented)

Open System Requirements to run host inventory immediately; Refresh checks repeats it. The same page presents two sections: System Requirements (Linux detection, kernel, architecture, CPU, memory, default runtime filesystem space/access and deferred network/port checks) and Host Dependencies (Docker CLI, Compose plugin, Nginx and deferred daemon verification). Bash and current privilege details remain internal inventory data and are not displayed. FOUND is executable/version detection, not service health or supported-version certification. No privilege elevation or network probes are performed. Resource minimums and supported architectures/distributions remain open; the selected runtime filesystem, network/port conflicts and daemon availability are checked in later stages. Run `bash installer/tests/requirements.sh` for inventory and fixture tests.
