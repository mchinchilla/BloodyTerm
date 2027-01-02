// La Papelera de reciclaje de Windows.
#define COBJMACROS
#ifndef UNICODE
#define UNICODE
#endif
#include <windows.h>
#include <ole2.h>
#include <shellapi.h>
#include <shlobj.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

static const GUID file_operation = {0x3ad05575, 0x8857, 0x4850, {0x92, 0x77, 0x11, 0xb8, 0x5b, 0xdb, 0x8e, 0x09}};
static const GUID file_operation_face = {0x947aab5f, 0x0a5c, 0x4c13, {0xb4, 0xd6, 0x4b, 0xf7, 0x83, 0x6f, 0xc9, 0xf8}};
static const GUID shell_item_face = {0x43826d1e, 0xe718, 0x42ee, {0xbc, 0x55, 0xa1, 0xe2, 0x61, 0xc3, 0x7b, 0xfe}};
static const GUID sink_face = {0x04b0f1a7, 0x9490, 0x44bc, {0x96, 0xe1, 0x42, 0x96, 0xa3, 0x12, 0x52, 0xe2}};
static const GUID unknown_face = {0, 0, 0, {0xc0, 0, 0, 0, 0, 0, 0, 0x46}};

// Windows avisa antes de borrar cada cosa si va a la Papelera o si se perdería: en una carpeta de red, por ejemplo. Ahí se corta.
typedef struct { IFileOperationProgressSink face; bool bad; } Watch;

static HRESULT STDMETHODCALLTYPE w_query(IFileOperationProgressSink *me, REFIID id, void **out) {
    if (!IsEqualGUID(id, &sink_face) && !IsEqualGUID(id, &unknown_face)) { *out = NULL; return E_NOINTERFACE; }
    *out = me;
    return S_OK;
}
// Vive en la pila de `put_away`, que dura más que la operación.
static ULONG STDMETHODCALLTYPE w_ref(IFileOperationProgressSink *me) { (void)me; return 1; }
static HRESULT STDMETHODCALLTYPE w_ok(IFileOperationProgressSink *me) { (void)me; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_finish(IFileOperationProgressSink *me, HRESULT r) { (void)me; (void)r; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_pre_rename(IFileOperationProgressSink *me, DWORD f, IShellItem *i, LPCWSTR n) { (void)me; (void)f; (void)i; (void)n; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_post_rename(IFileOperationProgressSink *me, DWORD f, IShellItem *i, LPCWSTR n, HRESULT r, IShellItem *o) { (void)me; (void)f; (void)i; (void)n; (void)r; (void)o; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_pre_to(IFileOperationProgressSink *me, DWORD f, IShellItem *i, IShellItem *to, LPCWSTR n) { (void)me; (void)f; (void)i; (void)to; (void)n; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_post_to(IFileOperationProgressSink *me, DWORD f, IShellItem *i, IShellItem *to, LPCWSTR n, HRESULT r, IShellItem *o) { (void)me; (void)f; (void)i; (void)to; (void)n; (void)r; (void)o; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_pre_delete(IFileOperationProgressSink *me, DWORD flags, IShellItem *i) {
    (void)i;
    if (flags & TSF_DELETE_RECYCLE_IF_POSSIBLE) return S_OK;
    ((Watch *)me)->bad = true;
    return E_ABORT;
}
static HRESULT STDMETHODCALLTYPE w_post_delete(IFileOperationProgressSink *me, DWORD f, IShellItem *i, HRESULT r, IShellItem *o) {
    (void)f; (void)i;
    // `o` es dónde quedó en la Papelera.
    if (FAILED(r) || !o) ((Watch *)me)->bad = true;
    return S_OK;
}
static HRESULT STDMETHODCALLTYPE w_pre_new(IFileOperationProgressSink *me, DWORD f, IShellItem *to, LPCWSTR n) { (void)me; (void)f; (void)to; (void)n; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_post_new(IFileOperationProgressSink *me, DWORD f, IShellItem *to, LPCWSTR n, LPCWSTR t, DWORD a, HRESULT r, IShellItem *o) { (void)me; (void)f; (void)to; (void)n; (void)t; (void)a; (void)r; (void)o; return S_OK; }
static HRESULT STDMETHODCALLTYPE w_progress(IFileOperationProgressSink *me, UINT all, UINT done) { (void)me; (void)all; (void)done; return S_OK; }

static IFileOperationProgressSinkVtbl watch_calls = {w_query, w_ref, w_ref, w_ok, w_finish, w_pre_rename, w_post_rename, w_pre_to, w_post_to, w_pre_to, w_post_to, w_pre_delete, w_post_delete, w_pre_new, w_post_new, w_progress, w_ok, w_ok, w_ok};

static IShellItem *item_at(const char *path, size_t len) {
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, (int)len, NULL, 0);
    wchar_t *w = n > 0 ? calloc((size_t)n + 1, sizeof *w) : NULL;
    if (!w) return NULL;
    MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, (int)len, w, n);
    for (int i = 0; i < n; i++) if (w[i] == L'/') w[i] = L'\\';
    IShellItem *item = NULL;
    if (FAILED(SHCreateItemFromParsingName(w, NULL, &shell_item_face, (void **)&item))) item = NULL;
    free(w);
    return item;
}

typedef struct { const char *paths; size_t n; bool ok; } Job;

static bool put_away(const char *paths, size_t n) {
    IFileOperation *op = NULL;
    if (FAILED(CoCreateInstance(&file_operation, NULL, CLSCTX_INPROC_SERVER, &file_operation_face, (void **)&op))) return false;
    Watch watch = {{&watch_calls}, false};
    bool ok = SUCCEEDED(IFileOperation_SetOperationFlags(op, FOF_NO_UI | FOF_ALLOWUNDO | FOF_WANTNUKEWARNING | FOFX_RECYCLEONDELETE | FOFX_EARLYFAILURE));
    // Si una ruta no sirve, no se toca ninguna.
    for (size_t at = 0; ok && at < n;) {
        size_t len = strlen(paths + at);
        IShellItem *item = item_at(paths + at, len);
        ok = item && SUCCEEDED(IFileOperation_DeleteItem(op, item, &watch.face));
        if (item) IShellItem_Release(item);
        at += len + 1;
    }
    if (ok) {
        BOOL cut = FALSE;
        ok = SUCCEEDED(IFileOperation_PerformOperations(op));
        ok = SUCCEEDED(IFileOperation_GetAnyOperationsAborted(op, &cut)) && ok && !cut && !watch.bad;
    }
    IFileOperation_Release(op);
    return ok;
}

// Lo que no entra en la Papelera, Windows lo borraría para siempre, y solo lo dice con una ventana que pregunta
// (FOF_WANTNUKEWARNING). Si esa ventana no se puede crear, lo toma como un no: el archivo queda donde estaba.
static LRESULT CALLBACK no_questions(int code, WPARAM w, LPARAM l) {
    wchar_t kind[16];
    if (code == HCBT_CREATEWND && GetClassNameW((HWND)w, kind, 16) && !wcscmp(kind, L"#32770")) return 1;
    return CallNextHookEx(NULL, code, w, l);
}

static DWORD WINAPI run(void *arg) {
    Job *j = arg;
    if (FAILED(CoInitializeEx(NULL, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE))) return 0;
    HHOOK hook = SetWindowsHookExW(WH_CBT, no_questions, NULL, GetCurrentThreadId());
    if (hook) {
        j->ok = put_away(j->paths, j->n);
        UnhookWindowsHookEx(hook);
    }
    CoUninitialize();
    return 0;
}

// Mueve a la Papelera las rutas, cada una terminada en cero. Cero si algo no se pudo: nunca lo borra de otra forma.
// Va en un hilo aparte porque quien llama puede tener COM preparado de otra manera.
int32_t bt_trash(const uint8_t *paths, size_t n) {
    if (!n || paths[n - 1]) return 0;
    Job j = {(const char *)paths, n, false};
    HANDLE h = CreateThread(NULL, 0, run, &j, 0, NULL);
    if (!h) return 0;
    WaitForSingleObject(h, INFINITE);
    CloseHandle(h);
    return j.ok;
}
