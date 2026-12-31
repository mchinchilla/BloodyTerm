# $language = "Python3"
# What scripts-test.ps1 runs inside BloodyTerm: every line of the result says "ok" or what arrived instead.
import os, subprocess, sys, tempfile, time
out = open(os.path.join(tempfile.gettempdir(), "bt-script.log"), "w", encoding="utf-8")
def note(text):
    out.write(text + "\n"); out.flush()
def same(what, got, want):
    if got == want: return note("ok " + what)
    if isinstance(got, str) and isinstance(want, str) and len(want) > 200:
        at = next((i for i, (a, b) in enumerate(zip(got, want)) if a != b), min(len(got), len(want)))
        return note("BAD %s: %d letters for %d, differs at %d: %r for %r" % (what, len(got), len(want), at, got[max(0, at - 60):at + 100], want[max(0, at - 60):at + 100]))
    note("BAD %s: %r for %r" % (what, got, want))
def ask(line, end="$ ", wait=60):
    s.Send(line + "\r")
    s.WaitForString(line + "\r\n", 10)
    return s.ReadString("echo: " + line + "\r\n" + end, wait)
try:
    note("python %s %s" % (sys.version.split()[0], sys.executable))
    print("letters that Windows lacks: \u2192 \U0001f600")
    s = crt.Screen
    s.Synchronous = True
    s.IgnoreEscape = True
    s.Send("\r")
    same("prompt", s.WaitForString("$ ", 10), True)
    s.WaitForString("$ ", 1)
    s.Send("hello\r")
    same("waits for the answer", s.WaitForString("echo: hello", 10), True)
    s.WaitForString("$ ", 5)
    same("lines, spaces and colours", ask("gaps"), "one\r\n\r\n\r\n  two   \r\nred end\r\n")
    same("a line longer than the pane", ask("long"), "<" + "0123456789" * 40 + ">\r\n")
    start = time.time()
    same("2000 lines", ask("table"), "".join("%04d %s\r\n" % (n, "x" * 60) for n in range(2000)))
    note("table took %.1f s" % (time.time() - start))
    start = time.time()
    for _ in range(200): s.CurrentRow
    note("200 questions took %.1f s" % (time.time() - start))
    same("size", s.Rows > 5 and s.Columns > 20, True)
    s.Send("half")
    same("what was typed", s.WaitForString("half", 5), True)
    s.SendKeys("{ENTER}")
    same("keys", s.WaitForString("echo: half", 5), True)
    s.WaitForString("$ ", 5)
    note("resize now")
    same("nothing arrives by itself when the window changes", s.ReadString("never", 8), "")
    got = subprocess.run("more", shell=True, capture_output=True, timeout=20).stdout
    same("a program it runs does not read what is for the script", got.strip(), b"")
    crt.Clipboard.Text = "a\u00f1o \u20ac"
    same("clipboard", crt.Clipboard.Text, "a\u00f1o \u20ac")
    t = crt.Session.ConnectInTab("/TELNET 127.0.0.1 2323")
    t.Screen.Synchronous = True
    same("another tab", (t.Screen.WaitForString("$ ", 10), crt.GetTabCount() > 1, t.Session.Connected), (True, True, True))
    t.Screen.Send("tab\r")
    same("typing there", t.Screen.WaitForString("echo: tab", 10), True)
    t.Close()
    crt.GetScriptTab().Activate()
    log = os.path.join(tempfile.gettempdir(), "bt session %S.txt")
    crt.Session.LogFileName = log
    crt.Session.Log(True)
    ask("logged")
    crt.Session.Log(False)
    same("session log", "echo: logged" in open(crt.Session.LogFileName, encoding="utf-8").read(), True)
    note("box now")
    same("box", crt.Dialog.MessageBox("Is it there? \u00f1", "Trial", 4), 6)
    note("end")
except BaseException as e:
    note("BAD %s: %s" % (type(e).__name__, e))
