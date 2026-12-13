// vegacam.exe: da de alta (o quita) la cámara «Vega (teléfono)» en Windows 11. Necesita administrador.
//
//   vegacam add      la crea para todos los usuarios; se queda aunque se reinicie el PC
//   vegacam remove   la quita
//   vegacam test N   escribe N segundos de imágenes de prueba (barras que se mueven) en el archivo de la cámara

#include <windows.h>
#include <mfapi.h>
#include <mfvirtualcamera.h>

#include <cstdio>
#include <cstring>
#include <cwchar>

#include "common.h"

static HRESULT Camera(IMFVirtualCamera** out) {
    return MFCreateVirtualCamera(MFVirtualCameraType_SoftwareCameraSource, MFVirtualCameraLifetime_System,
                                 MFVirtualCameraAccess_AllUsers, VEGACAM_NAME, VEGACAM_CLSID_STRING, nullptr, 0, out);
}

static int Add() {
    IMFVirtualCamera* cam = nullptr;
    HRESULT hr = Camera(&cam);
    if (SUCCEEDED(hr)) hr = cam->Start(nullptr);
    if (cam) cam->Release();
    wprintf(L"Alta de la cámara: 0x%08lx%s\n", hr, SUCCEEDED(hr) ? L" (bien)" : L"");
    return SUCCEEDED(hr) ? 0 : 1;
}

static int Remove() {
    IMFVirtualCamera* cam = nullptr;
    HRESULT hr = Camera(&cam);
    if (SUCCEEDED(hr)) hr = cam->Remove();
    if (cam) cam->Release();
    wprintf(L"Baja de la cámara: 0x%08lx%s\n", hr, SUCCEEDED(hr) ? L" (bien)" : L"");
    return SUCCEEDED(hr) ? 0 : 1;
}

static int Test(int seconds) {
    CreateDirectoryW(VEGACAM_FRAMES_DIR, nullptr);
    HANDLE file = CreateFileW(VEGACAM_FRAMES_FILE, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE,
                              nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) {
        wprintf(L"No pude abrir %s (%lu)\n", VEGACAM_FRAMES_FILE, GetLastError());
        return 1;
    }
    HANDLE map = CreateFileMappingW(file, nullptr, PAGE_READWRITE, DWORD(VEGACAM_FILE_BYTES >> 32),
                                    DWORD(VEGACAM_FILE_BYTES), nullptr);
    BYTE* view = map ? static_cast<BYTE*>(MapViewOfFile(map, FILE_MAP_WRITE, 0, 0, VEGACAM_FILE_BYTES)) : nullptr;
    if (!view) {
        wprintf(L"No pude mapear el archivo (%lu)\n", GetLastError());
        return 1;
    }
    auto* head = reinterpret_cast<volatile VegaCamHeader*>(view);
    head->width = VEGACAM_WIDTH;
    head->height = VEGACAM_HEIGHT;
    head->magic = VEGACAM_MAGIC;
    const int w = VEGACAM_WIDTH, h = VEGACAM_HEIGHT;
    double due = double(GetTickCount64());
    for (int n = 0; n < seconds * int(VEGACAM_FPS); ++n) {
        uint32_t slot = (head->slot + 1) & 1;
        BYTE* y = view + sizeof(VegaCamHeader) + uint64_t(slot) * VEGACAM_FRAME_BYTES;
        BYTE* uv = y + w * h;
        for (int row = 0; row < h; ++row)
            for (int col = 0; col < w; ++col) y[row * w + col] = BYTE(((col + n * 8) / 160 % 2) ? 200 : 60);
        for (int i = 0; i < w * h / 2; i += 2) {
            uv[i] = 90;
            uv[i + 1] = 170;
        }
        head->slot = slot;
        head->frame = head->frame + 1;
        // Horario fijo: Sleep(33) daría unas 21 por segundo.
        due += 1000.0 / VEGACAM_FPS;
        double wait = due - double(GetTickCount64());
        if (wait > 0) Sleep(DWORD(wait));
    }
    UnmapViewOfFile(view);
    CloseHandle(map);
    CloseHandle(file);
    wprintf(L"Prueba terminada\n");
    return 0;
}

int wmain(int argc, wchar_t** argv) {
    if (argc < 2) {
        wprintf(L"Uso: vegacam add | remove | test SEGUNDOS\n");
        return 2;
    }
    if (_wcsicmp(argv[1], L"test") == 0) return Test(argc > 2 ? _wtoi(argv[2]) : 10);
    HRESULT hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    if (SUCCEEDED(hr)) hr = MFStartup(MF_VERSION);
    if (FAILED(hr)) {
        wprintf(L"Media Foundation no arrancó: 0x%08lx\n", hr);
        return 1;
    }
    int code = 2;
    if (_wcsicmp(argv[1], L"add") == 0) code = Add();
    else if (_wcsicmp(argv[1], L"remove") == 0) code = Remove();
    MFShutdown();
    CoUninitialize();
    return code;
}
