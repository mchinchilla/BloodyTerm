"""A telnet server for scripts/setup-test.ps1: telnet-test-server.py PORT LOG [SERIAL]. It writes to LOG what arrives.
Lines it obeys: "cut" breaks the connection, "bye" closes it, "big", "table", "long" and "gaps" send different things. With SERIAL it answers there too."""
import socket, struct, sys, threading, time

log_lock = threading.Lock()


def log(text):
    with log_lock, open(sys.argv[2], "a", encoding="utf-8") as f:
        f.write(text + "\n")


class Talk:
    """What was typed, without the telnet commands."""

    def __init__(self, send, telnet):
        self.send, self.telnet, self.line, self.raw = send, telnet, b"", b""

    def feed(self, data):
        """Returns "cut" or "bye" when asked to."""
        self.raw += data
        while self.raw:
            if self.telnet and self.raw[0] == 255:
                if len(self.raw) < 2:
                    return None
                verb = self.raw[1]
                if verb == 250:
                    end = self.raw.find(b"\xff\xf0")
                    if end < 0:
                        return None
                    if self.raw[2] == 31:
                        cols, rows = struct.unpack(">HH", self.raw[3:7])
                        log(f"size {rows}x{cols}")
                    self.raw = self.raw[end + 2 :]
                elif verb in (251, 252, 253, 254):
                    if len(self.raw) < 3:
                        return None
                    self.raw = self.raw[3:]
                else:
                    log("break" if verb == 243 else f"verb {verb}")
                    self.raw = self.raw[2:]
                continue
            b, self.raw = self.raw[:1], self.raw[1:]
            if b == b"\x03":
                log("interrupt")
            elif b == b"\r":
                text, self.line = self.line.decode("utf-8", "replace"), b""
                log("line " + text)
                self.send(b"\r\n")
                if text in ("cut", "bye"):
                    return text
                if text == "big":
                    self.send(b"".join(b"%06d a\xc3\xb1o \xe2\x82\xac\r\n" % n for n in range(60000)))
                if text == "table":
                    self.send(b"".join(b"%04d %s\r\n" % (n, b"x" * 60) for n in range(2000)))
                if text == "long":
                    self.send(b"<" + b"0123456789" * 40 + b">\r\n")
                if text == "gaps":
                    self.send(b"one\r\n\r\n\r\n  two   \r\n\x1b[31mred\x1b[0m end\r\n")
                self.send(b"echo: " + text.encode() + b"\r\n$ ")
            elif b not in (b"\n", b"\x00"):
                self.line += b
                self.send(b)
        return None


def serve(c):
    log("open")
    c.sendall(b"\xff\xfb\x01\xff\xfb\x03\xff\xfd\x1f" + "Bienvenida, año €\r\n$ ".encode())
    t = Talk(c.sendall, True)
    try:
        while data := c.recv(4096):
            end = t.feed(data)
            if end == "cut":
                c.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("HH" if sys.platform == "win32" else "ii", 1, 0))
            if end:
                break
    except OSError:
        pass
    c.close()
    log("closed")


def serial_side(name):
    import ctypes.wintypes
    import serial
    from serial import win32

    p = serial.Serial(name, 115200, timeout=0.2)
    t = Talk(p.write, False)
    log("serial ready")
    while True:
        flags, now = ctypes.wintypes.DWORD(), win32.COMSTAT()
        win32.ClearCommError(p._port_handle, ctypes.byref(flags), ctypes.byref(now))
        if flags.value & 16:
            log("serial break")
        if now.cbInQue:
            t.feed(p.read(now.cbInQue))
        else:
            time.sleep(0.02)


if len(sys.argv) > 3:
    threading.Thread(target=serial_side, args=(sys.argv[3],), daemon=True).start()
s = socket.create_server(("127.0.0.1", int(sys.argv[1])))
log("ready")
while True:
    threading.Thread(target=serve, args=(s.accept()[0],), daemon=True).start()
