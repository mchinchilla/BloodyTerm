// Prepara en otro hilo lo que más tarda al abrir: el dispositivo de Direct3D 12, las letras y la consola.
// Windows guarda un solo dispositivo por placa, así que la ventana se encuentra con este ya hecho.
#define COBJMACROS
#include <initguid.h>
#include <windows.h>
#include <d3d12.h>
#include <dxgi1_6.h>

void vein_conpty_warm(void);

// Elige la placa igual que Blood (la de menor consumo), para no despertar otra.
static DWORD WINAPI warm_gpu(void *arg) {
    (void)arg;
    IDXGIFactory6 *factory = NULL;
    if (FAILED(CreateDXGIFactory2(0, &IID_IDXGIFactory6, (void **)&factory)) || !factory) return 0;
    IDXGIAdapter1 *adapter = NULL;
    DXGI_ADAPTER_DESC1 desc;
    if (SUCCEEDED(IDXGIFactory6_EnumAdapterByGpuPreference(factory, 0, DXGI_GPU_PREFERENCE_MINIMUM_POWER, &IID_IDXGIAdapter1, (void **)&adapter)) && adapter) {
        // La referencia queda viva a propósito: si se suelta antes de que abra la ventana, hay que empezar de nuevo.
        static ID3D12Device *device;
        if (SUCCEEDED(IDXGIAdapter1_GetDesc1(adapter, &desc)) && !(desc.Flags & DXGI_ADAPTER_FLAG_SOFTWARE)) {
            (void)D3D12CreateDevice((IUnknown *)adapter, D3D_FEATURE_LEVEL_11_0, &IID_ID3D12Device, (void **)&device);
        }
        IDXGIAdapter1_Release(adapter);
    }
    IDXGIFactory6_Release(factory);
    return 0;
}

static DWORD WINAPI warm_console(void *arg) {
    (void)arg;
    vein_conpty_warm();
    return 0;
}

__attribute__((constructor)) static void warm(void) {
    LPTHREAD_START_ROUTINE jobs[] = {warm_gpu, warm_console};
    for (int i = 0; i < 2; i++) {
        HANDLE t = CreateThread(NULL, 0, jobs[i], NULL, 0, NULL);
        if (t) CloseHandle(t);
    }
}
