#!/usr/bin/env python3
"""Drive the test VM without a window: start it, run commands in it, type,
take screenshots, stop it. Every command takes the VM's folder (its disk
image, sockets and log live there; any folder, e.g. a scratch one).

  vmctl.py start <dir> [<result>]   boot <result>/bin/run-vm-vm (default
                                    ./result) in the background
  vmctl.py login <dir>              type the password (test) at the lock
                                    (at boot) or the login screen (after
                                    logging out)
  vmctl.py sh    <dir> '<command>' [timeout]
                                    run a shell command on the serial
                                    console as user (logs in the first
                                    time), print its output. The desktop
                                    session's variables (WAYLAND_DISPLAY,
                                    HYPRLAND_INSTANCE_SIGNATURE) are set,
                                    so hyprctl, qs ipc, grim work.
  vmctl.py shot  <dir> <file.png>   screenshot of the VM's screen
  vmctl.py keys  <dir> '<text>'     type text on the VM's screen (\\n = Enter)
  vmctl.py key   <dir> <combo>      one key combo, QEMU names: meta_l-space,
                                    ctrl-alt-t, esc, ret
  vmctl.py mon   <dir> '<command>'  a raw QEMU monitor command
  vmctl.py stop  <dir>              power off (QEMU quit)

The VM boots (splash) to the login screen (greetd + the Quickshell
greeter, the user already chosen); `login` types the password, and the
session starts behind the loading cover (wait ~10 s).
"""
import os, re, socket, subprocess, sys, time

ANSI = re.compile(r"\x1b\[[0-9;?]*[a-zA-Z]")
SESSION = ("export XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1 "
           "HYPRLAND_INSTANCE_SIGNATURE=$(command ls -t /run/user/1000/hypr 2>/dev/null | head -1)")


def connect(d, name, timeout=2.0):
    s = socket.socket(socket.AF_UNIX)
    s.connect(os.path.join(d, name))
    s.settimeout(timeout)
    return s


def mon(d, cmd):
    s = connect(d, "mon.sock")
    time.sleep(0.2)
    try:
        s.recv(65536)  # the monitor's greeting
    except socket.timeout:
        pass
    s.sendall((cmd + "\n").encode())
    time.sleep(0.4)
    try:
        out = s.recv(65536).decode(errors="replace")
    except socket.timeout:
        out = ""
    s.close()
    return ANSI.sub("", out)


def start(d, result="result"):
    os.makedirs(d, exist_ok=True)
    d = os.path.abspath(d)
    run = os.path.join(os.path.abspath(result), "bin", "run-vm-vm")
    env = dict(os.environ,
               NIX_DISK_IMAGE=os.path.join(d, "vm.qcow2"),
               QEMU_OPTS=(f"-display none -vga none -device virtio-vga "
                          f"-monitor unix:{d}/mon.sock,server,nowait "
                          f"-serial unix:{d}/serial.sock,server,nowait"))
    log = open(os.path.join(d, "vm.log"), "ab")
    p = subprocess.Popen([run], env=env, stdout=log, stderr=log,
                         stdin=subprocess.DEVNULL, start_new_session=True)
    open(os.path.join(d, "vm.pid"), "w").write(str(p.pid))
    for _ in range(60):  # wait for QEMU's sockets
        if os.path.exists(os.path.join(d, "serial.sock")):
            break
        time.sleep(0.5)
    print(f"started (pid {p.pid}); log: {d}/vm.log")


KEYS = {" ": "spc", "\n": "ret", "-": "minus", ".": "dot", "/": "slash",
        "_": "shift-minus", ":": "shift-semicolon", "=": "equal",
        "'": "apostrophe", '"': "shift-apostrophe", "|": "shift-backslash",
        ",": "comma", "(": "shift-9", ")": "shift-0", "*": "shift-8",
        "&": "shift-7", ">": "shift-dot", "<": "shift-comma", "$": "shift-4",
        ";": "semicolon", "~": "shift-grave_accent", "#": "shift-3",
        "@": "shift-2", "!": "shift-1", "+": "shift-equal"}


def key(d, combo):
    s = connect(d, "mon.sock")
    s.sendall(f"sendkey {combo}\n".encode())
    time.sleep(0.06)
    s.close()


def keys(d, text):
    for ch in text.encode().decode("unicode_escape"):
        key(d, KEYS.get(ch) or (f"shift-{ch.lower()}" if ch.isupper() else ch))


def sh(d, cmd, timeout=60):
    s = connect(d, "serial.sock", 0.5)
    buf = ""

    def read(until, t):
        nonlocal buf
        end = time.time() + t
        while time.time() < end:
            try:
                buf += s.recv(65536).decode(errors="replace")
            except socket.timeout:
                pass
            if re.search(until, buf):
                return True
        return False

    s.sendall(b"\n")
    read(r"(login: |READY> )", 10)
    if "READY> " not in buf[-200:]:  # not logged in yet on the console
        if "login: " in buf[-200:]:
            s.sendall(b"user\n"); read("Password:", 10)
            s.sendall(b"test\n"); time.sleep(3)
        s.sendall(b"exec bash --norc --noprofile\n"); time.sleep(1)
        s.sendall(b"PS1='READY> '; stty -echo cols 250\n"); read("READY> ", 10)
    buf = ""
    s.sendall(f"{SESSION}; {cmd}; echo __DONE__\n".encode())
    if not read("__DONE__", timeout):
        print("(timed out; the command may still be running)", file=sys.stderr)
    out = buf.split("__DONE__")[0]
    print(ANSI.sub("", out).replace("READY> ", "").strip())


def shot(d, out):
    out = os.path.abspath(out)
    mon(d, f"screendump {out} -f png")
    time.sleep(0.5)
    print(out if os.path.exists(out) else "screendump failed")


def stop(d, wait=60):
    """Quit QEMU and wait until it has exited: starting another VM on the
    same disk image while the old one still runs would corrupt it."""
    try:
        pid = int(open(os.path.join(d, "vm.pid")).read())
    except (OSError, ValueError):
        pid = None
    try:
        mon(d, "quit")
    except OSError:
        pass  # no monitor socket: not running
    for _ in range(wait * 2):
        if pid is None or not os.path.exists(f"/proc/{pid}"):
            print("stopped")
            return
        time.sleep(0.5)
    sys.exit(f"still running after {wait} s (pid {pid})")


def main(a):
    if len(a) < 3:
        sys.exit(__doc__)
    mode, d = a[1], a[2]
    if mode == "start":
        start(d, a[3] if len(a) > 3 else "result")
    elif mode == "login":
        keys(d, "test\n")
    elif mode == "sh":
        sh(d, a[3], int(a[4]) if len(a) > 4 else 60)
    elif mode == "shot":
        shot(d, a[3])
    elif mode == "keys":
        keys(d, a[3])
    elif mode == "key":
        key(d, a[3])
    elif mode == "mon":
        print(mon(d, a[3]))
    elif mode == "stop":
        stop(d)
    else:
        sys.exit(__doc__)


main(sys.argv)
