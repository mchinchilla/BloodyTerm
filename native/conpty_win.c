// Usa el conpty.dll de Microsoft que viene al lado de vein.exe: imprime varias veces más rápido que
// el conhost de Windows. Si no está, llama al del sistema.
// windows.h las declara como importadas y acá se definen: se leen con otro nombre.
#define CreatePseudoConsole ImportedCreatePseudoConsole
#define ResizePseudoConsole ImportedResizePseudoConsole
#define ClosePseudoConsole ImportedClosePseudoConsole
#include <windows.h>
#include <stdint.h>
#undef CreatePseudoConsole
#undef ResizePseudoConsole
#undef ClosePseudoConsole

typedef HRESULT(WINAPI *CreateFn)(COORD, HANDLE, HANDLE, DWORD, HPCON *);
typedef HRESULT(WINAPI *ResizeFn)(HPCON, COORD);
typedef void(WINAPI *CloseFn)(HPCON);

static INIT_ONCE g_once = INIT_ONCE_STATIC_INIT;
static CreateFn g_create;
static ResizeFn g_resize;
static CloseFn g_close;

static BOOL take(HMODULE m) {
    if (!m) return FALSE;
    CreateFn c = (CreateFn)(void *)GetProcAddress(m, "CreatePseudoConsole");
    ResizeFn r = (ResizeFn)(void *)GetProcAddress(m, "ResizePseudoConsole");
    CloseFn x = (CloseFn)(void *)GetProcAddress(m, "ClosePseudoConsole");
    if (!c || !r || !x) return FALSE;
    g_create = c;
    g_resize = r;
    g_close = x;
    return TRUE;
}

// Ruta de `name` en la carpeta del programa. Nunca se busca en otro lado.
BOOL vein_beside(wchar_t *out, DWORD cap, const wchar_t *name);

BOOL vein_beside(wchar_t *out, DWORD cap, const wchar_t *name) {
    DWORD n = GetModuleFileNameW(NULL, out, cap);
    if (n == 0 || n >= cap) return FALSE;
    while (n > 0 && out[n - 1] != L'\\') n--;
    DWORD i = 0;
    for (; name[i] && n + i + 1 < cap; i++) out[n + i] = name[i];
    out[n + i] = 0;
    return name[i] == 0 && GetFileAttributesW(out) != INVALID_FILE_ATTRIBUTES;
}

static BOOL CALLBACK load(PINIT_ONCE once, PVOID arg, PVOID *ctx) {
    (void)once;
    (void)arg;
    (void)ctx;
    wchar_t path[1024];
    // Sin OpenConsole.exe la biblioteca no puede abrir nada, así que van juntos.
    if (vein_beside(path, 1024, L"OpenConsole.exe") && vein_beside(path, 1024, L"conpty.dll") && take(LoadLibraryExW(path, NULL, LOAD_WITH_ALTERED_SEARCH_PATH))) return TRUE;
    (void)take(GetModuleHandleW(L"kernel32.dll"));
    return TRUE;
}

static BOOL ready(void) {
    InitOnceExecuteOnce(&g_once, load, NULL, NULL);
    return g_create != NULL;
}

// El caño de la consola no avisa cuando hay texto. Un hilo por consola lo lee de un caño propio, lo pasa al que lee la app
// y despierta la ventana: así la app duerme de verdad mientras no llega nada.
typedef struct { HANDLE from, to; } Relay;
static HWND volatile g_window;
static LONG volatile g_told;   // Ya se avisó y la app todavía no leyó.
static LONG volatile g_direct; // Consolas que quedaron sin hilo.

static void tell(void) {
    HWND w = g_window;
    if (!w || InterlockedExchange(&g_told, 1)) return;
    if (!PostMessageW(w, WM_NULL, 0, 0)) InterlockedExchange(&g_told, 0);
}

static DWORD WINAPI relay(void *arg) {
    Relay *r = (Relay *)arg;
    static __declspec(thread) char buf[65536];
    DWORD n = 0;
    BOOL open = TRUE;
    // Si la app cerró su lado se sigue leyendo, para que la consola no quede trabada al terminar.
    while (ReadFile(r->from, buf, sizeof buf, &n, NULL)) {
        for (DWORD at = 0, put = 0; open && at < n; at += put) open = WriteFile(r->to, buf + at, n - at, &put, NULL);
        tell();
    }
    CloseHandle(r->from);
    CloseHandle(r->to);
    HeapFree(GetProcessHeap(), 0, r);
    tell();
    return 0;
}

// Pone el hilo en el medio. Da dónde tiene que escribir la consola, o nada si no se pudo.
static HANDLE relay_open(HANDLE out) {
    Relay *r = (Relay *)HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, sizeof *r);
    if (!r) return NULL;
    HANDLE in = NULL, me = GetCurrentProcess();
    if (DuplicateHandle(me, out, me, &r->to, 0, FALSE, DUPLICATE_SAME_ACCESS)) {
        if (CreatePipe(&r->from, &in, NULL, 262144)) {
            HANDLE t = CreateThread(NULL, 0, relay, r, 0, NULL);
            if (t) { CloseHandle(t); return in; }
            CloseHandle(in);
            CloseHandle(r->from);
        }
        CloseHandle(r->to);
    }
    HeapFree(GetProcessHeap(), 0, r);
    return NULL;
}

// Se llama antes de leer: lo que llegue desde acá vuelve a avisar. Cero si hay alguna consola que no avisa.
int32_t bt_wake_on(uint64_t window) {
    g_window = (HWND)(uintptr_t)window;
    InterlockedExchange(&g_told, 0);
    return window != 0 && g_direct == 0;
}

// Mismos nombres que en kernel32: el paquete pty de Blood enlaza con estas.
HRESULT WINAPI CreatePseudoConsole(COORD size, HANDLE in, HANDLE out, DWORD flags, HPCON *pc) {
    if (!ready()) return E_NOTIMPL;
    HANDLE mine = relay_open(out);
    if (!mine) InterlockedIncrement(&g_direct);
    HRESULT hr = g_create(size, in, mine ? mine : out, flags, pc);
    // La consola tiene su copia: al cerrarse ella, el hilo termina.
    if (mine) CloseHandle(mine);
    return hr;
}

HRESULT WINAPI ResizePseudoConsole(HPCON pc, COORD size) {
    return ready() ? g_resize(pc, size) : E_NOTIMPL;
}

void WINAPI ClosePseudoConsole(HPCON pc) {
    if (ready()) g_close(pc);
}

// Carga la biblioteca antes de que haga falta.
void vein_conpty_warm(void) { (void)ready(); }
