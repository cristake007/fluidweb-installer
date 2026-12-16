# Installer screen regression contract

## Required before any UI change

Run `bash scripts/tests/menu-preview.sh` before publishing a change. The existing installer workflow runs this fast screen suite on pushes to dev and PRs. Real Docker tests remain manual; no real host resources are used by the screen suite. A failing screen test blocks acceptance. GitHub branch-protection rules are not configured by this change.

The test suite uses real Bash menu functions, input parsing, action IDs, and terminal key handling. Infrastructure calls are replaced by deterministic fixtures; passing a menu test is not evidence that Docker, Nginx, backup or restore work on a real machine.

## Screen coverage inventory

| Screen | Current regression coverage |
| --- | --- |
| Main | entries and Exit |
| Environment | choices and Back |
| Development configuration | runtime path, local/public access, port override, invalid/busy port, Edit and Back; actual arguments sent to install |
| Production configuration | runtime path, domain, port, review and install arguments |
| Management overview | absent and configured slots, open instance, Back |
| Instance menu | action labels and Start/Stop/Restart dispatch |
| Log viewer | installation/container, recent/live and return |
| Health | Production incomplete report and refresh |
| Backup and restore | list, create, verify, canceled destructive confirmation |
| Update | history, pre-check guard, available changes, cancellation and Production limitation |
| Clean reinstall | wrong confirmation blocks mutation |
| Uninstall | wrong confirmation blocks mutation |
| Orphan recovery | cancellation blocks mutation |
| Requirements | sections and refresh |
| ANSI primitives | arrow/ESC decoder, selection, boundaries, redraw and progress transitions |

## Open acceptance criteria — not covered/passed

- Restore an editable **instance name**, with defaults `fluidweb-dev` and `fluidweb-prod`. The current code hardcodes those identifiers. This is a genuine missing field, not a cosmetic change: the registry, Compose project, backup storage and orphan identification must be consistent. Keep one slot per environment unless explicitly changed. Test custom identity and exact persisted name/path, then all management dispatch and cleanup. Do not mark accepted until implemented and tested.
- Confirm successful and failed operations (including UI summaries), confirmation/cancel and error paths for each operation. Cover real sudo approval count through a terminal fixture, full ANSI pages in PTY, and host-level integration independently.
- Verify the port prompt and custom runtime interactively on the actual terminal; the plain-mode test verifies the shared input contract, not full terminal rendering.

For a new screen or field, add a scenario that fails if the field is removed, if an entered value is ignored, or if Back invokes a mutation. Do not adapt a test merely to make unintended UI changes pass. Do not claim every screen/branch is covered just because this inventory exists.
