// La lista de letras de Windows.
#define _CRT_SECURE_NO_WARNINGS
#ifndef UNICODE
#define UNICODE
#endif
#include <windows.h>
#include <wincred.h>
#include <ole2.h>
#include <shellapi.h>
#include <shlobj.h>
#include <tlhelp32.h>
#include <stdbool.h>
#include <stdlib.h>
#include <stdio.h>
#include <wchar.h>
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
        SetConsoleMode(in, ENABLE_PROCESSED_INPUT | ENABLE_LINE_INPUT | (show == 1 ? ENABLE_ECHO_INPUT : 0));
        FlushConsoleInputBuffer(in);
        // El aviso para la ventana: enseguida puede llegar la contraseña.
        wchar_t note[1024];
        DWORD m = show == 2 ? GetEnvironmentVariableW(L"BLOODYTERM_ASK_NOTE", note, 1024) : 0;
        if (m > 0 && m < 1024) {
            HANDLE f = CreateFileW(note, GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
            if (f != INVALID_HANDLE_VALUE) CloseHandle(f);
        }
        wchar_t line[1024];
        if (ReadConsoleW(in, line, 1023, &n, NULL) && n > 0) {
            while (n > 0 && (line[n - 1] == L'\r' || line[n - 1] == L'\n')) n--;
            int k = n ? WideCharToMultiByte(CP_UTF8, 0, line, (int)n, (char *)out, (int)cap, NULL, NULL) : 0;
            if (k > 0 || !n) got = k;
        }
        SecureZeroMemory(line, sizeof line);
        SetConsoleMode(in, mode);
        if (show != 1) WriteConsoleW(screen, L"\r\n", 2, &n, NULL);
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
void bt_prefer_x11(int32_t on) { (void)on; }

// Archivos arrastrados desde el Explorador. Windows llama a este objeto en el hilo de la ventana, mientras ella lee sus
// mensajes; acá solo se anota, y la app pregunta en cada vuelta con `bt_drop_zone`.
static float drop_area[2][4];   // Servidor y este equipo, en partes de la ventana.
static int drop_over[2], drop_files;
static bool own_dropped;        // Lo nuestro se soltó en el panel de este equipo.
static volatile LONG own_drag;  // Hay un arrastre nuestro en marcha.
static uint8_t *dropped;        // Rutas, cada una terminada en cero.
static size_t dropped_len;
static HWND drop_window;

static DWORD drag_over(POINTL at) {
    POINT p = {at.x, at.y};
    RECT r;
    // Lo que salió del servidor solo se puede soltar de este lado, y lo de afuera solo en el servidor.
    int side = own_drag ? 1 : 0;
    drop_over[0] = drop_over[1] = 0;
    if (drop_files && ScreenToClient(drop_window, &p) && GetClientRect(drop_window, &r) && r.right > 0 && r.bottom > 0) {
        float x = (float)p.x / (float)r.right, y = (float)p.y / (float)r.bottom, *in = drop_area[side];
        drop_over[side] = x >= in[0] && x < in[0] + in[2] && y >= in[1] && y < in[1] + in[3];
    }
    return drop_over[side] ? DROPEFFECT_COPY : DROPEFFECT_NONE;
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
static HRESULT STDMETHODCALLTYPE drop_leave(IDropTarget *me) { (void)me; drop_over[0] = drop_over[1] = drop_files = 0; return S_OK; }

static HRESULT STDMETHODCALLTYPE drop_land(IDropTarget *me, IDataObject *data, DWORD keys, POINTL at, DWORD *effect) {
    (void)me; (void)keys;
    STGMEDIUM m = {0};
    *effect = drag_over(at);
    drop_over[0] = drop_over[1] = drop_files = 0;
    if (*effect == DROPEFFECT_NONE) return S_OK;
    if (own_drag) { own_dropped = true; return S_OK; }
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
    if (n < 8 || !window) return 0;
    if (!tried) {
        tried = true;
        drop_window = (HWND)(uintptr_t)window;
        // Si no se puede, la app anda igual, sin arrastrar desde afuera.
        if (SUCCEEDED(OleInitialize(NULL))) RegisterDragDrop(drop_window, &drop_target);
    }
    memcpy(drop_area, zone, sizeof drop_area);
    if (zone[2] <= 0) drop_over[0] = 0;
    if (zone[6] <= 0 || !own_drag) drop_over[1] = 0;
    // Primero si sigue: cuando termina, lo que se soltó ya está anotado.
    int64_t state = own_drag ? 8 : 0;
    state += (int64_t)dropped_len * 16 + (drop_over[0] ? 1 : 0) + (drop_over[1] ? 2 : 0) + (own_dropped ? 4 : 0);
    own_dropped = false;
    return state;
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

// Arrastrar del servidor hacia afuera. Windows no dice dónde se soltó: pide los archivos ya hechos. Recién ahí se bajan a una
// carpeta temporal, el Explorador los copia de ella y después se borra. Cada arrastre tiene su hilo: el Explorador espera en
// ese, y la ventana sigue andando, que es la que baja.
typedef struct Out Out;

// IDataObjectAsyncCapability, que no todos los encabezados traen en C.
typedef struct {
    HRESULT (STDMETHODCALLTYPE *query)(void *, REFIID, void **);
    ULONG (STDMETHODCALLTYPE *add)(void *);
    ULONG (STDMETHODCALLTYPE *release)(void *);
    HRESULT (STDMETHODCALLTYPE *set_mode)(void *, BOOL);
    HRESULT (STDMETHODCALLTYPE *get_mode)(void *, BOOL *);
    HRESULT (STDMETHODCALLTYPE *start)(void *, IBindCtx *);
    HRESULT (STDMETHODCALLTYPE *running)(void *, BOOL *);
    HRESULT (STDMETHODCALLTYPE *end)(void *, HRESULT, IBindCtx *, DWORD);
} AsyncCalls;

typedef struct { const void *calls; Out *of; } Face;

struct Out {
    Face data, async, source;   // Lo mismo, visto por cada interfaz.
    LONG refs;
    char **parts;               // El equipo y, por cada cosa, "f" o "d" y su ruta en el servidor.
    size_t count;               // Cuántas cosas.
    wchar_t **paths;            // Dónde quedan acá.
    bool *good;
    int64_t first;              // Número del primer pedido.
    size_t left;                // Cuántos faltan.
    HANDLE ready;
    wchar_t dir[MAX_PATH + 64];
    bool released, asked, busy;
    DWORD window_thread;
    Out *next;
};

static SRWLOCK out_lock = SRWLOCK_INIT;     // Cuida lo que sigue, y `good` y `left` de cada uno.
static Out *outs;
static uint8_t *out_asked;                  // Pedidos: número, equipo, tipo, origen y destino, cada uno terminado en cero.
static size_t out_len, out_cap;
static int64_t out_last;

static bool ask_text(const char *s) {
    size_t n = strlen(s) + 1;
    if (out_len + n > out_cap) {
        size_t cap = (out_len + n) * 2;
        uint8_t *more = realloc(out_asked, cap);
        if (!more) return false;
        out_asked = more;
        out_cap = cap;
    }
    memcpy(out_asked + out_len, s, n);
    out_len += n;
    return true;
}

// Borra una carpeta nuestra con lo que tenga, sin seguir enlaces. `path` empieza con \\?\ para que no importe el largo.
static void wipe(const wchar_t *path) {
    size_t n = wcslen(path);
    wchar_t *one = calloc(n + MAX_PATH + 3, sizeof *one);
    if (!one) return;
    WIN32_FIND_DATAW f;
    wcscpy(one, path);
    wcscpy(one + n, L"\\*");
    HANDLE h = FindFirstFileW(one, &f);
    if (h != INVALID_HANDLE_VALUE) {
        do {
            if (!wcscmp(f.cFileName, L".") || !wcscmp(f.cFileName, L"..")) continue;
            wcscpy(one + n + 1, f.cFileName);
            bool folder = f.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY, link = f.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT;
            if (folder && !link) { wipe(one); continue; }
            if (!link && (f.dwFileAttributes & FILE_ATTRIBUTE_READONLY)) SetFileAttributesW(one, FILE_ATTRIBUTE_NORMAL);
            if (folder) RemoveDirectoryW(one); else DeleteFileW(one);
        } while (FindNextFileW(h, &f));
        FindClose(h);
    }
    if (GetFileAttributesW(path) & FILE_ATTRIBUTE_READONLY) SetFileAttributesW(path, FILE_ATTRIBUTE_NORMAL);
    RemoveDirectoryW(path);
    free(one);
}

static bool temp_place(wchar_t *out, size_t cap) {
    wchar_t raw[MAX_PATH + 1];
    DWORD n = GetTempPathW(MAX_PATH + 1, raw);
    if (!n || n > MAX_PATH) return false;
    n = GetLongPathNameW(raw, out, (DWORD)cap);
    return n && n < cap;
}

// Si el programa se cerró a la mitad, su carpeta quedó: la borra el próximo que arrastre.
static void wipe_old(void) {
    wchar_t temp[MAX_PATH + 1], find[MAX_PATH + 64], path[MAX_PATH * 2 + 8];
    if (!temp_place(temp, MAX_PATH + 1)) return;
    swprintf(find, MAX_PATH + 64, L"%lsBloodyTerm-drag-*", temp);
    WIN32_FIND_DATAW f;
    HANDLE h = FindFirstFileW(find, &f);
    if (h == INVALID_HANDLE_VALUE) return;
    do {
        DWORD pid = (DWORD)wcstoul(f.cFileName + 16, NULL, 10);
        if (!pid || !(f.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) || (f.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) continue;
        HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
        if (p) { CloseHandle(p); continue; }
        if (GetLastError() != ERROR_INVALID_PARAMETER) continue;
        swprintf(path, MAX_PATH * 2 + 8, L"\\\\?\\%ls%ls", temp, f.cFileName);
        wipe(path);
    } while (FindNextFileW(h, &f));
    FindClose(h);
}

// Pide bajar todo. La ventana lo ve en su próxima vuelta.
static bool out_ask(Out *o) {
    wchar_t temp[MAX_PATH + 1];
    if (!temp_place(temp, MAX_PATH + 1)) return false;
    swprintf(o->dir, MAX_PATH + 64, L"%lsBloodyTerm-drag-%lu-%llu", temp, GetCurrentProcessId(), (unsigned long long)GetTickCount64());
    if (!CreateDirectoryW(o->dir, NULL)) { o->dir[0] = 0; return false; }
    for (size_t i = 0; i < o->count; i++) {
        const char *from = o->parts[2 + i * 2], *name = strrchr(from, '/');
        name = name ? name + 1 : from;
        wchar_t *w = wide((const uint8_t *)name, strlen(name));
        size_t n = w ? wcslen(o->dir) + wcslen(w) + 2 : 0;
        o->paths[i] = n ? calloc(n, sizeof(wchar_t)) : NULL;
        if (o->paths[i]) swprintf(o->paths[i], n, L"%ls\\%ls", o->dir, w);
        free(w);
        if (!o->paths[i]) return false;
    }
    bool ok = true;
    AcquireSRWLockExclusive(&out_lock);
    size_t before = out_len;
    o->first = out_last + 1;
    for (size_t i = 0; ok && i < o->count; i++) {
        char id[24];
        snprintf(id, sizeof id, "%lld", (long long)(o->first + (int64_t)i));
        int n = WideCharToMultiByte(CP_UTF8, 0, o->paths[i], -1, NULL, 0, NULL, NULL);
        char *to = n > 0 ? calloc((size_t)n, 1) : NULL;
        if (to) WideCharToMultiByte(CP_UTF8, 0, o->paths[i], -1, to, n, NULL, NULL);
        ok = to && ask_text(id) && ask_text(o->parts[0]) && ask_text(o->parts[1 + i * 2]) && ask_text(o->parts[2 + i * 2]) && ask_text(to);
        free(to);
    }
    if (ok) { out_last += (int64_t)o->count; o->left = o->count; } else out_len = before;
    ReleaseSRWLockExclusive(&out_lock);
    if (ok) PostMessageW(drop_window, WM_NULL, 0, 0);
    return ok;
}

// Espera sin dejar de atender a este hilo. Lo que ya estaba en la cola también cuenta: si el Explorador pide los archivos justo
// cuando termina el arrastre, Windows da ese pedido por visto y esperando sólo lo nuevo no se atendía nunca.
static void pump(HANDLE until, DWORD ms) {
    MsgWaitForMultipleObjectsEx(until ? 1 : 0, until ? &until : NULL, ms, QS_ALLINPUT, MWMO_INPUTAVAILABLE);
    MSG m;
    while (PeekMessageW(&m, NULL, 0, 0, PM_REMOVE)) { TranslateMessage(&m); DispatchMessageW(&m); }
}

// Las rutas de lo que llegó, como las quiere el Explorador.
static HRESULT out_list(Out *o, STGMEDIUM *m) {
    size_t chars = 1, any = 0;
    for (size_t i = 0; i < o->count; i++) if (o->good[i]) { chars += wcslen(o->paths[i]) + 1; any++; }
    // Lo que falló ya lo dice la app.
    if (!any) return HRESULT_FROM_WIN32(ERROR_CANCELLED);
    HGLOBAL h = GlobalAlloc(GHND, sizeof(DROPFILES) + chars * sizeof(wchar_t));
    DROPFILES *d = h ? GlobalLock(h) : NULL;
    if (!d) return E_OUTOFMEMORY;
    d->pFiles = sizeof *d;
    d->fWide = TRUE;
    wchar_t *at = (wchar_t *)(d + 1);
    for (size_t i = 0; i < o->count; i++) if (o->good[i]) { wcscpy(at, o->paths[i]); at += wcslen(at) + 1; }
    GlobalUnlock(h);
    m->tymed = TYMED_HGLOBAL;
    m->hGlobal = h;
    m->pUnkForRelease = NULL;
    return S_OK;
}

static Out *out_of(void *me) { return ((Face *)me)->of; }
static ULONG STDMETHODCALLTYPE out_add(void *me) { return (ULONG)InterlockedIncrement(&out_of(me)->refs); }
static ULONG STDMETHODCALLTYPE out_release(void *me) {
    Out *o = out_of(me);
    LONG n = InterlockedDecrement(&o->refs);
    if (n) return (ULONG)n;
    for (size_t i = 0; o->parts && i < 1 + o->count * 2; i++) free(o->parts[i]);
    for (size_t i = 0; o->paths && i < o->count; i++) free(o->paths[i]);
    free(o->parts); free(o->paths); free(o->good);
    if (o->ready) CloseHandle(o->ready);
    free(o);
    return 0;
}
static HRESULT STDMETHODCALLTYPE out_query(void *me, REFIID id, void **out) {
    static const GUID unknown = {0, 0, 0, {0xC0, 0, 0, 0, 0, 0, 0, 0x46}}, data = {0x10E, 0, 0, {0xC0, 0, 0, 0, 0, 0, 0, 0x46}},
        source = {0x121, 0, 0, {0xC0, 0, 0, 0, 0, 0, 0, 0x46}}, async = {0x3D8B0590, 0xF691, 0x11D2, {0x8E, 0xA9, 0, 0x60, 0x97, 0xDF, 0x5B, 0xD4}};
    Out *o = out_of(me);
    Face *f = !memcmp(id, &unknown, sizeof unknown) || !memcmp(id, &data, sizeof data) ? &o->data
        : !memcmp(id, &async, sizeof async) ? &o->async : !memcmp(id, &source, sizeof source) ? &o->source : NULL;
    *out = f;
    if (!f) return E_NOINTERFACE;
    out_add(f);
    return S_OK;
}

static HRESULT STDMETHODCALLTYPE out_has(IDataObject *me, FORMATETC *f) {
    (void)me;
    return f->cfFormat == CF_HDROP && (f->tymed & TYMED_HGLOBAL) && f->dwAspect == DVASPECT_CONTENT ? S_OK : DV_E_FORMATETC;
}
static HRESULT STDMETHODCALLTYPE out_get(IDataObject *me, FORMATETC *f, STGMEDIUM *m) {
    Out *o = out_of(me);
    memset(m, 0, sizeof *m);
    if (out_has(me, f) != S_OK) return DV_E_FORMATETC;
    // Mientras se arrastra el Explorador ya pregunta, y con su ventana esperando. Solo se baja cuando avisa que lo va a copiar
    // desde otro hilo.
    if (!o->released || !o->busy) return DV_E_FORMATETC;
    if (!o->asked) {
        o->asked = true;
        if (!out_ask(o)) SetEvent(o->ready);
    }
    while (WaitForSingleObject(o->ready, 0) != WAIT_OBJECT_0) pump(o->ready, INFINITE);
    return out_list(o, m);
}
static HRESULT STDMETHODCALLTYPE out_here(IDataObject *me, FORMATETC *f, STGMEDIUM *m) { (void)me; (void)f; (void)m; return DATA_E_FORMATETC; }
static HRESULT STDMETHODCALLTYPE out_same(IDataObject *me, FORMATETC *f, FORMATETC *g) { (void)me; (void)f; g->ptd = NULL; return E_NOTIMPL; }
static HRESULT STDMETHODCALLTYPE out_set(IDataObject *me, FORMATETC *f, STGMEDIUM *m, BOOL ours) { (void)me; (void)f; (void)m; (void)ours; return E_NOTIMPL; }
static HRESULT STDMETHODCALLTYPE out_each(IDataObject *me, DWORD way, IEnumFORMATETC **out) {
    (void)me;
    *out = NULL;
    return way == DATADIR_GET ? SHCreateStdEnumFmtEtc(1, &file_list, out) : E_NOTIMPL;
}
static HRESULT STDMETHODCALLTYPE out_advise(IDataObject *me, FORMATETC *f, DWORD a, IAdviseSink *s, DWORD *c) { (void)me; (void)f; (void)a; (void)s; (void)c; return OLE_E_ADVISENOTSUPPORTED; }
static HRESULT STDMETHODCALLTYPE out_unadvise(IDataObject *me, DWORD c) { (void)me; (void)c; return OLE_E_ADVISENOTSUPPORTED; }
static HRESULT STDMETHODCALLTYPE out_advises(IDataObject *me, IEnumSTATDATA **e) { (void)me; (void)e; return OLE_E_ADVISENOTSUPPORTED; }

static HRESULT STDMETHODCALLTYPE out_set_mode(void *me, BOOL on) { (void)me; (void)on; return S_OK; }
static HRESULT STDMETHODCALLTYPE out_get_mode(void *me, BOOL *on) { (void)me; *on = VARIANT_TRUE; return S_OK; }
static HRESULT STDMETHODCALLTYPE out_start(void *me, IBindCtx *c) { (void)c; out_of(me)->busy = true; return S_OK; }
static HRESULT STDMETHODCALLTYPE out_running(void *me, BOOL *on) { *on = out_of(me)->busy ? VARIANT_TRUE : VARIANT_FALSE; return S_OK; }
static HRESULT STDMETHODCALLTYPE out_end(void *me, HRESULT r, IBindCtx *c, DWORD e) { (void)r; (void)c; (void)e; out_of(me)->busy = false; return S_OK; }

static HRESULT STDMETHODCALLTYPE out_more(IDropSource *me, BOOL esc, DWORD keys) {
    if (esc) return DRAGDROP_S_CANCEL;
    if (keys & MK_LBUTTON) return S_OK;
    out_of(me)->released = true;
    return DRAGDROP_S_DROP;
}
static HRESULT STDMETHODCALLTYPE out_cursor(IDropSource *me, DWORD e) { (void)me; (void)e; return DRAGDROP_S_USEDEFAULTCURSORS; }

static const IDataObjectVtbl data_calls = {(void *)out_query, (void *)out_add, (void *)out_release, out_get, out_here, out_has, out_same, out_set, out_each, out_advise, out_unadvise, out_advises};
static const AsyncCalls async_calls = {out_query, out_add, out_release, out_set_mode, out_get_mode, out_start, out_running, out_end};
static const IDropSourceVtbl source_calls = {(void *)out_query, (void *)out_add, (void *)out_release, out_more, out_cursor};

static DWORD WINAPI out_run(void *arg) {
    Out *o = arg;
    MSG m;
    PeekMessageW(&m, NULL, 0, 0, PM_NOREMOVE);
    bool ole = SUCCEEDED(OleInitialize(NULL));
    if (ole) {
        // El botón se apretó en el hilo de la ventana: sin compartir su teclado y mouse, el arrastre terminaría enseguida.
        BOOL joined = AttachThreadInput(GetCurrentThreadId(), o->window_thread, TRUE);
        DWORD effect = 0;
        if (joined) {
            DoDragDrop((IDataObject *)&o->data, (IDropSource *)&o->source, DROPEFFECT_COPY, &effect);
            AttachThreadInput(GetCurrentThreadId(), o->window_thread, FALSE);
        }
    }
    InterlockedExchange(&own_drag, 0);
    PostMessageW(drop_window, WM_NULL, 0, 0);
    // El Explorador sigue solo, y si se cierra suelta lo que tenía.
    while (ole && o->busy && InterlockedCompareExchange(&o->refs, 0, 0) > 1) pump(NULL, 1000);
    if (ole) CoDisconnectObject((IUnknown *)&o->data, 0);
    AcquireSRWLockExclusive(&out_lock);
    for (Out **at = &outs; *at; at = &(*at)->next) if (*at == o) { *at = o->next; break; }
    ReleaseSRWLockExclusive(&out_lock);
    if (o->dir[0]) {
        wchar_t path[MAX_PATH + 72];
        swprintf(path, MAX_PATH + 72, L"\\\\?\\%ls", o->dir);
        wipe(path);
    }
    wipe_old();
    out_release(&o->data);
    if (ole) OleUninitialize();
    return 0;
}

int32_t bt_drag_out(const uint8_t *data, size_t n) {
    if (own_drag || !drop_window || !n || data[n - 1] || !(GetAsyncKeyState(GetSystemMetrics(SM_SWAPBUTTON) ? VK_RBUTTON : VK_LBUTTON) & 0x8000)) return 0;
    size_t parts = 0;
    for (size_t i = 0; i < n; i++) parts += !data[i];
    if (parts < 3 || !(parts & 1)) return 0;
    Out *o = calloc(1, sizeof *o);
    if (!o) return 0;
    o->data = (Face){&data_calls, o};
    o->async = (Face){&async_calls, o};
    o->source = (Face){&source_calls, o};
    o->refs = 1;
    o->count = (parts - 1) / 2;
    o->window_thread = GetCurrentThreadId();
    o->parts = calloc(parts, sizeof *o->parts);
    o->paths = calloc(o->count, sizeof *o->paths);
    o->good = calloc(o->count, sizeof *o->good);
    o->ready = CreateEventW(NULL, TRUE, FALSE, NULL);
    bool ok = o->parts && o->paths && o->good && o->ready;
    for (size_t i = 0, at = 0; ok && i < parts; i++) {
        o->parts[i] = _strdup((const char *)data + at);
        ok = o->parts[i] != NULL;
        at += strlen((const char *)data + at) + 1;
    }
    HANDLE thread = NULL;
    if (ok) {
        own_dropped = false;
        InterlockedExchange(&own_drag, 1);
        AcquireSRWLockExclusive(&out_lock);
        o->next = outs;
        outs = o;
        ReleaseSRWLockExclusive(&out_lock);
        thread = CreateThread(NULL, 0, out_run, o, 0, NULL);
        if (!thread) {
            AcquireSRWLockExclusive(&out_lock);
            outs = o->next;
            ReleaseSRWLockExclusive(&out_lock);
            InterlockedExchange(&own_drag, 0);
        }
    }
    if (!thread) { out_release(&o->data); return 0; }
    CloseHandle(thread);
    return 1;
}

// También cuenta como afuera otra ventana que la tape.
int32_t bt_drag_left(void) {
    POINT p;
    return drop_window && GetCursorPos(&p) && GetAncestor(WindowFromPoint(p), GA_ROOT) != drop_window ? 1 : 0;
}

int64_t bt_drag_waiting(void) {
    AcquireSRWLockShared(&out_lock);
    int64_t n = (int64_t)out_len;
    ReleaseSRWLockShared(&out_lock);
    return n;
}

uint64_t bt_drag_take(uint8_t *out, size_t cap) {
    AcquireSRWLockExclusive(&out_lock);
    size_t n = out_len <= cap ? out_len : 0;
    if (n) { memcpy(out, out_asked, n); out_len = 0; }
    ReleaseSRWLockExclusive(&out_lock);
    return n;
}

// Avisa que algo ya está entero, o que no va a estar. Con el último, el Explorador recibe la lista.
void bt_drag_done(int64_t id, int32_t ok) {
    AcquireSRWLockExclusive(&out_lock);
    for (Out *o = outs; o; o = o->next) {
        if (!o->left || id < o->first || id >= o->first + (int64_t)o->count) continue;
        o->good[id - o->first] = ok != 0;
        if (!--o->left) SetEvent(o->ready);
        break;
    }
    ReleaseSRWLockExclusive(&out_lock);
}

// Agrega un renglón con la versión y el programa, si está.
static size_t add_python(const wchar_t *version, const wchar_t *path, uint8_t *out, size_t cap, size_t at) {
    wchar_t line[MAX_PATH + 40];
    if (GetFileAttributesW(path) == INVALID_FILE_ATTRIBUTES) return at;
    if (_snwprintf(line, MAX_PATH + 40, L"%.20ls\t%ls\n", version, path) < 0) return at;
    line[MAX_PATH + 39] = 0;
    int n = WideCharToMultiByte(CP_UTF8, 0, line, -1, NULL, 0, NULL, NULL) - 1;
    if (n < 1 || at + (size_t)n + 1 > cap) return at;
    WideCharToMultiByte(CP_UTF8, 0, line, -1, (char *)out + at, n + 1, NULL, NULL);
    return at + (size_t)n;
}

// Los Python que anotaron su instalación en el registro (PEP 514), y los de la tienda, que solo dejan un acceso directo.
uint64_t bt_pythons(uint8_t *out, size_t cap) {
    static const struct { HKEY root; REGSAM view; } places[] = {{HKEY_CURRENT_USER, 0}, {HKEY_LOCAL_MACHINE, KEY_WOW64_64KEY}, {HKEY_LOCAL_MACHINE, KEY_WOW64_32KEY}};
    size_t at = 0;
    for (int p = 0; p < 3; p++) {
        HKEY all;
        if (RegOpenKeyExW(places[p].root, L"Software\\Python", 0, KEY_READ | places[p].view, &all)) continue;
        for (DWORD i = 0;; i++) {
            wchar_t company[256];
            DWORD n = 256;
            HKEY own;
            LSTATUS r = RegEnumKeyExW(all, i, company, &n, NULL, NULL, NULL, NULL);
            if (r == ERROR_NO_MORE_ITEMS) break;
            if (r || RegOpenKeyExW(all, company, 0, KEY_READ | places[p].view, &own)) { if (i > 1000) break; continue; }
            for (DWORD k = 0; k < 1000; k++) {
                wchar_t tag[256], version[64], path[MAX_PATH], key[300];
                n = 256;
                r = RegEnumKeyExW(own, k, tag, &n, NULL, NULL, NULL, NULL);
                if (r == ERROR_NO_MORE_ITEMS) break;
                if (r) continue;
                DWORD size = sizeof version;
                if (RegGetValueW(own, tag, L"SysVersion", RRF_RT_REG_SZ, NULL, version, &size)) lstrcpynW(version, tag, 64);
                _snwprintf(key, 300, L"%ls\\InstallPath", tag);
                key[299] = 0;
                size = sizeof path;
                if (RegGetValueW(own, key, L"ExecutablePath", RRF_RT_REG_SZ, NULL, path, &size)) {
                    size = sizeof path;
                    if (RegGetValueW(own, key, NULL, RRF_RT_REG_SZ, NULL, path, &size)) continue;
                    size_t len = wcslen(path);
                    if (!len || len > MAX_PATH - 12) continue;
                    lstrcpyW(path + len, path[len - 1] == L'\\' ? L"python.exe" : L"\\python.exe");
                }
                at = add_python(version, path, out, cap, at);
            }
            RegCloseKey(own);
        }
        RegCloseKey(all);
    }
    wchar_t dir[MAX_PATH], path[MAX_PATH];
    DWORD n = GetEnvironmentVariableW(L"LOCALAPPDATA", dir, MAX_PATH);
    if (!n || n > MAX_PATH - 60) return at;
    lstrcatW(dir, L"\\Microsoft\\WindowsApps\\");
    _snwprintf(path, MAX_PATH, L"%lspython3.*.exe", dir);
    WIN32_FIND_DATAW f;
    HANDLE h = FindFirstFileW(path, &f);
    if (h == INVALID_HANDLE_VALUE) return at;
    do {
        if (_snwprintf(path, MAX_PATH, L"%ls%ls", dir, f.cFileName) > 0) { path[MAX_PATH - 1] = 0; at = add_python(f.cFileName + 6, path, out, cap, at); }
    } while (FindNextFileW(h, &f));
    FindClose(h);
    return at;
}

// El menú de la app es solo de macOS.
void bt_about_menu(const uint8_t *title, size_t n) { (void)title; (void)n; }
int32_t bt_about_asked(void) { return 0; }
void bt_bar_parts(const float *parts, size_t n) { (void)parts; (void)n; }

// Blood lee esta variable cada vez que prepara una ventana, y la ventana se queda con lo que leyó: después se puede borrar.
int32_t bt_soft_draw(int32_t on) {
    char was[4];
    if (!on) { SetEnvironmentVariableA("BLOOD_UI_FORCE_WARP", NULL); return 1; }
    if (GetEnvironmentVariableA("BLOOD_UI_FORCE_WARP", was, sizeof was) == 1 && was[0] == '1') return 0;
    return SetEnvironmentVariableA("BLOOD_UI_FORCE_WARP", "1") != 0;
}

void bt_alert(const uint8_t *text, size_t n) {
    wchar_t w[1024];
    int k = MultiByteToWideChar(CP_UTF8, 0, (const char *)text, (int)n, w, 1023);
    w[k] = 0;
    MessageBoxW(NULL, w, L"BloodyTerm", MB_OK | MB_ICONERROR | MB_SETFOREGROUND);
}

size_t bt_take_env(const uint8_t *name, size_t len, uint8_t *out, size_t cap) { (void)name; (void)len; (void)out; (void)cap; return 0; }
