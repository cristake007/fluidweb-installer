# FluidWeb installer — UI preview

Run from the repository root:

```bash
bash install.sh
```

Plain text mode: `bash install.sh --plain`. Set NO_COLOR to disable colors. The interactive interface uses native ANSI terminal sequences and restores the terminal on exit.

This is an interface prototype, not an installer. All instances, configuration values and statuses are illustrative. No discovery, Docker, sudo, package installation, configuration writes or lifecycle operations are executed. Confirmation screens deliberately do not execute actions.

The original Admin Kit libraries and action scripts remain imported for later review. The preview sources only the existing log/menu helpers and the new platform UI. Legacy action scripts are not connected to the menu. Do not execute them directly as FluidWeb operations.

Run the preview navigation tests with `bash installer/tests/menu-preview.sh`. The functional contract remains [installation.md](../docs/installation.md).
