// La lista de letras de Windows.
#ifndef UNICODE
#define UNICODE
#endif
#include <windows.h>
#include <wincred.h>
#include <ole2.h>
#include <shellapi.h>
#include <tlhelp32.h>
#include <stdbool.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

typedef struct { uint8_t *out; size_t cap, used; int32_t fixed; } List;

static int CALLBACK each(const LOGFONTW *lf, const TEXTMETRICW *tm, DWORD type, LPARAM arg) {
    List *l = (List *)arg;
    // Las que empiezan con @ son las mismas giradas; las de mapa de bits no se pueden agrandar.
    if (lf->lfFaceName[0] == L'@' || !lf->lfFaceName[0] || lf->lfCharSet == SYMBOL_CHARSET || (type & RASTER_FONTTYPE)) return 1;
    if (l->fixed && (lf->lfPitchAndFamily & 3) != FIXED_PITCH) return 1;
    (void)tm;
    char name[LF_FACESIZE * 4];
    int n = WideCharToMultiByte(CP_UTF8, 0, lf->lfFaceName, -1, name, sizeof name, NULL, NULL) - 1;
    if (n <= 0 || l->used + (size_t)n + 1 > l->cap) return 1;
    // Cada familia viene una vez por alfabeto.
    for (size_t at = 0; at < l->used;) {
        const uint8_t *end = memchr(l->out + at, '\n', l->used - at);
        size_t len = (size_t)(end - (l->out + at));
        if (len == (size_t)n && !memcmp(l->out + at, name, len)) return 1;
        at += len + 1;
    }
    memcpy(l->out + l->used, name, (size_t)n);
    l->out[l->used + (size_t)n] = '\n';
    l->used += (size_t)n + 1;
    return 1;
}

uint64_t bt_fonts(int32_t fixed, uint8_t *out, size_t cap) {
    List l = {out, cap, 0, fixed};
    LOGFONTW want = {0};
    want.lfCharSet = DEFAULT_CHARSET;
    HDC dc = GetDC(NULL);
    if (!dc) return 0;
    EnumFontFamiliesExW(dc, &want, (FONTENUMPROCW)each, (LPARAM)&l, 0);
    ReleaseDC(NULL, dc);
    return l.used;
}

void bt_compact_bar(float *out, size_t n) { (void)out; (void)n; }

// De UTF-8 a lo que usa Windows. Hay que liberarlo.
static wchar_t *wide(const uint8_t *text, size_t len) {
    if (len > 32768) return NULL;
    int n = len ? MultiByteToWideChar(CP_UTF8, 0, (const char *)text, (int)len, NULL, 0) : 0;
    wchar_t *w = calloc((size_t)n + 1, sizeof *w);
    if (w && n) MultiByteToWideChar(CP_UTF8, 0, (const char *)text, (int)len, w, n);
    return w;
}

// El Administrador de credenciales. Queda en esta computadora: no viaja con el perfil a otras del dominio.
int32_t bt_secret_put(const uint8_t *key, size_t key_len, const uint8_t *value, size_t len) {
    if (len > CRED_MAX_CREDENTIAL_BLOB_SIZE) return 0;
    wchar_t *name = wide(key, key_len);
    if (!name) return 0;
    CREDENTIALW c = {0};
    c.Type = CRED_TYPE_GENERIC;
    c.TargetName = name;
    c.UserName = L"BloodyTerm";
    c.CredentialBlob = (BYTE *)value;
    c.CredentialBlobSize = (DWORD)len;
    c.Persist = CRED_PERSIST_LOCAL_MACHINE;
    BOOL ok = CredWriteW(&c, 0);
    free(name);
    return ok ? 1 : 0;
}

// Cuántos bytes tiene, o -1 si no está.
int64_t bt_secret_get(const uint8_t *key, size_t key_len, uint8_t *out, size_t cap) {
    wchar_t *name = wide(key, key_len);
    CREDENTIALW *c = NULL;
    int64_t n = -1;
    if (name && CredReadW(name, CRED_TYPE_GENERIC, 0, &c)) {
        if (c->CredentialBlobSize <= cap) {
            n = c->CredentialBlobSize;
            if (n) memcpy(out, c->CredentialBlob, (size_t)n);
        }
        SecureZeroMemory(c->CredentialBlob, c->CredentialBlobSize);
        CredFree(c);
    }
    free(name);
    return n;
}

void bt_secret_drop(const uint8_t *key, size_t key_len) {
    wchar_t *name = wide(key, key_len);
    if (name) CredDeleteW(name, CRED_TYPE_GENERIC, 0);
    free(name);
}

// Pregunta en la consola del ssh que nos llamó: el programa no tiene una propia. Da los bytes de la respuesta, o -1.
int64_t bt_ask(const uint8_t *prompt, size_t len, int32_t show, uint8_t *out, size_t cap) {
    // Engancharse a una consola puede cambiar la salida, y la nuestra es por donde se le contesta a ssh.
    HANDLE in0 = GetStdHandle(STD_INPUT_HANDLE), out0 = GetStdHandle(STD_OUTPUT_HANDLE), err0 = GetStdHandle(STD_ERROR_HANDLE);
    BOOL ours = AttachConsole(ATTACH_PARENT_PROCESS);
    SetStdHandle(STD_INPUT_HANDLE, in0);
    SetStdHandle(STD_OUTPUT_HANDLE, out0);
    SetStdHandle(STD_ERROR_HANDLE, err0);
    HANDLE in = CreateFileW(L"CONIN$", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
    HANDLE screen = CreateFileW(L"CONOUT$", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
    int64_t got = -1;
    DWORD mode = 0, n = 0;
    if (in != INVALID_HANDLE_VALUE && screen != INVALID_HANDLE_VALUE && GetConsoleMode(in, &mode)) {
        wchar_t *text = wide(prompt, len);
        if (text) WriteConsoleW(screen, text, (DWORD)wcslen(text), &n, NULL);
        free(text);
        SetConsoleMode(in, ENABLE_PROCESSED_INPUT | ENABLE_LINE_INPUT | (show ? ENABLE_ECHO_INPUT : 0));
        FlushConsoleInputBuffer(in);
        wchar_t line[1024];
        if (ReadConsoleW(in, line, 1023, &n, NULL) && n > 0) {
            while (n > 0 && (line[n - 1] == L'\r' || line[n - 1] == L'\n')) n--;
            int k = n ? WideCharToMultiByte(CP_UTF8, 0, line, (int)n, (char *)out, (int)cap, NULL, NULL) : 0;
            if (k > 0 || !n) got = k;
        }
        SecureZeroMemory(line, sizeof line);
        SetConsoleMode(in, mode);
        if (!show) WriteConsoleW(screen, L"\r\n", 2, &n, NULL);
    }
    if (in != INVALID_HANDLE_VALUE) CloseHandle(in);
    if (screen != INVALID_HANDLE_VALUE) CloseHandle(screen);
    if (ours) FreeConsole();
    return got;
}

// Termina al ssh que nos llamó, y a nadie más.
int32_t bt_quit_ssh(void) {
    HANDLE all = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (all == INVALID_HANDLE_VALUE) return 0;
    PROCESSENTRY32W p = {0};
    p.dwSize = sizeof p;
    DWORD me = GetCurrentProcessId(), parent = 0;
    for (BOOL ok = Process32FirstW(all, &p); ok; ok = Process32NextW(all, &p)) if (p.th32ProcessID == me) parent = p.th32ParentProcessID;
    int32_t done = 0;
    p.dwSize = sizeof p;
    for (BOOL ok = parent != 0 && Process32FirstW(all, &p); ok; ok = Process32NextW(all, &p)) {
        if (p.th32ProcessID != parent || lstrcmpiW(p.szExeFile, L"ssh.exe")) continue;
        HANDLE h = OpenProcess(PROCESS_TERMINATE | PROCESS_QUERY_LIMITED_INFORMATION, FALSE, parent);
        FILETIME his, mine, x, y, z;
        // Windows reusa los números: si nació después que nosotros, no es el que nos llamó.
        if (h && GetProcessTimes(h, &his, &x, &y, &z) && GetProcessTimes(GetCurrentProcess(), &mine, &x, &y, &z) && CompareFileTime(&his, &mine) <= 0) done = TerminateProcess(h, 255) ? 1 : 0;
        if (h) CloseHandle(h);
        break;
    }
    CloseHandle(all);
    return done;
}

// Elegir el acento de una letra que se mantiene apretada es de macOS.
void bt_hold_letters(int32_t on) { (void)on; }

// Archivos arrastrados desde el Explorador. Windows llama a este objeto en el hilo de la ventana, mientras ella lee sus
// mensajes; acá solo se anota, y la app pregunta en cada vuelta con `bt_drop_zone`.
static float drop_area[4];      // En partes de la ventana.
static int drop_over, drop_files;
static uint8_t *dropped;        // Rutas, cada una terminada en cero.
static size_t dropped_len;
static HWND drop_window;

static DWORD drag_over(POINTL at) {
    POINT p = {at.x, at.y};
    RECT r;
    drop_over = 0;
    if (drop_files && ScreenToClient(drop_window, &p) && GetClientRect(drop_window, &r) && r.right > 0 && r.bottom > 0) {
        float x = (float)p.x / (float)r.right, y = (float)p.y / (float)r.bottom;
        drop_over = x >= drop_area[0] && x < drop_area[0] + drop_area[2] && y >= drop_area[1] && y < drop_area[1] + drop_area[3];
    }
    return drop_over ? DROPEFFECT_COPY : DROPEFFECT_NONE;
}

static FORMATETC file_list = {CF_HDROP, NULL, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};

static HRESULT STDMETHODCALLTYPE drop_query(IDropTarget *me, REFIID id, void **out) {
    static const GUID unknown = {0, 0, 0, {0xC0, 0, 0, 0, 0, 0, 0, 0x46}}, target = {0x122, 0, 0, {0xC0, 0, 0, 0, 0, 0, 0, 0x46}};
    bool ours = !memcmp(id, &unknown, sizeof unknown) || !memcmp(id, &target, sizeof target);
    *out = ours ? me : NULL;
    return ours ? S_OK : E_NOINTERFACE;
}
// Vive tanto como el programa: no hace falta contar quién lo usa.
static ULONG STDMETHODCALLTYPE drop_ref(IDropTarget *me) { (void)me; return 1; }

static HRESULT STDMETHODCALLTYPE drop_enter(IDropTarget *me, IDataObject *data, DWORD keys, POINTL at, DWORD *effect) {
    (void)me; (void)keys;
    drop_files = (*effect & DROPEFFECT_COPY) && data->lpVtbl->QueryGetData(data, &file_list) == S_OK;
    *effect = drag_over(at);
    return S_OK;
}
static HRESULT STDMETHODCALLTYPE drop_move(IDropTarget *me, DWORD keys, POINTL at, DWORD *effect) {
    (void)me; (void)keys;
    *effect = drag_over(at);
    return S_OK;
}
static HRESULT STDMETHODCALLTYPE drop_leave(IDropTarget *me) { (void)me; drop_over = drop_files = 0; return S_OK; }

static HRESULT STDMETHODCALLTYPE drop_land(IDropTarget *me, IDataObject *data, DWORD keys, POINTL at, DWORD *effect) {
    (void)me; (void)keys;
    STGMEDIUM m = {0};
    *effect = drag_over(at);
    drop_over = drop_files = 0;
    if (*effect == DROPEFFECT_NONE) return S_OK;
    *effect = DROPEFFECT_NONE;
    if (data->lpVtbl->GetData(data, &file_list, &m) != S_OK) return S_OK;
    HDROP list = (HDROP)m.hGlobal;
    UINT count = DragQueryFileW(list, 0xFFFFFFFF, NULL, 0);
    for (UINT i = 0; i < count; i++) {
        UINT len = DragQueryFileW(list, i, NULL, 0);
        wchar_t *path = calloc((size_t)len + 1, sizeof *path);
        if (!path) break;
        DragQueryFileW(list, i, path, len + 1);
        int n = WideCharToMultiByte(CP_UTF8, 0, path, -1, NULL, 0, NULL, NULL);
        uint8_t *more = n > 1 ? realloc(dropped, dropped_len + (size_t)n) : NULL;
        if (more) {
            dropped = more;
            WideCharToMultiByte(CP_UTF8, 0, path, -1, (char *)dropped + dropped_len, n, NULL, NULL);
            dropped_len += (size_t)n;
            *effect = DROPEFFECT_COPY;
        }
        free(path);
    }
    ReleaseStgMedium(&m);
    return S_OK;
}

static IDropTargetVtbl drop_calls = {drop_query, drop_ref, drop_ref, drop_enter, drop_move, drop_leave, drop_land};
static IDropTarget drop_target = {&drop_calls};

int64_t bt_drop_zone(uint64_t window, const float *zone, size_t n) {
    static bool tried;
    if (n < 4 || !window) return 0;
    if (!tried) {
        tried = true;
        drop_window = (HWND)(uintptr_t)window;
        // Si no se puede, la app anda igual, sin arrastrar desde afuera.
        if (SUCCEEDED(OleInitialize(NULL))) RegisterDragDrop(drop_window, &drop_target);
    }
    memcpy(drop_area, zone, sizeof drop_area);
    if (zone[2] <= 0) drop_over = 0;
    return (int64_t)dropped_len * 16 + (drop_over ? 1 : 0);
}

uint64_t bt_drop_take(uint8_t *out, size_t cap) {
    size_t n = dropped_len;
    if (n > cap) return 0;
    if (n) memcpy(out, dropped, n);
    free(dropped);
    dropped = NULL;
    dropped_len = 0;
    return n;
}

// Arrastrar del servidor hacia afuera es de macOS.
int32_t bt_drag_out(const uint8_t *data, size_t n) { (void)data; (void)n; return 0; }
int32_t bt_drag_left(void) { return 0; }
int64_t bt_drag_waiting(void) { return 0; }
uint64_t bt_drag_take(uint8_t *out, size_t cap) { (void)out; (void)cap; return 0; }
void bt_drag_done(int64_t id, int32_t ok) { (void)id; (void)ok; }
