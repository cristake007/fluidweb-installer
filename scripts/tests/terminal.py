"""Drive Bash's ANSI form and privilege selector over a real pseudo-terminal."""
import fcntl
import os
import pty
import select
import subprocess
import termios
import time
from pathlib import Path

root = Path(__file__).resolve().parents[2]
master, slave = pty.openpty()
script = '''
source scripts/tests/fixtures/screen.sh
ui_begin
main
source "$SCRIPT_DIR/menus/installation.sh"
mkdir "$fixture/bin"
# sudo -v records an approval; sudo -n works only while one exists.
printf '#!/bin/sh\ncase "$1" in\n-v) echo "SUDO_CALL:$*"; : > "$TICKET" ;;\n-n) [ -f "$TICKET" ] || exit 1; echo "SUDO_CALL:$*" ;;\n*) echo "SUDO_CALL:$*" ;;\nesac\n' > "$fixture/bin/sudo"
chmod +x "$fixture/bin/sudo"
export PATH="$fixture/bin:$PATH" TICKET="$fixture/sudo-ticket"
source "$SCRIPT_DIR/lib/docker.sh"
source "$SCRIPT_DIR/lib/lifecycle.sh"
docker_access_probe() { [[ "$1" == sudo ]] || return 2; [[ -f "$TICKET" ]]; }
clean_reinstall_action terminal-dev "$fixture/terminal-dev" Development
echo "ACCESS:$DOCKER_ACCESS"
rm -f -- "$TICKET"
backup_storage() { [[ -f "$fixture/storage" ]]; }
backup_prepare_storage() { touch "$fixture/storage"; }
instance_backup_action terminal-dev "$fixture/terminal-dev" Development
logs_stream() {
  if [[ "$6" == live ]]; then echo LIVE-LINE; sleep 30; return; fi
  for i in {1..99}; do echo "log-line-$i."; done; printf 'x%.0s' {1..100}; echo END
}
logs_open_view terminal-dev "$fixture/terminal-dev" Development container backend recent
logs_open_view terminal-dev "$fixture/terminal-dev" Development container backend live
echo LOGS-CLOSED
host_dependencies_plan() { echo nginx; }
host_dependencies_install() { [[ "$1:$2" == Production:nginx ]]; }
host_dependencies_validate() { [[ "$1:$2" == Production:sudo ]]; }
instance_slot_file() { echo "$fixture/registry"; }
instance_slot_register() { return 0; }
database_check_project() { return 0; }
database_install() { return 0; }
production_install() { return 0; }
nginx_install() { return 0; }
platform_production_health_check() { return 0; }
mktemp() { command mktemp "$fixture/package.XXXXXXXX"; }
installation_prepare Production terminal-prod "$fixture/terminal-prod" app.example.com 8124
# Manage asks once; refusing keeps a usable menu with a clear status.
sudo_keepalive_stop
rm -f -- "$TICKET"
lifecycle_verified_ids() { echo absent; }
manage_docker_approval
echo "STATUS:$(lifecycle_status terminal-dev "$fixture/terminal-dev" Development)"
manage_docker_approval
echo "STATUS:$(lifecycle_status terminal-dev "$fixture/terminal-dev" Development)"
sudo_keepalive_stop
ui_end
'''


def own_terminal():
    # Ctrl+C reaches only a process whose controlling terminal this is.
    os.setsid()
    fcntl.ioctl(0, termios.TIOCSCTTY, 0)


process = subprocess.Popen(
    ["bash", "-c", script], cwd=root, stdin=slave, stdout=slave, stderr=slave,
    env={**os.environ, "TERM": "xterm", "FLUIDWEB_PLAIN": "0"},
    preexec_fn=own_terminal,
)
os.close(slave)
pending = b""
transcript = bytearray()


def expect(marker, keys=None):
    global pending
    deadline = time.monotonic() + 5
    while marker not in pending:
        timeout = deadline - time.monotonic()
        if timeout <= 0 or not select.select([master], [], [], timeout)[0]:
            raise AssertionError(f"Missing {marker!r} after {pending[-400:]!r}")
        data = os.read(master, 8192)
        pending += data
        transcript.extend(data)
    pending = pending.split(marker, 1)[1]
    if keys is not None:
        os.write(master, keys)


try:
    expect(b"\x1b[?1049h")
    expect(b"> New installation", b"\n")
    # A pasted block must not select a menu entry or answer later questions.
    paste = b"INSTALLATION COMPLETE\nUsername: admin\n\nCopy it now.\n/opt/x\nlast line"
    expect(b"> Development", paste)
    time.sleep(0.5)
    os.write(master, b"\n")
    expect(b"Instance name [fluidweb-dev]", paste)
    expect(b"More than one line was pasted.")
    expect(b"Instance name [fluidweb-dev]", b"terminal-dev\n")
    expect(b"/terminal-dev]", b"\n")
    expect(b"> Localhost", b"\n")
    expect(b"upstream port [8080]", b"8123\n")
    expect(b"Development / Review")
    expect(b"127.0.0.1:8123")
    expect(b"> Install", b"\x1b")
    expect(b"> New installation", b"\x1b")
    expect(b"Approve sudo for Docker and Nginx.")
    expect(b"> Cancel", b"\x1b[A\n")
    expect(b"Type terminal-dev to confirm", b"wrong\n")
    expect(b"Clean reinstall canceled.")
    expect(b"Press Enter to continue", b"\n")
    expect(b"ACCESS:sudo")
    expect(b"> Back", b"\x1b[A" * 5 + b"\n")
    expect(b"Approve sudo for Docker and backup storage.")
    expect(b"> Cancel", b"\x1b[A\n")
    expect(b"Create backup: completed.")
    expect(b"Press Enter to continue", b"\n")
    expect(b"> Back", b"\x1b")
    # Logs open at the end, scroll inside the installer and Ctrl+C ends live logs.
    expect(b"Last 100 lines")
    expect(b"log-line-99.")
    expect(b"END")
    expect(b"Enter: back", b"\x1b[5~")
    expect(b"log-line-70.")
    expect(b"Enter: back", b"\x1b[5~" * 8)
    expect(b"log-line-1.")
    time.sleep(0.5)
    os.write(master, b"\n")
    expect(b"LIVE-LINE")
    time.sleep(0.5)  # Let the simulated stream start before interrupting it.
    os.write(master, b"\x03")
    expect(b"LOGS-CLOSED")
    expect(b"Installation / Host Dependencies")
    expect(b"> Cancel", b"\x1b[A\n")
    expect(b"ALPHA APPLICATION READY")
    expect(b"Press Enter to continue", b"\n")
    expect(b"Docker on this server requires sudo approval.")
    expect(b"> Approve sudo", b"\x1b[B\n")
    expect(b"STATUS:Unknown (sudo approval required for Docker)")
    expect(b"> Approve sudo", b"\n")
    expect(b"STATUS:Not provisioned")
    expect(b"\x1b[?1049l")
    assert process.wait(timeout=5) == 0
    assert transcript.count(b"SUDO_CALL:") == transcript.count(b"SUDO_CALL:-v") == 3 + (os.geteuid() != 0)
    assert transcript.count(b"Approve sudo for") == 2
    assert b"Prepare backup storage with sudo" not in transcript
    assert b"INSTALL_ARGS:" not in transcript
    # The installer screen is left only once, at the end.
    assert transcript.count(b"\x1b[?1049l") == 1
finally:
    process.kill()
    process.wait()
    os.close(master)
