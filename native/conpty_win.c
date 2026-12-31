// Usa el conpty.dll de Microsoft que viene al lado de vein.exe: imprime varias veces más rápido que
// el conhost de Windows. Si no está, llama al del sistema.
// windows.h las declara como importadas y acá se definen: se leen con otro nombre.
#define CreatePseudoConsole ImportedCreatePseudoConsole
#define ResizePseudoConsole ImportedResizePseudoConsole
#define ClosePseudoConsole ImportedClosePseudoConsole
#include <windows.h>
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

// Mismos nombres que en kernel32: el paquete pty de Blood enlaza con estas.
HRESULT WINAPI CreatePseudoConsole(COORD size, HANDLE in, HANDLE out, DWORD flags, HPCON *pc) {
    return ready() ? g_create(size, in, out, flags, pc) : E_NOTIMPL;
}

HRESULT WINAPI ResizePseudoConsole(HPCON pc, COORD size) {
    return ready() ? g_resize(pc, size) : E_NOTIMPL;
}

void WINAPI ClosePseudoConsole(HPCON pc) {
    if (ready()) g_close(pc);
}

// Carga la biblioteca antes de que haga falta.
void vein_conpty_warm(void) { (void)ready(); }
