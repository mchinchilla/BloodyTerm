"""Tries an installed BloodyTerm on Linux, on a virtual screen. For a throwaway machine: it adds a user and an SSH server.
   python3 scripts/linux-test.py SHOTS [PROGRAM]     leaves the screenshots in SHOTS; PROGRAM is `bloodyterm` if it is not said
Needs sudo without a password and: xvfb openbox xdotool x11-utils imagemagick mesa-vulkan-drivers thunar xclip openssh-server dbus gnome-keyring libsecret-tools"""
import json, os, pwd, secrets, shutil, subprocess, sys, tempfile, time
from pathlib import Path

if "DBUS_SESSION_BUS_ADDRESS" not in os.environ or os.environ.get("BT_TRIAL") != "1":
    # A session of its own, so the keyring of whoever runs this is not touched.
    os.execvpe("dbus-run-session", ["dbus-run-session", "--", sys.executable, *sys.argv], {**os.environ, "BT_TRIAL": "1"})

here = Path(__file__).resolve().parent
shots = Path(sys.argv[1]).resolve()
shots.mkdir(parents=True, exist_ok=True)
program = sys.argv[2] if len(sys.argv) > 2 else "bloodyterm"
tmp = Path(tempfile.mkdtemp(prefix="bt-trial-"))
home = tmp / "home"
data = tmp / "data & más"
started = []
env = {**os.environ, "DISPLAY": ":97", "HOME": str(home), "BLOODYTERM_DATA": str(data), "LC_ALL": "C.UTF-8", "XDG_RUNTIME_DIR": str(tmp / "run"), "XDG_CACHE_HOME": str(tmp / "cache")}
for k in ("WAYLAND_DISPLAY", "XDG_DATA_HOME", "XDG_CONFIG_HOME"):
    env.pop(k, None)
W, H = 1000, 740


def run(*cmd, **more):
    return subprocess.run([str(c) for c in cmd], env=env, text=True, capture_output=True, **more)


def need(*cmd, **more):
    r = run(*cmd, **more)
    if r.returncode:
        raise SystemExit(f"{cmd[0]} ended with {r.returncode}: {r.stdout}{r.stderr}")
    return r.stdout


def start(*cmd, **more):
    p = subprocess.Popen([str(c) for c in cmd], env=env, **more)
    started.append(p)
    return p


def shot(name):
    run("import", "-window", "root", shots / f"{name}.png")


def check(good, what):
    if good:
        print(f"ok: {what}", flush=True)
        return
    shot("failed")
    print((shots / "app.log").read_text(errors="replace")[-3000:])
    raise SystemExit(f"FAILED: {what}")


def wait(test, seconds=20):
    end = time.time() + seconds
    while time.time() < end:
        try:
            if test():
                return True
        except OSError:
            pass
        time.sleep(0.25)
    return False


def key(*names):
    need("xdotool", "key", "--delay", "60", *names)


def words(text, enter=True):
    need("xdotool", "type", "--delay", "35", text)
    if enter:
        time.sleep(0.8)
        key("Return")


def window(name):
    return run("xdotool", "search", "--onlyvisible", "--name", name).stdout.split()


def place(win, x, y, w, h):
    need("xdotool", "windowsize", "--sync", win, w, h)
    need("xdotool", "windowmove", win, x, y)
    need("xdotool", "windowactivate", "--sync", win)
    time.sleep(1)


def corner(win):
    """Where its content starts. `xdotool` counts the frame twice."""
    at = {k.strip(): v.strip() for k, v in (l.split(":", 1) for l in need("xwininfo", "-id", win).split("\n") if ":" in l)}
    return int(at["Absolute upper-left X"]), int(at["Absolute upper-left Y"])


def drag(a, b, name=None, pause=1.0):
    need("xdotool", "mousemove", *a)
    time.sleep(0.4)
    need("xdotool", "mousedown", 1)
    for i in range(1, 21):
        need("xdotool", "mousemove", *(round(p + (q - p) * i / 20) for p, q in zip(a, b)))
        time.sleep(0.05)
    for i in (3, 0, 2):
        need("xdotool", "mousemove", b[0] + i, b[1] + i)
        time.sleep(0.15)
    time.sleep(pause)
    if name:
        shot(name)
    need("xdotool", "mouseup", 1)


def far(path):
    """What there is in a file of the server, or None."""
    r = run("sudo", "-n", "cat", path)
    return r.stdout if r.returncode == 0 else None


def trial():
    for d in (home / ".aaa" / "sub ñ", data / "scripts", tmp / "run", tmp / "out"):
        d.mkdir(parents=True)
    (tmp / "run").chmod(0o700)
    (home / ".aaa" / "sub ñ" / "deep.txt").write_text("from this computer\n")
    (tmp / "out" / "from outside ñ 100%.txt").write_text("from the file manager\n")

    # The keyring, and an account that enters with a password made here and never shown.
    need("gnome-keyring-daemon", "--unlock", "--components=secrets", input="trial")
    word = "Bt9-ñ$" + secrets.token_hex(8)
    far_home = Path("/home/bt-saved")
    need("sudo", "-n", "useradd", "-M", "-s", "/bin/bash", "bt-saved")
    need("sudo", "-n", "chpasswd", input=f"bt-saved:{word}\n")
    need("sudo", "-n", "mkdir", "-p", far_home / ".far")
    need("sudo", "-n", "tee", far_home / ".far" / "inside.txt", input="from the server\n")
    need("sudo", "-n", "chown", "-R", "bt-saved", far_home)
    need("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", tmp / "hostkey")
    # ssh reads the real home of the user, whatever HOME says: what an earlier trial left there is another server.
    run("ssh-keygen", "-R", "[127.0.0.1]:22022", "-f", Path(pwd.getpwuid(os.getuid()).pw_dir) / ".ssh" / "known_hosts")
    (tmp / "sshd_config").write_text(f"Port 22022\nListenAddress 127.0.0.1\nHostKey {tmp}/hostkey\nPidFile {tmp}/sshd.pid\nPasswordAuthentication yes\nKbdInteractiveAuthentication no\nUsePAM no\nStrictModes no\nSubsystem sftp internal-sftp\n")
    need("sudo", "-n", "mkdir", "-p", "/run/sshd")
    need("sudo", "-n", "/usr/sbin/sshd", "-f", tmp / "sshd_config")
    need("secret-tool", "store", "--label=trial", "service", "BloodyTerm", "account", "bt-saved@127.0.0.1:22022", input=word.encode().hex())
    (data / "hosts.json").write_text(json.dumps({"version": 1, "hosts": [{"id": 1, "name": "zz-good", "host": "127.0.0.1", "user": "bt-saved", "port": 22022, "secret": True}]}))

    start("Xvfb", ":97", "-screen", "0", "1700x900x24", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(2)
    start("openbox", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1)
    app = start(program, stdout=open(shots / "app.log", "w"), stderr=subprocess.STDOUT, cwd=home)
    check(wait(lambda: window("BloodyTerm"), 40), "the window opens")
    win = window("BloodyTerm")[0]
    place(win, 0, 20, W, H)
    time.sleep(3)
    shot("open")
    x0, y0 = corner(win)
    at = lambda x, y: (x0 + x, y0 + y)

    words(f"echo \"works ", False)
    key("m", "a", "ntilde", "a", "n", "aacute")
    words(f"\" > '{tmp}/mark'")
    check(wait(lambda: (tmp / "mark").read_text() == "works mañaná\n"), "what is typed reaches the shell, accents included")
    shot("typed")

    # The server's key is new: ssh asks for it in the terminal.
    key("ctrl+shift+n")
    time.sleep(1.5)
    words("zz-good")
    time.sleep(5)
    shot("ssh-asks")
    words("yes")
    time.sleep(4)
    words("echo $USER $SSH_CONNECTION > mark.txt")
    check(wait(lambda: (far(far_home / "mark.txt") or "").startswith("bt-saved 127.0.0.1")), "an SSH session enters with the saved password")
    shot("ssh")

    key("ctrl+shift+u")
    time.sleep(6)
    shot("files")
    local, remote = at(W // 4, 140), at(W * 3 // 4, 140)
    low_local, low_remote = at(W // 4, 500), at(W * 3 // 4, 500)
    drag(local, low_remote, "drag-panes")
    check(wait(lambda: far(far_home / ".aaa" / "sub ñ" / "deep.txt") == "from this computer\n"), "a folder dragged from one pane to the other arrives")

    start("thunar", tmp / "out", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    check(wait(lambda: window("out - Thunar") or window("^out"), 30), "the file manager opens")
    box = (window("out - Thunar") or window("^out"))[0]
    place(box, W + 30, 20, 620, 500)
    bx, by = corner(box)
    need("xdotool", "windowactivate", "--sync", box)
    key("ctrl+2")  # As a list: the file is in the first row.
    time.sleep(1)
    shot("manager")
    key("ctrl+a")
    time.sleep(0.5)
    first = None
    for y in range(by + 60, by + 220, 12):  # Where the row is depends on its version.
        need("xdotool", "mousemove", bx + 300, y)
        drag((bx + 300, y), low_remote, "drag-in" if first is None else None)
        first = y
        if wait(lambda: far(far_home / "from outside ñ 100%.txt") == "from the file manager\n", 2):
            break
    check(far(far_home / "from outside ñ 100%.txt") == "from the file manager\n", "a file dragged from the file manager reaches the server")

    time.sleep(1)
    need("xdotool", "windowactivate", "--sync", win)
    shot("before-out")
    # `.aaa` is the first row of the server by now, and `.far` the second.
    drag(at(W * 3 // 4, 168), (bx + 400, by + 420), "drag-out")
    check(wait(lambda: (tmp / "out" / ".far" / "inside.txt").read_text() == "from the server\n", 40), "a folder dragged from the server to the file manager arrives")
    time.sleep(1)
    shot("drag-out-after")

    # Out of the window and back.
    need("xdotool", "windowactivate", "--sync", win)
    need("xdotool", "mousemove", *at(W * 3 // 4, 168))
    need("xdotool", "mousedown", 1)
    for p in (at(W * 3 // 4, 250), at(W - 20, 300), (bx + 100, 700), (bx + 90, 690), at(W - 30, 400), low_local, at(W // 4, 505)):
        need("xdotool", "mousemove", *p)
        time.sleep(0.4)
    shot("drag-back")
    need("xdotool", "mouseup", 1)
    check(wait(lambda: (home / ".far" / "inside.txt").read_text() == "from the server\n"), "what leaves the window and comes back reaches the other pane")
    key("Escape")
    time.sleep(1)

    # Telnet, and the scripts against it.
    heard, said = tmp / "telnet.log", Path(tempfile.gettempdir()) / "bt-script.log"
    said.unlink(missing_ok=True)
    start(sys.executable, here / "telnet-test-server.py", "2323", heard)
    check(wait(lambda: "ready" in heard.read_text()), "the telnet server starts")
    key("ctrl+shift+n")
    time.sleep(1.5)
    words("telnet 127.0.0.1 2323")
    check(wait(lambda: "open" in heard.read_text()), "telnet connects")
    time.sleep(1)
    words("hello")
    check(wait(lambda: "line hello" in heard.read_text()), "telnet: what is typed arrives")
    shutil.copy(here / "scripts-test.py", data / "scripts" / "zz-all.py")
    key("ctrl+shift+p")
    time.sleep(1.5)
    words("zz-all")
    lines = lambda: said.read_text(encoding="utf-8").split("\n")
    some = lambda start: lambda: any(l.startswith(start) for l in lines())
    check(wait(some("python")), "a script starts")
    if wait(lambda: some("resize now")() or some("BAD")(), 120):
        time.sleep(1)
        need("xdotool", "windowsize", win, 800, 520)
        time.sleep(3)
        need("xdotool", "windowsize", win, W, H)
    if wait(some("box now"), 60):
        time.sleep(2)
        shot("script-box")
        key("Return")
    done = wait(some("end"), 30)
    print("\n".join("script: " + l for l in lines() if l))
    shot("script-end")
    check(done and not any(l.startswith("BAD") for l in lines()), "the whole script")

    key("ctrl+comma")
    time.sleep(1.5)
    need("xdotool", "mousemove", *at(60, 180), "click", 1)
    time.sleep(1)
    shot("settings")
    key("Escape")
    time.sleep(1)
    check(app.poll() is None, "it is still open")


try:
    trial()
finally:
    for p in reversed(started):
        p.terminate()
    if (tmp / "sshd.pid").exists():
        run("sudo", "-n", "kill", (tmp / "sshd.pid").read_text().strip())
    run("sudo", "-n", "userdel", "bt-saved")
    run("sudo", "-n", "rm", "-r", "/home/bt-saved")
    run("sudo", "-n", "rm", "-rf", tmp)
