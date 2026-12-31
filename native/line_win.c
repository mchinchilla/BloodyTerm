// Telnet y puerto serie en Windows: la consola del panel, la red y el puerto COM. Ver `line_win.blood`, que decide qué pasa
// con cada byte. Un hilo lee de la conexión, otro del teclado y otro escribe: ninguno frena a los demás.
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { FAR_CAP = 65536, CHUNK = 16384 };
enum { OPEN = 0, CLOSED = 1, LOST = 2 };

static SOCKET sock = INVALID_SOCKET;
static HANDLE port = INVALID_HANDLE_VALUE;
static HANDLE keyboard = INVALID_HANDLE_VALUE, screen = INVALID_HANDLE_VALUE;
static wchar_t break_name[128];

// Lo que comparten los hilos.
static SRWLOCK lock = SRWLOCK_INIT;
static CONDITION_VARIABLE changed = CONDITION_VARIABLE_INIT;
typedef struct { uint8_t bytes[FAR_CAP]; size_t len; int state; } Pipe;
static Pipe far_in, keys_in;
static uint8_t *queue;
static size_t queue_len, queue_cap;
static bool break_asked;

static wchar_t *wide(const uint8_t *s, size_t n) {
    int len = n ? MultiByteToWideChar(CP_UTF8, 0, (const char *)s, (int)n, NULL, 0) : 0;
    wchar_t *w = calloc((size_t)len + 1, sizeof *w);
    if (w && len) MultiByteToWideChar(CP_UTF8, 0, (const char *)s, (int)n, w, len);
    return w;
}

// Agrega al final, esperando lugar.
static void put(Pipe *p, const uint8_t *data, size_t n) {
    AcquireSRWLockExclusive(&lock);
    while (n) {
        while (p->len == FAR_CAP) SleepConditionVariableSRW(&changed, &lock, INFINITE, 0);
        size_t k = FAR_CAP - p->len < n ? FAR_CAP - p->len : n;
        memcpy(p->bytes + p->len, data, k);
        p->len += k; data += k; n -= k;
        WakeAllConditionVariable(&changed);
    }
    ReleaseSRWLockExclusive(&lock);
}

static void finish(Pipe *p, int state) {
    AcquireSRWLockExclusive(&lock);
    if (p->state == OPEN) p->state = state;
    WakeAllConditionVariable(&changed);
    ReleaseSRWLockExclusive(&lock);
}

// Un pedido al puerto, que se abrió para leer y escribir a la vez. Da falso si el puerto ya no está.
static bool port_do(bool write, void *data, DWORD n, DWORD *done) {
    OVERLAPPED o = {0};
    o.hEvent = CreateEventW(NULL, TRUE, FALSE, NULL);
    *done = 0;
    if (!o.hEvent) return false;
    BOOL ok = write ? WriteFile(port, data, n, NULL, &o) : ReadFile(port, data, n, NULL, &o);
    if (ok || GetLastError() == ERROR_IO_PENDING) ok = GetOverlappedResult(port, &o, done, TRUE);
    CloseHandle(o.hEvent);
    return ok;
}

static DWORD WINAPI far_run(void *arg) {
    (void)arg;
    static uint8_t buf[CHUNK];
    for (;;) {
        if (sock != INVALID_SOCKET) {
            int n = recv(sock, (char *)buf, CHUNK, 0);
            if (n <= 0) { finish(&far_in, n ? LOST : CLOSED); return 0; }
            put(&far_in, buf, (size_t)n);
        } else {
            DWORD n, bad;
            COMSTAT now;
            // Sin nada para leer vuelve cada medio segundo: ahí se nota un cable que se desenchufó.
            if (!port_do(false, buf, CHUNK, &n) || !ClearCommError(port, &bad, &now)) { finish(&far_in, LOST); return 0; }
            if (n) put(&far_in, buf, n);
        }
    }
}

static DWORD WINAPI keys_run(void *arg) {
    (void)arg;
    static wchar_t text[2048];
    static uint8_t out[8192];
    DWORD held = 0;     // Media letra de las que ocupan dos lugares.
    for (;;) {
        DWORD n = 0;
        if (!ReadConsoleW(keyboard, text + held, 2048 - held, &n, NULL)) { finish(&keys_in, CLOSED); return 0; }
        if (!n) { Sleep(10); continue; }
        n += held;
        held = IS_HIGH_SURROGATE(text[n - 1]) ? 1 : 0;
        int k = n > held ? WideCharToMultiByte(CP_UTF8, 0, text, (int)(n - held), (char *)out, sizeof out, NULL, NULL) : 0;
        if (held) text[0] = text[n - 1];
        if (k > 0) put(&keys_in, out, (size_t)k);
    }
}

static DWORD WINAPI send_run(void *arg) {
    (void)arg;
    for (;;) {
        AcquireSRWLockExclusive(&lock);
        while (!queue_len) SleepConditionVariableSRW(&changed, &lock, INFINITE, 0);
        uint8_t *data = queue;
        size_t len = queue_len;
        queue = NULL;
        queue_len = queue_cap = 0;
        ReleaseSRWLockExclusive(&lock);
        for (size_t at = 0; at < len;) {
            int k = (int)(len - at < CHUNK ? len - at : CHUNK);
            DWORD n = 0;
            if (sock != INVALID_SOCKET) { int s = send(sock, (const char *)data + at, k, 0); n = s > 0 ? (DWORD)s : 0; }
            else if (!port_do(true, data + at, (DWORD)k, &n)) n = 0;
            if (!n) { free(data); finish(&far_in, LOST); return 0; }
            at += n;
        }
        free(data);
    }
}

static DWORD WINAPI break_run(void *arg) {
    while (WaitForSingleObject((HANDLE)arg, INFINITE) == WAIT_OBJECT_0) {
        AcquireSRWLockExclusive(&lock);
        break_asked = true;
        WakeAllConditionVariable(&changed);
        ReleaseSRWLockExclusive(&lock);
    }
    return 0;
}

// Se engancha a la consola del panel, que es la del `cmd` que nos lanzó: el programa no tiene una propia.
int32_t bt_line_console(void) {
    AttachConsole(ATTACH_PARENT_PROCESS);
    keyboard = CreateFileW(L"CONIN$", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
    screen = CreateFileW(L"CONOUT$", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
    if (keyboard == INVALID_HANDLE_VALUE || screen == INVALID_HANDLE_VALUE) return 0;
    SetConsoleOutputCP(CP_UTF8);
    // Cada tecla pasa tal cual, también Ctrl+C.
    return SetConsoleMode(keyboard, ENABLE_VIRTUAL_TERMINAL_INPUT)
        && SetConsoleMode(screen, ENABLE_PROCESSED_OUTPUT | ENABLE_WRAP_AT_EOL_OUTPUT | ENABLE_VIRTUAL_TERMINAL_PROCESSING | DISABLE_NEWLINE_AUTO_RETURN);
}

int32_t bt_line_say(const uint8_t *data, size_t len) {
    while (len) {
        DWORD n = 0;
        if (!WriteFile(screen, data, (DWORD)(len < CHUNK ? len : CHUNK), &n, NULL) || !n) return 0;
        data += n;
        len -= n;
    }
    return 1;
}

// Filas y columnas del panel.
int64_t bt_line_size(void) {
    CONSOLE_SCREEN_BUFFER_INFO i;
    if (!GetConsoleScreenBufferInfo(screen, &i)) return 0;
    return (int64_t)(i.srWindow.Bottom - i.srWindow.Top + 1) * 65536 + (i.srWindow.Right - i.srWindow.Left + 1);
}

// El motivo que da Windows, en su idioma. Cuántos bytes ocupa, o 0.
static int64_t reason(DWORD code, uint8_t *out, size_t cap) {
    wchar_t text[512];
    DWORD n = FormatMessageW(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS | FORMAT_MESSAGE_MAX_WIDTH_MASK, NULL, code, 0, text, 512, NULL);
    while (n && text[n - 1] <= L' ') n--;
    int k = n ? WideCharToMultiByte(CP_UTF8, 0, text, (int)n, (char *)out, (int)cap, NULL, NULL) : 0;
    if (k <= 0) k = snprintf((char *)out, cap, "%lu", code);
    return k;
}

// 0 conectado, -1 no existe ese equipo, y si no el largo del motivo.
int64_t bt_line_telnet(const uint8_t *host, size_t len, int32_t to, uint8_t *out, size_t cap) {
    WSADATA w;
    if (WSAStartup(MAKEWORD(2, 2), &w)) return reason(WSASYSNOTREADY, out, cap);
    wchar_t *name = wide(host, len), service[8];
    swprintf(service, 8, L"%d", (int)to);
    ADDRINFOW want = {0}, *list = NULL;
    want.ai_socktype = SOCK_STREAM;
    int bad = name ? GetAddrInfoW(name, service, &want, &list) : WSAENOBUFS;
    free(name);
    if (bad) return bad == WSAHOST_NOT_FOUND || bad == WSANO_DATA ? -1 : reason((DWORD)bad, out, cap);
    for (ADDRINFOW *a = list; a && sock == INVALID_SOCKET; a = a->ai_next) {
        SOCKET s = socket(a->ai_family, a->ai_socktype, a->ai_protocol);
        if (s == INVALID_SOCKET) { bad = WSAGetLastError(); continue; }
        u_long yes = 1, no = 0;
        ioctlsocket(s, FIONBIO, &yes);
        bad = connect(s, a->ai_addr, (int)a->ai_addrlen) ? WSAGetLastError() : 0;
        if (bad == WSAEWOULDBLOCK) {
            fd_set good, wrong;
            FD_ZERO(&good); FD_ZERO(&wrong);
            FD_SET(s, &good); FD_SET(s, &wrong);
            struct timeval limit = {15, 0};
            int n = select(0, NULL, &good, &wrong, &limit), size = sizeof bad;
            bad = WSAETIMEDOUT;
            if (n > 0) getsockopt(s, SOL_SOCKET, SO_ERROR, (char *)&bad, &size);
        }
        if (bad) { closesocket(s); continue; }
        ioctlsocket(s, FIONBIO, &no);
        // Sin esto un equipo que se apaga deja la sesión colgada para siempre.
        DWORD on = 1, idle = 30, every = 10, times = 3;
        setsockopt(s, SOL_SOCKET, SO_KEEPALIVE, (char *)&on, sizeof on);
        setsockopt(s, IPPROTO_TCP, TCP_KEEPIDLE, (char *)&idle, sizeof idle);
        setsockopt(s, IPPROTO_TCP, TCP_KEEPINTVL, (char *)&every, sizeof every);
        setsockopt(s, IPPROTO_TCP, TCP_KEEPCNT, (char *)&times, sizeof times);
        setsockopt(s, IPPROTO_TCP, TCP_NODELAY, (char *)&on, sizeof on);
        sock = s;
    }
    FreeAddrInfoW(list);
    return sock != INVALID_SOCKET ? 0 : reason((DWORD)bad, out, cap);
}

// 0 abierto, -2 lo usa otro programa, -3 no acepta esos parámetros, y si no el largo del motivo.
// `frame` es como "8N1" y `flow` es 0, 1 (RTS/CTS) o 2 (XON/XOFF).
int64_t bt_line_serial(const uint8_t *name, size_t len, uint32_t speed, const uint8_t *frame, size_t frame_len, int32_t flow, uint8_t *out, size_t cap) {
    wchar_t *w = wide(name, len), path[80];
    if (!w || len > 60 || frame_len != 3) { free(w); return -3; }
    // Sin el prefijo solo se encuentran COM1 a COM9.
    swprintf(path, 80, L"\\\\.\\%ls", w);
    free(w);
    // Windows no deja abrir dos veces el mismo puerto.
    HANDLE h = CreateFileW(path, GENERIC_READ | GENERIC_WRITE, 0, NULL, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, NULL);
    if (h == INVALID_HANDLE_VALUE) {
        DWORD why = GetLastError();
        return why == ERROR_ACCESS_DENIED || why == ERROR_SHARING_VIOLATION ? -2 : reason(why, out, cap);
    }
    // Va todo explícito: el puerto puede traer lo que dejó otro programa.
    DCB d = {0};
    d.DCBlength = sizeof d;
    bool ok = GetCommState(h, &d);
    d.BaudRate = speed;
    d.ByteSize = (BYTE)(frame[0] - '0');
    d.Parity = frame[1] == 'E' ? EVENPARITY : frame[1] == 'O' ? ODDPARITY : NOPARITY;
    d.StopBits = frame[2] == '2' ? TWOSTOPBITS : ONESTOPBIT;
    d.fBinary = TRUE;
    d.fParity = d.Parity != NOPARITY;
    d.fOutxCtsFlow = flow == 1;
    d.fRtsControl = flow == 1 ? RTS_CONTROL_HANDSHAKE : RTS_CONTROL_ENABLE;
    d.fOutxDsrFlow = d.fDsrSensitivity = FALSE;
    d.fDtrControl = DTR_CONTROL_ENABLE;
    d.fOutX = d.fInX = flow == 2;
    d.XonChar = 17;
    d.XoffChar = 19;
    d.fTXContinueOnXoff = d.fErrorChar = d.fNull = d.fAbortOnError = FALSE;
    // Leer da lo que haya apenas llega algo, y vuelve sin nada al medio segundo.
    COMMTIMEOUTS t = {MAXDWORD, MAXDWORD, 500, 0, 0};
    if (!ok || !SetCommState(h, &d) || !SetCommTimeouts(h, &t)) { CloseHandle(h); return -3; }
    port = h;
    return 0;
}

// Avisa que la conexión está abierta con el archivo que espera la ventana, y empieza a pasar bytes.
int32_t bt_line_start(void) {
    wchar_t mark[1024];
    DWORD n = GetEnvironmentVariableW(L"BLOODYTERM_UP", mark, 1024);
    if (n > 2 && n < 1024 && mark[0] == L'"') {
        mark[n - 1] = 0;
        const wchar_t *base = wcsrchr(mark, L'\\');
        swprintf(break_name, 128, L"Local\\BloodyTerm-%.80ls", base ? base + 1 : mark + 1);
        HANDLE e = CreateEventW(NULL, FALSE, FALSE, break_name);
        if (e) CreateThread(NULL, 0, break_run, e, 0, NULL);
        HANDLE f = CreateFileW(mark + 1, GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
        if (f != INVALID_HANDLE_VALUE) CloseHandle(f);
    }
    return CreateThread(NULL, 0, far_run, NULL, 0, NULL) && CreateThread(NULL, 0, keys_run, NULL, 0, NULL) && CreateThread(NULL, 0, send_run, NULL, 0, NULL);
}

// Lo próximo que pasa: 0 nada en `ms`, 1 llegó algo, 2 se escribió algo, 3 piden un Break, 4 cerró el otro lado, 5 se cortó,
// 6 se cerró el panel. En los primeros dos, más 16 por la cantidad de bytes.
int64_t bt_line_wait(uint32_t ms, uint8_t *out, size_t cap) {
    int64_t got = 0;
    ULONGLONG until = GetTickCount64() + ms;
    AcquireSRWLockExclusive(&lock);
    for (;;) {
        // Lo que el otro lado todavía no aceptó frena al teclado, no a la pantalla.
        Pipe *p = far_in.len ? &far_in : keys_in.len && queue_len < FAR_CAP ? &keys_in : NULL;
        if (break_asked) { break_asked = false; got = 3; break; }
        if (p) {
            size_t n = p->len < cap ? p->len : cap;
            memcpy(out, p->bytes, n);
            memmove(p->bytes, p->bytes + n, p->len - n);
            p->len -= n;
            got = (int64_t)n * 16 + (p == &far_in ? 1 : 2);
            WakeAllConditionVariable(&changed);
            break;
        }
        if (far_in.state != OPEN) { got = far_in.state == CLOSED ? 4 : 5; break; }
        if (keys_in.state != OPEN && !keys_in.len) { got = 6; break; }
        ULONGLONG now = GetTickCount64();
        if (now >= until) break;
        SleepConditionVariableSRW(&changed, &lock, (DWORD)(until - now), 0);
    }
    ReleaseSRWLockExclusive(&lock);
    return got;
}

void bt_line_send(const uint8_t *data, size_t len) {
    AcquireSRWLockExclusive(&lock);
    if (queue_len + len > queue_cap) {
        size_t cap = (queue_len + len) * 2;
        uint8_t *more = realloc(queue, cap);
        if (more) { queue = more; queue_cap = cap; }
    }
    if (queue_len + len <= queue_cap && len) { memcpy(queue + queue_len, data, len); queue_len += len; }
    WakeAllConditionVariable(&changed);
    ReleaseSRWLockExclusive(&lock);
}

// Un Break en el puerto serie: la línea en cero un rato.
void bt_line_hold(void) {
    SetCommBreak(port);
    Sleep(300);
    ClearCommBreak(port);
}

// Desde la ventana: le pide un Break al puente que avisó con el archivo `mark`.
int32_t bt_line_break(const uint8_t *mark, size_t len) {
    wchar_t *w = wide(mark, len), name[128];
    if (!w) return 0;
    const wchar_t *base = wcsrchr(w, L'\\');
    swprintf(name, 128, L"Local\\BloodyTerm-%.80ls", base ? base + 1 : w);
    free(w);
    HANDLE e = OpenEventW(EVENT_MODIFY_STATE, FALSE, name);
    int32_t ok = e && SetEvent(e);
    if (e) CloseHandle(e);
    return ok;
}

// Los puertos COM que hay ahora, uno por renglón.
uint64_t bt_line_ports(uint8_t *out, size_t cap) {
    HKEY key;
    size_t at = 0;
    if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, L"HARDWARE\\DEVICEMAP\\SERIALCOMM", 0, KEY_QUERY_VALUE, &key)) return 0;
    for (DWORD i = 0;; i++) {
        wchar_t name[256], value[64] = {0};
        DWORD name_len = 256, size = sizeof value - sizeof *value, kind;
        LSTATUS r = RegEnumValueW(key, i, name, &name_len, NULL, &kind, (BYTE *)value, &size);
        if (r == ERROR_MORE_DATA) continue;
        if (r) break;
        if (kind != REG_SZ) continue;
        int n = WideCharToMultiByte(CP_UTF8, 0, value, -1, NULL, 0, NULL, NULL);
        if (n < 2 || at + (size_t)n > cap) continue;
        WideCharToMultiByte(CP_UTF8, 0, value, -1, (char *)out + at, n, NULL, NULL);
        at += (size_t)n;
        out[at - 1] = '\n';
    }
    RegCloseKey(key);
    return at;
}
