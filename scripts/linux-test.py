"""Tries an installed BloodyTerm on Linux, on a virtual screen. For a throwaway machine: it adds a user and an SSH server.
   python3 scripts/linux-test.py SHOTS [PROGRAM]     leaves the screenshots in SHOTS; PROGRAM is `bloodyterm` if it is not said
BT_MANAGER=pcmanfm-qt tries dragging with that file manager and not with Thunar.
BT_LAST=1 tries only importing from SecureCRT, the Trash and choosing a file.
BT_KDE=5 (or 6) tries only what uses kdialog, as in a Plasma session of that version; BT_KDE=0, without Plasma nor zenity. It needs kdialog and plasma-integration.
BT_FTP_PYTHON is a Python with pyftpdlib and pyOpenSSL; without it, FTPS is not tried.
Needs sudo without a password and: xvfb openbox xdotool x11-utils x11-xkb-utils imagemagick mesa-vulkan-drivers thunar xclip openssh-server dbus gnome-keyring libsecret-tools libglib2.0-bin zenity openssl"""
import json, os, pty, pwd, secrets, shutil, subprocess, sys, tempfile, time, tty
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
env = {**os.environ, "DISPLAY": ":97", "HOME": str(home), "BLOODYTERM_DATA": str(data), "BLOODYTERM_NO_UPDATES": "1", "LC_ALL": "C.UTF-8", "XDG_RUNTIME_DIR": str(tmp / "run"), "XDG_CACHE_HOME": str(tmp / "cache")}
for k in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "WAYLAND_DISPLAY", "APPDIR", "ARGV0", "OWD", "APPIMAGE"):
    env.pop(k, None)
W, H = 1000, 740
kde = os.environ.get("BT_KDE")
for k in ("XDG_CURRENT_DESKTOP", "KDE_FULL_SESSION", "KDE_SESSION_VERSION"):
    env.pop(k, None)
if kde and kde != "0":
    env.update(XDG_CURRENT_DESKTOP="KDE", KDE_FULL_SESSION="true", KDE_SESSION_VERSION=kde)


def run(*cmd, **more):
    return subprocess.run([str(c) for c in cmd], env=env, text=True, capture_output=True, **more)


def need(*cmd, **more):
    r = run(*cmd, **more)
    if r.returncode:
        raise SystemExit(f"{cmd[0]} ended with {r.returncode}: {r.stdout}{r.stderr}")
    return r.stdout


def start(*cmd, wayland=None, **more):
    p = subprocess.Popen([str(c) for c in cmd], env={**env, "WAYLAND_DISPLAY": wayland} if wayland else env, **more)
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


def spanish(*names):
    """Keys of a Spanish keyboard. On another one xdotool changes the map for an instant, and the letter may come too late."""
    need("setxkbmap", "es")
    time.sleep(2)
    key(*names)
    time.sleep(2)
    need("setxkbmap", "us")
    time.sleep(2)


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


def drag(a, b, name=None, before=None):
    need("xdotool", "mousemove", *a)
    time.sleep(0.4)
    need("xdotool", "mousedown", 1)
    for i in range(1, 21):
        need("xdotool", "mousemove", *(round(p + (q - p) * i / 20) for p, q in zip(a, b)))
        time.sleep(0.05)
    for i in (3, 0, 2):
        need("xdotool", "mousemove", b[0] + i, b[1] + i)
        time.sleep(0.15)
    time.sleep(1)
    if name:
        shot(name)
    if before:
        before()
    need("xdotool", "mouseup", 1)


def far(path):
    """What there is in a file of the server, or None."""
    r = run("sudo", "-n", "cat", path)
    return r.stdout if r.returncode == 0 else None


def securecrt(folder):
    """Made up sessions, as SecureCRT writes them."""
    def one(name, kind, host, more="", mark="\ufeff"):
        p = folder / f"{name}.ini"
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes((mark + f'D:"Is Session"=00000001\r\nS:"Protocol Name"={kind}\r\nS:"Hostname"={host}\r\n{more}').encode())
    one("Default", "SSH2", "template.example")
    one("web uno", "SSH2", "web.example", 'S:"Username"=ana\r\nD:"[SSH2] Port"=000008ae\r\n')
    one("Año ñ/Sub dos/base", "SSH2", "db.example", 'S:"Username"=root\r\nD:"[SSH2] Port"=00000016\r\n', "")
    one("Año ñ/old", "Telnet", "switch.example")
    one("broken", "SSH2", "")
    (folder / "Año ñ" / "__FolderData__.ini").write_bytes(b'S:"Folder List"=Sub dos:\r\n')


def palette(text):
    key("ctrl+shift+p")
    time.sleep(1.5)
    words(text)


def last(win, at, far_home, first):
    """Importing from SecureCRT, and the Trash."""
    hosts = lambda: [(h["name"], h.get("folder", ""), h["host"], h.get("user", ""), h.get("port", 0) or 22) for h in json.loads((data / "hosts.json").read_text(encoding="utf-8"))["hosts"]]
    before = hosts()
    web, base = ("web uno", "", "web.example", "ana", 2222), ("base", "Año ñ/Sub dos", "db.example", "root", 22)
    title = "SecureCRT Sessions"
    palette("Import from SecureCRT")
    check(wait(lambda: window(title), 15), "without SecureCRT's folder, it asks for one")
    time.sleep(1.5)
    shot("import-asks")
    key("Escape")
    check(wait(lambda: not window(title), 5), "the window to choose closes")
    time.sleep(1)
    shot("import-cancelled")
    check(hosts() == before, "cancelling imports nothing")
    # The folder above the sessions: it finds them.
    securecrt(home / "old crt" / "Config" / "Sessions")
    palette("Import from SecureCRT")
    check(wait(lambda: window(title), 15), "it asks again")
    time.sleep(1.5)
    if kde:  # The path is written at the bottom, in the window of each version.
        box = window(title)[0]
        size = dict(l.split("=") for l in need("xdotool", "getwindowgeometry", "--shell", box).split())
        bx, by = corner(box)
        bx, by = bx + int(size["WIDTH"]), by + int(size["HEIGHT"])
        need("xdotool", "mousemove", bx - int(size["WIDTH"]) // 2, by - 58, "click", 1)
    else:
        key("ctrl+l")
    time.sleep(0.5)
    key("ctrl+a")
    words(str(home / "old crt"), False)
    time.sleep(1)
    key("shift+End", "Delete")  # What it completed by itself.
    shot("import-typed")
    key("Return")
    time.sleep(1.5)
    if window(title) and kde:
        need("xdotool", "mousemove", bx - 134, by - 27, "click", 1)  # OK.
    elif window(title):
        key("Return")
    time.sleep(1.5)
    shot("import-found")
    check(hosts() == before, "it shows them before importing")
    key("Return")
    check(wait(lambda: sorted(hosts()) == sorted(before + [web, base]), 8), f"the sessions of the chosen folder are imported: {hosts()[len(before):]}")
    # And from where SecureCRT keeps them, without repeating.
    usual = home / ".vandyke" / "SecureCRT" / "Config" / "Sessions"
    securecrt(usual)
    (usual / "new one.ini").write_bytes(b'S:"Protocol Name"=SSH2\r\nS:"Hostname"=new.example\r\n')
    time.sleep(1)
    palette("Import from SecureCRT")
    time.sleep(2)
    shot("import-usual")
    key("Return")
    check(wait(lambda: sorted(hosts()) == sorted(before + [web, base, ("new one", "", "new.example", "", 22)]), 8), "from SecureCRT's own folder, only the new one")
    if kde:
        return

    # The Trash, from the list of files.
    need("gio", "version")
    here_dir, there = home / ".aaa", far_home / ".aaa"
    shutil.rmtree(here_dir, ignore_errors=True)
    def leftovers():
        (here_dir / "over ñ").mkdir(parents=True, exist_ok=True)
        (here_dir / "over ñ" / "in.txt").write_text("inside\n")
        (here_dir / "-dash.txt").write_text("dash\n")
    leftovers()
    need("sudo", "-n", "rm", "-rf", there)
    need("sudo", "-n", "mkdir", there)
    need("sudo", "-n", "tee", there / "keep.txt", input="keep\n")
    need("sudo", "-n", "chown", "-R", "bt-saved", there)
    bin_ = home / ".local" / "share" / "Trash"
    gone = lambda: not any(here_dir.glob("over*")) and not (here_dir / "-dash.txt").exists()
    def in_trash(n):
        infos = [p.read_text() for p in (bin_ / "info").glob("*.trashinfo")]
        return len(list((bin_ / "files").glob("-dash*"))) == n and len([p for p in (bin_ / "files").glob("over*") if (p / "in.txt").read_text() == "inside\n"]) == n and sum(f"{here_dir}/-dash.txt" in i for i in infos) == n
    key("ctrl+shift+n")
    time.sleep(1.5)
    words("zz-key")
    time.sleep(4)
    if first:
        words("yes")
        time.sleep(4)
    key("ctrl+shift+u")
    time.sleep(5)
    shot("trash-files")
    click = lambda x, y: (need("xdotool", "mousemove", *at(x, y)), time.sleep(0.5), need("xdotool", "click", 1), time.sleep(1.5))
    click(91, 140)
    click(585, 140)
    shot("trash-inside")
    click(58, 682)
    shot("trash-selected")
    click(349, 682)
    shot("trash-asks")
    key("Return")
    check(wait(lambda: gone() and in_trash(1)), "what is deleted here goes to the Trash")
    time.sleep(1)
    leftovers()
    click(908, 62)  # Refresh.
    click(825, 62)
    shot("sync-asks")
    click(531, 308)
    time.sleep(2)
    shot("sync-plan")
    click(267, 374)
    shot("sync-wipe")
    key("Return")
    check(wait(lambda: gone() and in_trash(2) and (here_dir / "keep.txt").read_text() == "keep\n"), "synchronizing moves what is left over to the Trash")
    time.sleep(1)
    shot("sync-done")

    # When the Trash fails, or there is none, nothing is deleted in another way.
    still = lambda: (here_dir / "over ñ" / "in.txt").exists() and (here_dir / "-dash.txt").exists() and in_trash(2)
    leftovers()
    (tmp / "no-trash").touch()
    click(908, 62)
    click(825, 62)
    click(531, 308)
    time.sleep(2)
    click(267, 332)
    shot("sync-wipe-failing")
    key("Return")
    time.sleep(3)
    shot("sync-failed")
    check(still(), "synchronizing without a Trash that works deletes nothing")
    def by_button(name):
        click(58, 682)
        click(349, 682)
        key("Return")
        time.sleep(1)
        shot(name)
        time.sleep(2)
        return still()
    check(by_button("trash-failed"), "nor does the button")
    click(58, 682)  # Select none.
    (tmp / "bin" / "gio").unlink()
    need("sudo", "-n", "mv", "/usr/bin/gio", "/usr/bin/gio.away")
    try:
        good = by_button("trash-missing")
    finally:
        need("sudo", "-n", "mv", "/usr/bin/gio.away", "/usr/bin/gio")
    check(good, "without `gio` nothing is deleted either")
    key("Escape")
    time.sleep(1)


def pick():
    """Choosing a file is done by another program."""
    (tmp / "one").mkdir()
    (tmp / "one" / "único 1.txt").write_text("")
    (tmp / "one" / "hidden by the filter.md").write_text("")
    (data / "scripts" / "zz-pick.py").write_text(f"open({str(tmp / 'chosen')!r}, 'w', encoding='utf-8').write(crt.Dialog.FileOpenDialog('Which one', 'Open', {str(tmp / 'one' / 'x.txt')!r}, 'Text (*.txt)|*.txt||'))\n")
    key("ctrl+shift+p")
    time.sleep(1.5)
    words("zz-pick")
    check(wait(lambda: window("zz-pick"), 15), "a script asks for a file")
    time.sleep(1.5)
    shot("pick")
    if kde:
        spanish("dead_acute", "u")
        words("nico 1.txt", False)
    else:
        px, py = corner(window("zz-pick")[0])
        need("xdotool", "mousemove", px + 260, py + 93)
        time.sleep(0.5)
        need("xdotool", "click", 1)
    time.sleep(1)
    shot("picked")
    key("Return")
    time.sleep(1)
    if window("zz-pick"):
        key("Return")
    chosen = lambda: (tmp / "chosen").read_text(encoding="utf-8") if (tmp / "chosen").exists() else None
    good = wait(lambda: chosen() == f"{tmp}/one/único 1.txt")
    check(good, f"and gets the one that was chosen: {chosen()!r}")


def trial():
    for d in (home / ".aaa" / "sub ñ", data / "scripts", tmp / "run", tmp / "out"):
        d.mkdir(parents=True)
    (tmp / "run").chmod(0o700)
    (home / ".aaa" / "sub ñ" / "deep.txt").write_text("from this computer\n")
    (home / ".aaa" / "plain.txt").write_text("plain\n")
    # What opens links and folders, so that no browser is opened.
    (tmp / "bin").mkdir()
    (tmp / "bin" / "xdg-open").write_text(f"#!/bin/sh\nprintf %s \"$1\" > '{tmp}/opened'\n")
    (tmp / "bin" / "xdg-open").chmod(0o755)
    # The program of the Trash, which can be made to fail.
    (tmp / "bin" / "gio").write_text(f"#!/bin/sh\n[ -e '{tmp}/no-trash' ] && exit 1\nexec /usr/bin/gio \"$@\"\n")
    (tmp / "bin" / "gio").chmod(0o755)
    env["PATH"] = f"{tmp}/bin:{env['PATH']}"
    (tmp / "out" / "from outside ñ 100%.txt").write_text("from the file manager\n")

    # The keyring, and an account that enters with a password made here and never shown.
    need("gnome-keyring-daemon", "--unlock", "--components=secrets", input="trial")
    word = "Bt9-ñ$" + secrets.token_hex(8)
    far_home = Path("/home/bt-saved")
    need("sudo", "-n", "useradd", "-M", "-s", "/bin/bash", "bt-saved")
    need("sudo", "-n", "chpasswd", input=f"bt-saved:{word}\n")
    need("sudo", "-n", "mkdir", "-p", far_home / ".far")
    need("sudo", "-n", "tee", far_home / ".far" / "inside.txt", input="from the server\n")
    need("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", tmp / "userkey")
    need("sudo", "-n", "mkdir", far_home / ".ssh")
    need("sudo", "-n", "tee", far_home / ".ssh" / "authorized_keys", input=(tmp / "userkey.pub").read_text())
    need("sudo", "-n", "chown", "-R", "bt-saved", far_home)
    need("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", tmp / "hostkey")
    # ssh reads the real home of the user, whatever HOME says: what an earlier trial left there is another server.
    run("ssh-keygen", "-R", "[127.0.0.1]:22022", "-f", Path(pwd.getpwuid(os.getuid()).pw_dir) / ".ssh" / "known_hosts")
    run("ssh-keygen", "-R", "[localhost]:22022", "-f", Path(pwd.getpwuid(os.getuid()).pw_dir) / ".ssh" / "known_hosts")
    (tmp / "sshd_config").write_text(f"Port 22022\nListenAddress 127.0.0.1\nHostKey {tmp}/hostkey\nPidFile {tmp}/sshd.pid\nPasswordAuthentication yes\nKbdInteractiveAuthentication no\nUsePAM no\nStrictModes no\nSubsystem sftp internal-sftp\n")
    need("sudo", "-n", "mkdir", "-p", "/run/sshd")
    need("sudo", "-n", "/usr/sbin/sshd", "-f", tmp / "sshd_config")
    need("secret-tool", "store", "--label=trial", "service", "BloodyTerm", "account", "bt-saved@127.0.0.1:22022", input=word.encode().hex())
    (data / "hosts.json").write_text(json.dumps({"version": 1, "hosts": [{"id": 1, "name": "zz-good", "host": "127.0.0.1", "user": "bt-saved", "port": 22022, "secret": True},
        {"id": 2, "name": "zz-ask", "host": "localhost", "user": "bt-saved", "port": 22022},
        {"id": 3, "name": "zz-key", "host": "127.0.0.1", "user": "bt-saved", "port": 22022, "key": str(tmp / "userkey")},
        {"id": 4, "name": "zz-ftps", "host": "127.0.0.1", "user": "bt", "port": 2122, "secret": True, "kind": "ftp"}]}))

    start("Xvfb", ":97", "-screen", "0", "1700x900x24", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(2)
    start("openbox", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1)
    app = start(program, stdout=open(shots / "app.log", "w"), stderr=subprocess.STDOUT, cwd=home, wayland="wayland-none")
    check(wait(lambda: window("BloodyTerm"), 40), "the window opens")
    win = window("BloodyTerm")[0]
    place(win, 0, 20, W, H)
    time.sleep(3)
    shot("open")
    x0, y0 = corner(win)
    at = lambda x, y: (x0 + x, y0 + y)

    if os.environ.get("BT_LAST") or kde:
        last(win, at, far_home, True)
        pick()
        return check(app.poll() is None, "it is still open")
    words(f"echo \"works ", False)
    spanish("m", "a", "ntilde", "a", "n", "dead_acute", "a")
    words(f"\" > '{tmp}/mark'")
    check(wait(lambda: (tmp / "mark").read_text() == "works mañaná\n"), "what is typed reaches the shell, accents included")
    shot("typed")
    words(f"echo \"$WAYLAND_DISPLAY $APPDIR$ARGV0$OWD$APPIMAGE$BLOODYTERM_IMAGE $TERM_PROGRAM\" > '{tmp}/env'")
    check(wait(lambda: (tmp / "env").read_text() == "wayland-none  bloodyterm\n"), "the window goes through X11, and the shell gets the variables as they were")

    # Selecting copies, and the right button pastes it.
    words("printf '\\033[H\\033[2J'; echo picked-word")
    time.sleep(1)
    need("xdotool", "mousemove", *at(330, 57), "click", "--repeat", 2, "--delay", 80, 1)
    time.sleep(1)
    shot("selected")
    picked = run("timeout", "5", "xclip", "-o", "-selection", "clipboard").stdout
    check(picked and picked in "picked-word" and picked.strip() == picked, f"selecting copies: {picked!r}")
    words("echo '", False)
    need("xdotool", "click", 3)
    time.sleep(1)
    words(f"' > '{tmp}/clicked'")
    check(wait(lambda: (tmp / "clicked").read_text() == picked + "\n"), "the right button pastes what was selected")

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

    key("ctrl+shift+n")
    time.sleep(1.5)
    words("zz-key")
    time.sleep(4)
    words("echo $SSH_CONNECTION > key.txt")
    check(wait(lambda: (far(far_home / "key.txt") or "").startswith("127.0.0.1")), "an SSH session enters with a key")

    # The connection drops and comes back by itself.
    run("sudo", "-n", "rm", far_home / "key.txt")
    run("sudo", "-n", "pkill", "-KILL", "-u", "bt-saved", "sshd")
    time.sleep(1)
    shot("dropped")
    time.sleep(8)
    words("echo $SSH_CONNECTION > key.txt")
    check(wait(lambda: (far(far_home / "key.txt") or "").startswith("127.0.0.1")), "a session that drops connects again")
    shot("again")

    # Without a password saved, it asks and keeps it.
    key("ctrl+shift+n")
    time.sleep(1.5)
    words("zz-ask")
    time.sleep(5)
    words("yes")
    time.sleep(4)
    shot("password")
    a, b = word.split("ñ")
    words(a, False)
    spanish("ntilde")
    words(b, False)
    need("xdotool", "mousemove", *at(679, 308))  # Save password.
    time.sleep(0.5)
    need("xdotool", "click", 1)
    time.sleep(0.5)
    shot("password-typed")
    key("Return")
    time.sleep(4)
    words("echo asked > asked.txt")
    check(wait(lambda: far(far_home / "asked.txt") == "asked\n"), "the password typed in the dialog enters")
    kept = lambda: run("secret-tool", "lookup", "service", "BloodyTerm", "account", "bt-saved@localhost:22022").stdout.strip()
    check(wait(lambda: kept() == word.encode().hex()), "and it is kept in the keyring")
    run("sudo", "-n", "rm", far_home / "asked.txt", far_home / "key.txt")

    key("ctrl+shift+u")
    time.sleep(6)
    shot("files")
    local, remote = at(W // 4, 140), at(W * 3 // 4, 140)
    low_local, low_remote = at(W // 4, 500), at(W * 3 // 4, 500)
    drag(local, low_remote, "drag-panes")
    check(wait(lambda: far(far_home / ".aaa" / "sub ñ" / "deep.txt") == "from this computer\n"), "a folder dragged from one pane to the other arrives")

    manager = os.environ.get("BT_MANAGER", "thunar")
    start(manager, tmp / "out", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    check(wait(lambda: window("^out"), 30), f"{manager} opens")
    box = window("^out")[0]
    place(box, W + 30, 20, 620, 500)
    bx, by = corner(box)
    need("xdotool", "windowactivate", "--sync", box)
    key("ctrl+2")  # As a list: the file is in the first row.
    time.sleep(1)
    shot("manager")
    key("ctrl+a")
    time.sleep(0.5)
    first, across = None, 300 if manager == "thunar" else 240
    for y in range(by + 60, by + 250, 12):  # Where the row is depends on its version.
        drag((bx + across, y), low_remote, "drag-in" if first is None else None)
        first = y
        if wait(lambda: far(far_home / "from outside ñ 100%.txt") == "from the file manager\n", 2):
            break
    check(far(far_home / "from outside ñ 100%.txt") == "from the file manager\n", "a file dragged from the file manager reaches the server")

    time.sleep(1)
    need("xdotool", "windowactivate", "--sync", win)
    shot("before-out")
    # `.aaa` is the first row of the server by now, and `.far` the second.
    # The server stops answering for a while: the other program has to wait for the files.
    hold = lambda how: run("sudo", "-n", "pkill", how, "-u", "bt-saved", "sshd")
    drag(at(W * 3 // 4, 168), (bx + 400, by + 420), "drag-out", lambda: hold("-STOP"))
    time.sleep(9)
    shot("drag-out-waiting")
    early = (tmp / "out" / ".far").exists()
    hold("-CONT")
    check(not early, "nothing is copied before it is here")
    if manager == "pcmanfm-qt":  # It asks whether to copy or to move.
        wait(lambda: False, 4)
        shot("drag-out-asks")
        need("xdotool", "mousemove", bx + 460, by + 437, "click", 1)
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

    ftp_python = os.environ.get("BT_FTP_PYTHON")
    if ftp_python:
        pem = tmp / "ftp.pem"
        need("openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", tmp / "k", "-out", tmp / "c", "-days", "2", "-subj", "/CN=bt-trial")
        pem.write_text((tmp / "k").read_text() + (tmp / "c").read_text())
        (tmp / "ftp").mkdir()
        need("secret-tool", "store", "--label=trial", "service", "BloodyTerm", "account", "ftps://bt@127.0.0.1:2122", input=word.encode().hex())
        start(ftp_python, here / "ftp-test-server.py", "2122", "bt", word, tmp / "ftp", pem, stdout=subprocess.DEVNULL, stderr=open(shots / "ftp.log", "w"))
        time.sleep(2)
        key("ctrl+shift+n")
        time.sleep(1.5)
        words("zz-ftps")
        time.sleep(5)
        shot("ftps-certificate")
        need("xdotool", "mousemove", *at(567, 273))  # The certificate is nobody's: it asks.
        time.sleep(0.5)
        need("xdotool", "click", 1)
        time.sleep(5)
        shot("ftps")
        drag(local, low_remote)
        check(wait(lambda: (tmp / "ftp" / ".aaa" / "sub ñ" / "deep.txt").read_text() == "from this computer\n"), "a folder goes up over FTPS")
        time.sleep(2)
        shutil.rmtree(home / ".aaa")
        drag(remote, low_local)
        check(wait(lambda: (home / ".aaa" / "sub ñ" / "deep.txt").read_text() == "from this computer\n"), "and comes back")
        time.sleep(2)
        key("Escape")
        time.sleep(1)
    else:
        print("not tried: FTPS", flush=True)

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
    # Two ends of a line: one for the program, as if it were a serial port, and one here.
    far_end, near_end = pty.openpty()
    tty.setraw(near_end)
    need("sudo", "-n", "ln", "-sf", os.ttyname(near_end), "/dev/ttyBT0")
    key("ctrl+shift+n")
    time.sleep(1.5)
    words("/dev/ttyBT0 115200")
    time.sleep(3)
    words("serial")
    os.set_blocking(far_end, False)
    came = bytearray()

    def listen():
        try:
            came.extend(os.read(far_end, 4096))
        except BlockingIOError:
            pass
        return came == b"serial\r"

    good = wait(listen)
    os.write(far_end, b"from the other end\r\n")
    time.sleep(1)
    shot("serial")
    run("sudo", "-n", "rm", "/dev/ttyBT0")
    check(good, f"a serial port: what is typed arrives: {bytes(came)}")
    key("ctrl+shift+w")
    time.sleep(1)
    key("Return")  # If it asks whether to close it.
    time.sleep(1)
    shot("serial-closed")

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

    pick()

    # Long texts go in parts.
    long = "".join(f"{n:05} ñ€ {'x' * 50}\n" for n in range(8000))
    (tmp / "long").write_text(long, encoding="utf-8")
    (data / "scripts" / "zz-clip.py").write_text(f"crt.Clipboard.Text = open({str(tmp / 'long')!r}, encoding='utf-8').read()\n")
    key("ctrl+shift+p")
    time.sleep(1.5)
    words("zz-clip")
    time.sleep(3)
    check(run("timeout", "20", "xclip", "-o", "-selection", "clipboard").stdout == long, "a long text copied there reaches other programs")
    start("xclip", "-selection", "clipboard", "-i", tmp / "long")
    key("ctrl+shift+t")
    time.sleep(2)
    words(f"cat > '{tmp}/pasted'")
    key("ctrl+shift+v")
    time.sleep(3)
    shot("paste")
    key("Return")  # It asks before pasting several lines.
    got = lambda: (tmp / "pasted").read_text(encoding="utf-8")
    wait(lambda: len(got()) >= len(long) - 4096, 30)
    key("ctrl+d")
    check(wait(lambda: got() == long, 10), "a long text copied in another program is pasted whole")

    key("ctrl+comma")
    time.sleep(1.5)
    need("xdotool", "mousemove", *at(60, 180), "click", 1)
    time.sleep(1)
    shot("settings")
    need("xdotool", "mousemove", *at(735, 242), "click", 1)
    time.sleep(1.5)
    shot("fonts")
    key("Escape")
    need("xdotool", "mousemove", *at(60, 650))  # Settings file.
    time.sleep(0.5)
    need("xdotool", "click", 1)
    check(wait(lambda: (tmp / "opened").read_text().startswith(str(data))), "it opens the folder of the settings")
    key("Escape")
    time.sleep(1)
    last(win, at, far_home, False)
    check(app.poll() is None, "it is still open")


try:
    trial()
finally:
    for p in reversed(started):
        p.terminate()
    for p in started:
        try:
            p.wait(5)
        except subprocess.TimeoutExpired:
            p.kill()
    if (tmp / "sshd.pid").exists():
        run("sudo", "-n", "kill", (tmp / "sshd.pid").read_text().strip())
    run("sudo", "-n", "pkill", "-KILL", "-u", "bt-saved")
    # While a session of it is ending, the account cannot be removed, and another trial could not make it.
    wait(lambda: run("sudo", "-n", "userdel", "bt-saved").returncode in (0, 6), 15)
    run("sudo", "-n", "rm", "-r", "/home/bt-saved")
    run("sudo", "-n", "rm", "-rf", tmp)
