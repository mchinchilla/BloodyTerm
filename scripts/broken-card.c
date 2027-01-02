// A d3d12.dll for trials: next to the program it takes the place of the one of Windows, and refuses every shader like some video cards
// do, until the program asks for the processor to draw. What it refused and let through goes to the file in BT_CARD_LOG.
//   clang -shared scripts/broken-card.c -o d3d12.dll
// The program looks for two of its functions by number, so they have the ones of Windows.
#define COBJMACROS
#define D3D12CreateDevice sys_D3D12CreateDevice
#define D3D12GetDebugInterface sys_D3D12GetDebugInterface
#define D3D12SerializeRootSignature sys_D3D12SerializeRootSignature
#define D3D12SerializeVersionedRootSignature sys_D3D12SerializeVersionedRootSignature
#include <initguid.h>
#include <windows.h>
#include <d3d12.h>
#include <stdio.h>
#undef D3D12CreateDevice
#undef D3D12GetDebugInterface
#undef D3D12SerializeRootSignature
#undef D3D12SerializeVersionedRootSignature

#pragma comment(linker, "/EXPORT:D3D12CreateDevice,@101")
#pragma comment(linker, "/EXPORT:D3D12GetDebugInterface,@102")

static FARPROC real(const char *name) {
    static HMODULE dll;
    if (!dll) {
        wchar_t path[MAX_PATH];
        UINT n = GetSystemDirectoryW(path, MAX_PATH - 12);
        wcscpy(path + n, L"\\d3d12.dll");
        dll = LoadLibraryW(path);
    }
    return GetProcAddress(dll, name);
}

static void note(const char *what) {
    char path[MAX_PATH];
    if (!GetEnvironmentVariableA("BT_CARD_LOG", path, sizeof path)) return;
    FILE *f = fopen(path, "a");
    if (f) { fprintf(f, "%s\n", what); fclose(f); }
}

typedef HRESULT (STDMETHODCALLTYPE *Make)(ID3D12Device *, const D3D12_GRAPHICS_PIPELINE_STATE_DESC *, REFIID, void **);
static Make make;
static HRESULT STDMETHODCALLTYPE refuse(ID3D12Device *d, const D3D12_GRAPHICS_PIPELINE_STATE_DESC *s, REFIID id, void **out) {
    static LONG soft; // The program only leaves the variable set while it opens its window.
    char v[4];
    if (GetEnvironmentVariableA("BLOOD_UI_FORCE_WARP", v, sizeof v) == 1 && v[0] == '1') InterlockedExchange(&soft, 1);
    if (!soft) { note("refused"); *out = NULL; return E_FAIL; }
    note("made");
    return make(d, s, id, out);
}

HRESULT WINAPI D3D12CreateDevice(IUnknown *card, D3D_FEATURE_LEVEL level, REFIID id, void **out) {
    HRESULT hr = ((HRESULT(WINAPI *)(IUnknown *, D3D_FEATURE_LEVEL, REFIID, void **))real("D3D12CreateDevice"))(card, level, id, out);
    if (SUCCEEDED(hr) && out && *out) {
        ID3D12DeviceVtbl *t = (ID3D12DeviceVtbl *)((ID3D12Device *)*out)->lpVtbl;
        DWORD was;
        if (t->CreateGraphicsPipelineState != refuse && VirtualProtect(&t->CreateGraphicsPipelineState, sizeof(void *), PAGE_READWRITE, &was)) {
            make = t->CreateGraphicsPipelineState;
            t->CreateGraphicsPipelineState = refuse;
            VirtualProtect(&t->CreateGraphicsPipelineState, sizeof(void *), was, &was);
        }
    }
    return hr;
}

HRESULT WINAPI D3D12GetDebugInterface(REFIID id, void **out) {
    return ((HRESULT(WINAPI *)(REFIID, void **))real("D3D12GetDebugInterface"))(id, out);
}

__declspec(dllexport) HRESULT WINAPI D3D12SerializeRootSignature(const D3D12_ROOT_SIGNATURE_DESC *d, D3D_ROOT_SIGNATURE_VERSION v, ID3DBlob **b, ID3DBlob **e) {
    return ((HRESULT(WINAPI *)(const D3D12_ROOT_SIGNATURE_DESC *, D3D_ROOT_SIGNATURE_VERSION, ID3DBlob **, ID3DBlob **))real("D3D12SerializeRootSignature"))(d, v, b, e);
}

__declspec(dllexport) HRESULT WINAPI D3D12SerializeVersionedRootSignature(const D3D12_VERSIONED_ROOT_SIGNATURE_DESC *d, ID3DBlob **b, ID3DBlob **e) {
    return ((HRESULT(WINAPI *)(const D3D12_VERSIONED_ROOT_SIGNATURE_DESC *, ID3DBlob **, ID3DBlob **))real("D3D12SerializeVersionedRootSignature"))(d, b, e);
}
