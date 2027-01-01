# Runs inside BloodyTerm: times until what was written reaches the title of the window, so everything before it was read too.
import ctypes, random, statistics, sys, time
hwnd, out = int(sys.argv[1]), open(sys.argv[2], "w")
user = ctypes.WinDLL("user32"); user.GetWindowTextW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_int]
buf = ctypes.create_unicode_buffer(300)
ctypes.WinDLL("winmm").timeBeginPeriod(1)
raw = sys.stdout.buffer
def put(data): raw.write(data); raw.flush()
def title(name, limit=90):
    a = time.perf_counter(); put(b"\x1b]0;" + name.encode() + b"\x07")
    while time.perf_counter() - a < limit:
        user.GetWindowTextW(hwnd, buf, 300)
        if name in buf.value: return (time.perf_counter() - a) * 1000
        time.sleep(0)
    return -1
def note(*a): print(*a, file=out, flush=True)
random.seed(4); time.sleep(3)
note("first title %.1f ms" % title("warm0", 15), repr(buf.value))
words = "error warn info request server client value index buffer thread socket packet".split()
def lines(make, size=4_000_000):
    b = bytearray()
    while len(b) < size: b += make().encode() + b"\r\n"
    return bytes(b)
text = lambda: " ".join(random.choice(words) for _ in range(random.randint(4, 14)))
cases = {"ascii": lines(text), "color": lines(lambda: " ".join("\x1b[%dm%s\x1b[0m" % (random.randint(31, 36), random.choice(words)) for _ in range(9))),
    "unicode": lines(lambda: text() + " añó niñez 日本語 → ✓")}
for name, data in cases.items():
    a = time.perf_counter(); put(data); t = title("end" + name); note("%s %.3f s%s" % (name, time.perf_counter() - a, " LOST" if t < 0 else ""))
time.sleep(1); r = []
for i in range(60): time.sleep(random.uniform(.05, .4)); r.append(title("lat%da" % i, 5))
lost = sum(x < 0 for x in r); r = sorted(x for x in r if x >= 0) or [0]
note("latency ms: median %.1f p95 %.1f max %.1f lost %d" % (statistics.median(r), r[int(len(r) * .95) - 1], r[-1], lost))
note("end")
