"""Tries on Linux that a version from before finds this one, downloads it and replaces itself. For a throwaway machine.
   python3 scripts/linux-update-test.py SHOTS APPIMAGE
The version from before is the same program with another number and a key made here, changed inside the file.
Needs what scripts/linux-test.py does, and FUSE to open the AppImage."""
import hashlib, json, os, re, shutil, subprocess, sys, tempfile, time
from pathlib import Path

here = Path(__file__).resolve().parent
shots, image = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
shots.mkdir(parents=True, exist_ok=True)
tmp = Path(tempfile.mkdtemp(prefix="bt-update-"))
env = {k: v for k, v in os.environ.items() if k not in ("WAYLAND_DISPLAY", "APPIMAGE", "APPDIR", "ARGV0", "OWD", "XDG_DATA_HOME", "BLOODYTERM_NO_UPDATES")}
env.update(DISPLAY=":98", HOME=str(tmp / "home"), LC_ALL="C.UTF-8", XDG_RUNTIME_DIR=str(tmp / "run"), BLOODYTERM_UPDATE_URL="http://127.0.0.1:8972", PATH=f"{tmp}/bin:{os.environ['PATH']}")
started = []


def start(*cmd, **more):
    p = subprocess.Popen([str(c) for c in cmd], env={**env, **more}, stdout=open(shots / "update.log", "a"), stderr=subprocess.STDOUT)
    started.append(p)
    return p


def run(*cmd):
    return subprocess.run([str(c) for c in cmd], env=env, text=True, capture_output=True).stdout


def check(good, what):
    print(("ok: " if good else "FAILED: ") + what, flush=True)
    if not good:
        run("import", "-window", "root", shots / "failed.png")
        print((shots / "update.log").read_text(errors="replace")[-3000:])
        raise SystemExit(1)


def wait(test, seconds):
    end = time.time() + seconds
    while time.time() < end:
        try:
            if test():
                return True
        except (OSError, ValueError, KeyError):
            pass
        time.sleep(0.25)
    return False


def windows():
    return run("xdotool", "search", "--onlyvisible", "--name", "BloodyTerm").split()


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def trial():
    for d in ("home", "run", "bin", "web/latest/download"):
        (tmp / d).mkdir(parents=True)
    (tmp / "run").chmod(0o700)
    (tmp / "bin" / "xdg-open").write_text(f"#!/bin/sh\nprintf %s \"$1\" > '{tmp}/opened'\n")
    (tmp / "bin" / "xdg-open").chmod(0o755)
    version = re.search(r'^ *version: "(.*)"', (here.parent / "package.blood").read_text(), re.M)[1]
    files = tmp / "web" / "download" / f"v{version}"
    files.mkdir(parents=True)
    shutil.copy(image, files / image.name)
    ssl = os.environ.get("OPENSSL", "openssl")
    subprocess.run([ssl, "genpkey", "-algorithm", "ed25519", "-out", tmp / "key.pem"], check=True, capture_output=True)
    key = subprocess.run([ssl, "pkey", "-in", tmp / "key.pem", "-pubout", "-outform", "DER"], check=True, capture_output=True).stdout[-32:].hex()
    subprocess.run([sys.executable, here / "update-index.py", version, tmp / "key.pem", tmp / "web/latest/download/BloodyTerm-update.txt", files / image.name], check=True)

    subprocess.run([image, "--appimage-extract"], cwd=tmp, check=True, capture_output=True)
    program = tmp / "squashfs-root" / "usr" / "bin" / "bloodyterm"
    raw = program.read_bytes()
    was = re.search(r'KEYS: \[str; 2\] = \[\s*"([0-9a-f]{64})"', (here.parent / "src" / "update.blood").read_text())[1]
    before = "0.0." + "1".rjust(len(version) - 4, "0")
    check(was.encode() in raw and version.encode() in raw, "the key and the version are in the program")
    program.write_bytes(raw.replace(was.encode(), key.encode()).replace(version.encode(), before.encode()))

    start(sys.executable, "-m", "http.server", "8972", "--bind", "127.0.0.1", "-d", tmp / "web")
    start("Xvfb", ":98", "-screen", "0", "1400x900x24")
    time.sleep(2)
    start("openbox")
    time.sleep(1)

    def open_old(data, **more):
        app = start(tmp / "squashfs-root" / "AppRun", BLOODYTERM_DATA=str(data), **more)
        check(wait(windows, 40), "the version from before opens")
        run("xdotool", "windowmove", windows()[0], 0, 20, "windowsize", windows()[0], 1000, 740)
        return app

    def click():
        # The last row of the sidebar, with the frame of the window above it.
        run("xdotool", "mousemove", 100, 756, "click", 1)

    # Like the .deb: it cannot replace itself, so it only tells and opens the page.
    data = tmp / "data 1"
    app = open_old(data)
    check(wait(lambda: json.loads((data / "update.json").read_text())["found"] == version, 60), "it finds the new version by itself")
    time.sleep(1)
    run("import", "-window", "root", shots / "found.png")
    check(not (data / "updates").exists(), "without permission to replace itself it downloads nothing")
    # It thinks about it every 30 seconds, and has to wait for the next day.
    time.sleep(40)
    check((shots / "update.log").read_text(errors="replace").count("BloodyTerm-update.txt HTTP") == 1, "and does not ask again until the next day")
    click()
    check(wait(lambda: (tmp / "opened").read_text().endswith(f"/releases/tag/v{version}"), 10), "and opens the page of that version")
    app.terminate()
    check(wait(lambda: not windows(), 15), "it closes")

    # As an AppImage, which says where it is the same way.
    data = tmp / "data & 2"
    mine = tmp / "My App & más.AppImage"
    mine.write_bytes(b"the version from before")
    app = open_old(data, APPIMAGE=str(mine))
    check(wait(lambda: json.loads((data / "update.json").read_text())["found"] == version and (data / "updates" / image.name).exists(), 60), "it downloads the new version")
    time.sleep(1)
    run("import", "-window", "root", shots / "ready.png")
    check(mine.read_bytes() == b"the version from before", "nothing is replaced until it is asked")
    click()
    check(wait(lambda: app.poll() is not None, 20), "it closes to update")
    check(wait(lambda: sha(mine) == sha(image) and os.access(mine, os.X_OK), 10), "the file is the new version")
    check(wait(windows, 40), "and it opens again")
    check(wait(lambda: json.loads((data / "update.json").read_text())["trying"] == "" and not (data / "updates").exists(), 10), "which knows that it was updated")
    time.sleep(2)
    run("import", "-window", "root", shots / "updated.png")
    print([p for p in os.listdir(tmp) if "update" in p])


try:
    trial()
finally:
    run("pkill", "-f", str(tmp))
    for p in reversed(started):
        p.terminate()
