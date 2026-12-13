// Lo que comparten la cámara (VegaCam.dll) y quien le da imágenes: el identificador y el archivo de imágenes.
#pragma once

#include <cstdint>

// {F2A2CF62-774C-45CB-AA2A-129C0702DC05}
// clang-format off
#define VEGACAM_CLSID_STRING L"{F2A2CF62-774C-45CB-AA2A-129C0702DC05}"
// clang-format on
static const GUID CLSID_VegaCam = {0xf2a2cf62, 0x774c, 0x45cb, {0xaa, 0x2a, 0x12, 0x9c, 0x07, 0x02, 0xdc, 0x05}};

#define VEGACAM_NAME L"Vega (teléfono)"

// Las imágenes llegan por un archivo en ProgramData (no por memoria con nombre «Global\»: crearla pide permisos de
// administrador, y la cámara la lee el servicio de cámaras de Windows, que corre en otra sesión).
#define VEGACAM_FRAMES_DIR L"C:\\ProgramData\\Vega"
#define VEGACAM_FRAMES_FILE L"C:\\ProgramData\\Vega\\camara.nv12"

constexpr uint32_t VEGACAM_MAGIC = 0x4D434756;  // «VGCM»
constexpr uint32_t VEGACAM_WIDTH = 1280;
constexpr uint32_t VEGACAM_HEIGHT = 720;
constexpr uint32_t VEGACAM_FPS = 30;
constexpr uint32_t VEGACAM_FRAME_BYTES = VEGACAM_WIDTH * VEGACAM_HEIGHT * 3 / 2;  // NV12

#pragma pack(push, 1)
struct VegaCamHeader {
    uint32_t magic;   // VEGACAM_MAGIC cuando el archivo está listo
    uint32_t width;   // siempre VEGACAM_WIDTH (por ahora)
    uint32_t height;  // siempre VEGACAM_HEIGHT
    uint32_t slot;    // cuál de los dos huecos tiene la última imagen completa (0 o 1)
    uint64_t frame;   // cuenta de imágenes escritas: si no cambia en 2 s, la cámara enseña «sin señal»
    uint64_t reserved;
};
#pragma pack(pop)

// Archivo: cabecera y dos huecos de imagen NV12 (quien escribe rellena el que no se lee y luego cambia `slot`).
constexpr uint64_t VEGACAM_FILE_BYTES = sizeof(VegaCamHeader) + 2ull * VEGACAM_FRAME_BYTES;
