# Installer screen regression contract

## Required before any UI change

Run `bash scripts/tests/menu-preview.sh` before publishing a change. The existing installer workflow runs this fast screen suite on pushes to dev and PRs. Real Docker tests remain manual; no real host resources are used by the screen suite. A failing screen test blocks acceptance. GitHub branch-protection rules are not configured by this change.

The test suite uses real Bash menu functions, input parsing, action IDs, and terminal key handling. Infrastructure calls are replaced by deterministic fixtures; passing a menu test is not evidence that Docker, Nginx, backup or restore work on a real machine.

## Screen coverage inventory

| Screen | Current regression coverage |
| --- | --- |
| Main | entries and Exit |
| Environment | choices and Back |
| Development configuration | editable name and runtime path, local/public access, port override, invalid/busy port, Edit and Back; actual arguments sent to install |
| Production configuration | editable name, runtime path, domain, port, review and install arguments |
| Management overview | absent and configured slots, open instance, Back |
| Instance menu | action labels and Start/Stop/Restart dispatch |
| Log viewer | installation/container, recent/live and return |
| Health | Production incomplete report and refresh |
| Backup and restore | list, create, verify, canceled destructive confirmation |
| Update | history, pre-check guard, available changes, cancellation; Production: check, up to date, unfinished installation, install, failure and cancellation |
| Reset password | confirm, Cancel, missing account with create and Cancel, old image without the command, failure (`scripts/tests/admin.sh`) |
| Clean reinstall | wrong confirmation blocks mutation |
| Uninstall | wrong confirmation blocks mutation |
| Orphan recovery | cancellation blocks mutation |
| Requirements | sections and refresh |
| ANSI primitives | arrow/ESC decoder, selection, boundaries, redraw and progress transitions |

## Additional regression scenarios

The screen suite sources private fixtures for management operations and installation stages. It checks custom identity and exact management arguments, confirmed and canceled destructive actions, successful and failed operations, stage diagnostics, both installation summaries, and Development health results. The configuration cases include malformed inputs, unavailable ports, custom runtime parents, and Edit with public access selected.

The mandatory runner also executes `scripts/tests/terminal.py` with Python's standard-library pseudo-terminal. It drives the main menu, Development configuration, Review and Escape, clean reinstall cancellation, first-use backup storage and the Production package-installation flow. It checks the alternate buffer sequences and counts calls to an executable sudo fixture.

Run `bash scripts/tests/instance-config.sh` for registry compatibility, persistence and release. It exercises the real slot logic with private records and a fixture for privileged writes and file ownership. Every fixture runtime needs a temporary parent outside Git worktrees.

## Remaining integration coverage

Real Docker builds, Nginx reloads, privileged filesystem ownership, package installation, live stream interrupts, and database export/restore require independent host verification. The PTY checks selected full-page flows. Terminal resizing, different emulators and signal delivery during long-running operations still need manual verification.

For a new screen or field, exercise the actual selector, validate the selected values at the operation boundary, and assert that Cancel or Back prevents the operation.
