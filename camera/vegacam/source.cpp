// VegaCam.dll: la cámara virtual de Vega para Windows 11 (MFCreateVirtualCamera).
//
// Windows (el servicio «Servidor de fotogramas de la cámara») carga esta DLL y le pide imágenes. Las saca del archivo
// que escribe el servidor de Vega (ver common.h); si no hay archivo o lleva 2 s sin imágenes nuevas, enseña una
// pantalla de «sin señal». Escrito desde cero a partir de la documentación de Media Foundation.

#include <windows.h>
#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <ks.h>
#include <ksmedia.h>
#include <ksproxy.h>
#include <propvarutil.h>

#include <atomic>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <new>

#include "common.h"

namespace {

HMODULE g_module = nullptr;
std::atomic<long> g_objects{0};
std::atomic<long> g_locks{0};

void Log(const char* fmt, ...) {
    char line[512];
    va_list args;
    va_start(args, fmt);
    vsnprintf(line, sizeof(line), fmt, args);
    va_end(args);
    OutputDebugStringA("VegaCam: ");
    OutputDebugStringA(line);
    OutputDebugStringA("\n");
    FILE* f = nullptr;
    if (_wfopen_s(&f, VEGACAM_FRAMES_DIR L"\\vegacam.log", L"a") == 0 && f) {
        SYSTEMTIME t;
        GetLocalTime(&t);
        fprintf(f, "%02d:%02d:%02d.%03d %s\n", t.wHour, t.wMinute, t.wSecond, t.wMilliseconds, line);
        fclose(f);
    }
}

template <class T>
void SafeRelease(T*& p) {
    if (p) {
        p->Release();
        p = nullptr;
    }
}

// --- Las imágenes: del archivo compartido, o la pantalla de «sin señal» ---

class FrameFile {
public:
    ~FrameFile() { Close(); }

    // Copia la última imagen al búfer NV12; false si no hay imagen fresca (y entonces no toca el búfer).
    bool Copy(BYTE* dst) {
        DWORD now = GetTickCount();
        if (!view_) {
            if (now - lastTry_ < 1000) return false;
            lastTry_ = now;
            if (!Open()) return false;
        }
        auto* head = reinterpret_cast<const volatile VegaCamHeader*>(view_);
        if (head->magic != VEGACAM_MAGIC || head->width != VEGACAM_WIDTH || head->height != VEGACAM_HEIGHT) {
            Close();  // a medio crear, o de otro tamaño: se vuelve a abrir más tarde
            return false;
        }
        uint64_t frame = head->frame;
        if (frame != lastFrame_) {
            lastFrame_ = frame;
            lastChange_ = now;
        } else if (now - lastChange_ > 2000) {
            return false;  // quien escribía ya no escribe
        }
        uint32_t slot = head->slot & 1;
        memcpy(dst, view_ + sizeof(VegaCamHeader) + uint64_t(slot) * VEGACAM_FRAME_BYTES, VEGACAM_FRAME_BYTES);
        return true;
    }

private:
    bool Open() {
        file_ = CreateFileW(VEGACAM_FRAMES_FILE, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                            nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
        if (file_ == INVALID_HANDLE_VALUE) {
            file_ = nullptr;
            return false;
        }
        LARGE_INTEGER size{};
        if (!GetFileSizeEx(file_, &size) || uint64_t(size.QuadPart) < VEGACAM_FILE_BYTES) {
            Close();
            return false;
        }
        map_ = CreateFileMappingW(file_, nullptr, PAGE_READONLY, 0, 0, nullptr);
        if (map_) view_ = static_cast<const BYTE*>(MapViewOfFile(map_, FILE_MAP_READ, 0, 0, VEGACAM_FILE_BYTES));
        if (!view_) {
            Close();
            return false;
        }
        Log("archivo de imágenes abierto");
        return true;
    }

    void Close() {
        if (view_) UnmapViewOfFile(view_);
        if (map_) CloseHandle(map_);
        if (file_) CloseHandle(file_);
        view_ = nullptr;
        map_ = nullptr;
        file_ = nullptr;
    }

    HANDLE file_ = nullptr;
    HANDLE map_ = nullptr;
    const BYTE* view_ = nullptr;
    DWORD lastTry_ = 0;
    uint64_t lastFrame_ = ~0ull;
    DWORD lastChange_ = 0;
};

// «Sin señal»: fondo oscuro y un círculo coral que late despacio en el centro.
void DrawNoSignal(BYTE* nv12, uint64_t tick) {
    const int w = VEGACAM_WIDTH, h = VEGACAM_HEIGHT;
    BYTE* y = nv12;
    BYTE* uv = nv12 + w * h;
    memset(y, 28, size_t(w) * h);
    for (int i = 0; i < w * h / 2; i += 2) {
        uv[i] = 132;      // U (un poco azulado)
        uv[i + 1] = 126;  // V
    }
    // Radio entre 60 y 80 px, un latido cada ~3 s.
    double phase = double(tick % 3000) / 3000.0;
    int r = 60 + int(20 * (phase < 0.5 ? phase * 2 : (1 - phase) * 2));
    int cx = w / 2, cy = h / 2;
    for (int row = cy - r; row <= cy + r; ++row) {
        for (int col = cx - r; col <= cx + r; ++col) {
            int dx = col - cx, dy = row - cy;
            if (dx * dx + dy * dy > r * r) continue;
            y[row * w + col] = 152;  // coral #FF7A59
            if ((row & 1) == 0 && (col & 1) == 0) {
                BYTE* c = uv + (row / 2) * w + col;
                c[0] = 94;
                c[1] = 189;
            }
        }
    }
}

// --- El flujo de vídeo ---

class Source;

class Stream : public IMFMediaStream2, public IKsControl {
public:
    Stream(Source* source, IMFStreamDescriptor* sd) : source_(source), sd_(sd) {
        ++g_objects;
        sd_->AddRef();
    }

    HRESULT Init() { return MFCreateEventQueue(&queue_); }

    // IUnknown
    STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
        if (!ppv) return E_POINTER;
        if (riid == IID_IUnknown || riid == __uuidof(IMFMediaEventGenerator) || riid == __uuidof(IMFMediaStream) ||
            riid == __uuidof(IMFMediaStream2)) {
            *ppv = static_cast<IMFMediaStream2*>(this);
        } else if (riid == __uuidof(IKsControl)) {
            *ppv = static_cast<IKsControl*>(this);
        } else {
            *ppv = nullptr;
            return E_NOINTERFACE;
        }
        AddRef();
        return S_OK;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return ++ref_; }
    STDMETHODIMP_(ULONG) Release() override {
        ULONG r = --ref_;
        if (r == 0) delete this;
        return r;
    }

    // IMFMediaEventGenerator
    STDMETHODIMP GetEvent(DWORD flags, IMFMediaEvent** ev) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->GetEvent(flags, ev);
        q->Release();
        return hr;
    }
    STDMETHODIMP BeginGetEvent(IMFAsyncCallback* cb, IUnknown* state) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->BeginGetEvent(cb, state);
        q->Release();
        return hr;
    }
    STDMETHODIMP EndGetEvent(IMFAsyncResult* result, IMFMediaEvent** ev) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->EndGetEvent(result, ev);
        q->Release();
        return hr;
    }
    STDMETHODIMP QueueEvent(MediaEventType met, REFGUID ext, HRESULT status, const PROPVARIANT* value) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->QueueEventParamVar(met, ext, status, value);
        q->Release();
        return hr;
    }

    // IMFMediaStream
    STDMETHODIMP GetMediaSource(IMFMediaSource** out) override;
    STDMETHODIMP GetStreamDescriptor(IMFStreamDescriptor** out) override {
        if (!out) return E_POINTER;
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        *out = sd_;
        sd_->AddRef();
        return S_OK;
    }
    STDMETHODIMP RequestSample(IUnknown* token) override {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        if (state_ != MF_STREAM_STATE_RUNNING) return MF_E_MEDIA_SOURCE_WRONGSTATE;

        // 30 imágenes por segundo con horario fijo (en unidades de 100 ns): Sleep redondea a ~16 ms, así que se
        // espera hasta la hora de la siguiente y no «33 ms desde la última», que daba unas 21 por segundo.
        const LONGLONG period = 10'000'000 / VEGACAM_FPS;
        LONGLONG now = MFGetSystemTime();
        if (nextDue_ == 0 || now - nextDue_ > period) nextDue_ = now;  // primera, o se quedó atrás: no recupera
        while (now < nextDue_) {
            Sleep(DWORD((nextDue_ - now) / 10'000) > 1 ? DWORD((nextDue_ - now) / 10'000) - 1 : 0);
            now = MFGetSystemTime();
        }
        nextDue_ += period;
        lastSample_ = GetTickCount64();

        IMFSample* sample = nullptr;
        IMFMediaBuffer* buffer = nullptr;
        HRESULT hr = MFCreateSample(&sample);
        if (SUCCEEDED(hr)) hr = MFCreateMemoryBuffer(VEGACAM_FRAME_BYTES, &buffer);
        if (SUCCEEDED(hr)) {
            BYTE* data = nullptr;
            hr = buffer->Lock(&data, nullptr, nullptr);
            if (SUCCEEDED(hr)) {
                if (!frames_.Copy(data)) DrawNoSignal(data, lastSample_);
                buffer->Unlock();
                hr = buffer->SetCurrentLength(VEGACAM_FRAME_BYTES);
            }
        }
        if (SUCCEEDED(hr)) hr = sample->AddBuffer(buffer);
        if (SUCCEEDED(hr)) hr = sample->SetSampleTime(MFGetSystemTime());
        if (SUCCEEDED(hr)) hr = sample->SetSampleDuration(10'000'000 / VEGACAM_FPS);
        if (SUCCEEDED(hr) && token) hr = sample->SetUnknown(MFSampleExtension_Token, token);
        if (SUCCEEDED(hr)) hr = queue_->QueueEventParamUnk(MEMediaSample, GUID_NULL, S_OK, sample);
        SafeRelease(buffer);
        SafeRelease(sample);
        if (FAILED(hr)) Log("RequestSample falló: 0x%08lx", hr);
        return hr;
    }

    // IMFMediaStream2
    STDMETHODIMP SetStreamState(MF_STREAM_STATE value) override {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        if (value == state_) return S_OK;
        state_ = value;
        MediaEventType ev = value == MF_STREAM_STATE_RUNNING   ? MEStreamStarted
                            : value == MF_STREAM_STATE_PAUSED  ? MEStreamPaused
                                                               : MEStreamStopped;
        return queue_->QueueEventParamVar(ev, GUID_NULL, S_OK, nullptr);
    }
    STDMETHODIMP GetStreamState(MF_STREAM_STATE* value) override {
        if (!value) return E_POINTER;
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        *value = state_;
        return S_OK;
    }

    // IKsControl: esta cámara no tiene controles (ni brillo ni enfoque).
    STDMETHODIMP KsProperty(PKSPROPERTY, ULONG, LPVOID, ULONG, ULONG*) override {
        return HRESULT_FROM_WIN32(ERROR_SET_NOT_FOUND);
    }
    STDMETHODIMP KsMethod(PKSMETHOD, ULONG, LPVOID, ULONG, ULONG*) override {
        return HRESULT_FROM_WIN32(ERROR_SET_NOT_FOUND);
    }
    STDMETHODIMP KsEvent(PKSEVENT, ULONG, LPVOID, ULONG, ULONG*) override {
        return HRESULT_FROM_WIN32(ERROR_SET_NOT_FOUND);
    }

    HRESULT Start(const PROPVARIANT* at) {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        state_ = MF_STREAM_STATE_RUNNING;
        return queue_->QueueEventParamVar(MEStreamStarted, GUID_NULL, S_OK, at);
    }
    HRESULT Stop() {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        state_ = MF_STREAM_STATE_STOPPED;
        return queue_->QueueEventParamVar(MEStreamStopped, GUID_NULL, S_OK, nullptr);
    }
    void Shutdown() {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return;
        shut_ = true;
        if (queue_) queue_->Shutdown();
        SafeRelease(queue_);
        SafeRelease(sd_);
        source_ = nullptr;  // sin referencia: la fuente es quien nos tiene
    }

private:
    ~Stream() {
        SafeRelease(queue_);
        SafeRelease(sd_);
        --g_objects;
    }

    IMFMediaEventQueue* Queue() {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_ || !queue_) return nullptr;
        queue_->AddRef();
        return queue_;
    }

    std::atomic<ULONG> ref_{1};
    std::mutex mu_;
    Source* source_;
    IMFStreamDescriptor* sd_;
    IMFMediaEventQueue* queue_ = nullptr;
    MF_STREAM_STATE state_ = MF_STREAM_STATE_STOPPED;
    bool shut_ = false;
    ULONGLONG lastSample_ = 0;
    LONGLONG nextDue_ = 0;
    FrameFile frames_;
};

// --- La fuente (lo que Windows ve como cámara) ---

class Source : public IMFMediaSourceEx, public IMFGetService, public IKsControl {
public:
    Source() { ++g_objects; }

    HRESULT Init() {
        HRESULT hr = MFCreateEventQueue(&queue_);
        if (SUCCEEDED(hr)) hr = MFCreateAttributes(&attrs_, 4);
        IMFMediaType* type = nullptr;
        if (SUCCEEDED(hr)) hr = MFCreateMediaType(&type);
        if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
        if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_NV12);
        if (SUCCEEDED(hr)) hr = MFSetAttributeSize(type, MF_MT_FRAME_SIZE, VEGACAM_WIDTH, VEGACAM_HEIGHT);
        if (SUCCEEDED(hr)) hr = MFSetAttributeRatio(type, MF_MT_FRAME_RATE, VEGACAM_FPS, 1);
        if (SUCCEEDED(hr)) hr = MFSetAttributeRatio(type, MF_MT_PIXEL_ASPECT_RATIO, 1, 1);
        if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive);
        if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_ALL_SAMPLES_INDEPENDENT, TRUE);
        if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_DEFAULT_STRIDE, VEGACAM_WIDTH);
        if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_SAMPLE_SIZE, VEGACAM_FRAME_BYTES);
        if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_FIXED_SIZE_SAMPLES, TRUE);
        if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AVG_BITRATE, VEGACAM_FRAME_BYTES * 8 * VEGACAM_FPS);

        IMFStreamDescriptor* sd = nullptr;
        if (SUCCEEDED(hr)) hr = MFCreateStreamDescriptor(0, 1, &type, &sd);
        IMFMediaTypeHandler* handler = nullptr;
        if (SUCCEEDED(hr)) hr = sd->GetMediaTypeHandler(&handler);
        if (SUCCEEDED(hr)) hr = handler->SetCurrentMediaType(type);
        // Lo que el servidor de fotogramas pide a cada flujo de una cámara.
        if (SUCCEEDED(hr)) hr = sd->SetGUID(MF_DEVICESTREAM_STREAM_CATEGORY, PINNAME_VIDEO_CAPTURE);
        if (SUCCEEDED(hr)) hr = sd->SetUINT32(MF_DEVICESTREAM_STREAM_ID, 0);
        if (SUCCEEDED(hr)) hr = sd->SetUINT32(MF_DEVICESTREAM_FRAMESERVER_SHARED, 1);
        if (SUCCEEDED(hr)) hr = sd->SetUINT32(MF_DEVICESTREAM_ATTRIBUTE_FRAMESOURCE_TYPES, MFFrameSourceTypes_Color);
        if (SUCCEEDED(hr)) hr = MFCreatePresentationDescriptor(1, &sd, &pd_);
        if (SUCCEEDED(hr)) hr = pd_->SelectStream(0);
        if (SUCCEEDED(hr)) {
            stream_ = new (std::nothrow) Stream(this, sd);
            hr = stream_ ? stream_->Init() : E_OUTOFMEMORY;
        }
        SafeRelease(handler);
        SafeRelease(sd);
        SafeRelease(type);
        Log("fuente creada: 0x%08lx", hr);
        return hr;
    }

    // IUnknown
    STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
        if (!ppv) return E_POINTER;
        if (riid == IID_IUnknown || riid == __uuidof(IMFMediaEventGenerator) || riid == __uuidof(IMFMediaSource) ||
            riid == __uuidof(IMFMediaSourceEx)) {
            *ppv = static_cast<IMFMediaSourceEx*>(this);
        } else if (riid == __uuidof(IMFGetService)) {
            *ppv = static_cast<IMFGetService*>(this);
        } else if (riid == __uuidof(IKsControl)) {
            *ppv = static_cast<IKsControl*>(this);
        } else {
            *ppv = nullptr;
            return E_NOINTERFACE;
        }
        AddRef();
        return S_OK;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return ++ref_; }
    STDMETHODIMP_(ULONG) Release() override {
        ULONG r = --ref_;
        if (r == 0) delete this;
        return r;
    }

    // IMFMediaEventGenerator
    STDMETHODIMP GetEvent(DWORD flags, IMFMediaEvent** ev) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->GetEvent(flags, ev);
        q->Release();
        return hr;
    }
    STDMETHODIMP BeginGetEvent(IMFAsyncCallback* cb, IUnknown* state) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->BeginGetEvent(cb, state);
        q->Release();
        return hr;
    }
    STDMETHODIMP EndGetEvent(IMFAsyncResult* result, IMFMediaEvent** ev) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->EndGetEvent(result, ev);
        q->Release();
        return hr;
    }
    STDMETHODIMP QueueEvent(MediaEventType met, REFGUID ext, HRESULT status, const PROPVARIANT* value) override {
        IMFMediaEventQueue* q = Queue();
        if (!q) return MF_E_SHUTDOWN;
        HRESULT hr = q->QueueEventParamVar(met, ext, status, value);
        q->Release();
        return hr;
    }

    // IMFMediaSource
    STDMETHODIMP GetCharacteristics(DWORD* out) override {
        if (!out) return E_POINTER;
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        *out = MFMEDIASOURCE_IS_LIVE;
        return S_OK;
    }
    STDMETHODIMP CreatePresentationDescriptor(IMFPresentationDescriptor** out) override {
        if (!out) return E_POINTER;
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        return pd_->Clone(out);
    }
    STDMETHODIMP Start(IMFPresentationDescriptor* pd, const GUID* format, const PROPVARIANT* start) override {
        if (!pd || !start) return E_INVALIDARG;
        if (format && *format != GUID_NULL) return MF_E_UNSUPPORTED_TIME_FORMAT;
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        BOOL selected = FALSE;
        IMFStreamDescriptor* sd = nullptr;
        HRESULT hr = pd->GetStreamDescriptorByIndex(0, &selected, &sd);
        SafeRelease(sd);
        if (FAILED(hr)) return hr;
        PROPVARIANT now;
        InitPropVariantFromInt64(MFGetSystemTime(), &now);
        if (selected) {
            hr = queue_->QueueEventParamUnk(started_ ? MEUpdatedStream : MENewStream, GUID_NULL, S_OK,
                                            static_cast<IMFMediaStream2*>(stream_));
            if (SUCCEEDED(hr)) hr = stream_->Start(&now);
            started_ = true;
        }
        if (SUCCEEDED(hr)) hr = queue_->QueueEventParamVar(MESourceStarted, GUID_NULL, S_OK, &now);
        PropVariantClear(&now);
        Log("Start: 0x%08lx", hr);
        return hr;
    }
    STDMETHODIMP Stop() override {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        HRESULT hr = stream_->Stop();
        if (SUCCEEDED(hr)) hr = queue_->QueueEventParamVar(MESourceStopped, GUID_NULL, S_OK, nullptr);
        Log("Stop: 0x%08lx", hr);
        return hr;
    }
    STDMETHODIMP Pause() override { return MF_E_INVALID_STATE_TRANSITION; }
    STDMETHODIMP Shutdown() override {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        shut_ = true;
        if (stream_) stream_->Shutdown();
        SafeRelease(stream_);
        if (queue_) queue_->Shutdown();
        SafeRelease(queue_);
        SafeRelease(pd_);
        SafeRelease(attrs_);
        Log("Shutdown");
        return S_OK;
    }

    // IMFMediaSourceEx
    STDMETHODIMP GetSourceAttributes(IMFAttributes** out) override {
        if (!out) return E_POINTER;
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        *out = attrs_;
        attrs_->AddRef();
        return S_OK;
    }
    STDMETHODIMP GetStreamAttributes(DWORD id, IMFAttributes** out) override {
        if (!out) return E_POINTER;
        if (id != 0) return MF_E_INVALIDSTREAMNUMBER;
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_) return MF_E_SHUTDOWN;
        IMFStreamDescriptor* sd = nullptr;
        BOOL selected = FALSE;
        HRESULT hr = pd_->GetStreamDescriptorByIndex(0, &selected, &sd);
        if (SUCCEEDED(hr)) hr = sd->QueryInterface(IID_PPV_ARGS(out));
        SafeRelease(sd);
        return hr;
    }
    STDMETHODIMP SetD3DManager(IUnknown*) override { return S_OK; }  // las imágenes van en memoria normal

    // IMFGetService
    STDMETHODIMP GetService(REFGUID, REFIID, LPVOID* out) override {
        if (out) *out = nullptr;
        return MF_E_UNSUPPORTED_SERVICE;
    }

    // IKsControl
    STDMETHODIMP KsProperty(PKSPROPERTY, ULONG, LPVOID, ULONG, ULONG*) override {
        return HRESULT_FROM_WIN32(ERROR_SET_NOT_FOUND);
    }
    STDMETHODIMP KsMethod(PKSMETHOD, ULONG, LPVOID, ULONG, ULONG*) override {
        return HRESULT_FROM_WIN32(ERROR_SET_NOT_FOUND);
    }
    STDMETHODIMP KsEvent(PKSEVENT, ULONG, LPVOID, ULONG, ULONG*) override {
        return HRESULT_FROM_WIN32(ERROR_SET_NOT_FOUND);
    }

private:
    ~Source() {
        if (stream_) stream_->Shutdown();
        SafeRelease(stream_);
        SafeRelease(queue_);
        SafeRelease(pd_);
        SafeRelease(attrs_);
        --g_objects;
    }

    IMFMediaEventQueue* Queue() {
        std::lock_guard<std::mutex> lock(mu_);
        if (shut_ || !queue_) return nullptr;
        queue_->AddRef();
        return queue_;
    }

    std::atomic<ULONG> ref_{1};
    std::mutex mu_;
    IMFMediaEventQueue* queue_ = nullptr;
    IMFAttributes* attrs_ = nullptr;
    IMFPresentationDescriptor* pd_ = nullptr;
    Stream* stream_ = nullptr;
    bool started_ = false;
    bool shut_ = false;
};

STDMETHODIMP Stream::GetMediaSource(IMFMediaSource** out) {
    if (!out) return E_POINTER;
    std::lock_guard<std::mutex> lock(mu_);
    if (shut_ || !source_) return MF_E_SHUTDOWN;
    return source_->QueryInterface(IID_PPV_ARGS(out));
}

// --- El «activador»: lo que se crea con el CLSID; crea la fuente cuando Windows la pide ---

#define DELEGATE(call) return attrs_->call
class Activate : public IMFActivate {
public:
    Activate() { ++g_objects; }
    HRESULT Init() { return MFCreateAttributes(&attrs_, 4); }

    STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
        if (!ppv) return E_POINTER;
        if (riid == IID_IUnknown || riid == __uuidof(IMFAttributes) || riid == __uuidof(IMFActivate)) {
            *ppv = static_cast<IMFActivate*>(this);
            AddRef();
            return S_OK;
        }
        *ppv = nullptr;
        return E_NOINTERFACE;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return ++ref_; }
    STDMETHODIMP_(ULONG) Release() override {
        ULONG r = --ref_;
        if (r == 0) delete this;
        return r;
    }

    // IMFAttributes: lo guarda un almacén normal
    STDMETHODIMP GetItem(REFGUID k, PROPVARIANT* v) override { DELEGATE(GetItem(k, v)); }
    STDMETHODIMP GetItemType(REFGUID k, MF_ATTRIBUTE_TYPE* t) override { DELEGATE(GetItemType(k, t)); }
    STDMETHODIMP CompareItem(REFGUID k, REFPROPVARIANT v, BOOL* r) override { DELEGATE(CompareItem(k, v, r)); }
    STDMETHODIMP Compare(IMFAttributes* o, MF_ATTRIBUTES_MATCH_TYPE m, BOOL* r) override {
        DELEGATE(Compare(o, m, r));
    }
    STDMETHODIMP GetUINT32(REFGUID k, UINT32* v) override { DELEGATE(GetUINT32(k, v)); }
    STDMETHODIMP GetUINT64(REFGUID k, UINT64* v) override { DELEGATE(GetUINT64(k, v)); }
    STDMETHODIMP GetDouble(REFGUID k, double* v) override { DELEGATE(GetDouble(k, v)); }
    STDMETHODIMP GetGUID(REFGUID k, GUID* v) override { DELEGATE(GetGUID(k, v)); }
    STDMETHODIMP GetStringLength(REFGUID k, UINT32* n) override { DELEGATE(GetStringLength(k, n)); }
    STDMETHODIMP GetString(REFGUID k, LPWSTR s, UINT32 n, UINT32* len) override { DELEGATE(GetString(k, s, n, len)); }
    STDMETHODIMP GetAllocatedString(REFGUID k, LPWSTR* s, UINT32* len) override {
        DELEGATE(GetAllocatedString(k, s, len));
    }
    STDMETHODIMP GetBlobSize(REFGUID k, UINT32* n) override { DELEGATE(GetBlobSize(k, n)); }
    STDMETHODIMP GetBlob(REFGUID k, UINT8* b, UINT32 n, UINT32* len) override { DELEGATE(GetBlob(k, b, n, len)); }
    STDMETHODIMP GetAllocatedBlob(REFGUID k, UINT8** b, UINT32* n) override { DELEGATE(GetAllocatedBlob(k, b, n)); }
    STDMETHODIMP GetUnknown(REFGUID k, REFIID riid, LPVOID* p) override { DELEGATE(GetUnknown(k, riid, p)); }
    STDMETHODIMP SetItem(REFGUID k, REFPROPVARIANT v) override { DELEGATE(SetItem(k, v)); }
    STDMETHODIMP DeleteItem(REFGUID k) override { DELEGATE(DeleteItem(k)); }
    STDMETHODIMP DeleteAllItems() override { DELEGATE(DeleteAllItems()); }
    STDMETHODIMP SetUINT32(REFGUID k, UINT32 v) override { DELEGATE(SetUINT32(k, v)); }
    STDMETHODIMP SetUINT64(REFGUID k, UINT64 v) override { DELEGATE(SetUINT64(k, v)); }
    STDMETHODIMP SetDouble(REFGUID k, double v) override { DELEGATE(SetDouble(k, v)); }
    STDMETHODIMP SetGUID(REFGUID k, REFGUID v) override { DELEGATE(SetGUID(k, v)); }
    STDMETHODIMP SetString(REFGUID k, LPCWSTR v) override { DELEGATE(SetString(k, v)); }
    STDMETHODIMP SetBlob(REFGUID k, const UINT8* b, UINT32 n) override { DELEGATE(SetBlob(k, b, n)); }
    STDMETHODIMP SetUnknown(REFGUID k, IUnknown* u) override { DELEGATE(SetUnknown(k, u)); }
    STDMETHODIMP LockStore() override { DELEGATE(LockStore()); }
    STDMETHODIMP UnlockStore() override { DELEGATE(UnlockStore()); }
    STDMETHODIMP GetCount(UINT32* n) override { DELEGATE(GetCount(n)); }
    STDMETHODIMP GetItemByIndex(UINT32 i, GUID* k, PROPVARIANT* v) override { DELEGATE(GetItemByIndex(i, k, v)); }
    STDMETHODIMP CopyAllItems(IMFAttributes* dest) override { DELEGATE(CopyAllItems(dest)); }

    // IMFActivate
    STDMETHODIMP ActivateObject(REFIID riid, void** ppv) override {
        if (!ppv) return E_POINTER;
        std::lock_guard<std::mutex> lock(mu_);
        if (!source_) {
            Source* s = new (std::nothrow) Source();
            if (!s) return E_OUTOFMEMORY;
            HRESULT hr = s->Init();
            if (FAILED(hr)) {
                s->Release();
                return hr;
            }
            source_ = s;
        }
        return source_->QueryInterface(riid, ppv);
    }
    STDMETHODIMP ShutdownObject() override {
        std::lock_guard<std::mutex> lock(mu_);
        if (source_) source_->Shutdown();
        SafeRelease(source_);
        return S_OK;
    }
    STDMETHODIMP DetachObject() override {
        std::lock_guard<std::mutex> lock(mu_);
        SafeRelease(source_);
        return S_OK;
    }

private:
    ~Activate() {
        SafeRelease(source_);
        SafeRelease(attrs_);
        --g_objects;
    }

    std::atomic<ULONG> ref_{1};
    std::mutex mu_;
    IMFAttributes* attrs_ = nullptr;
    Source* source_ = nullptr;
};
#undef DELEGATE

class Factory : public IClassFactory {
public:
    STDMETHODIMP QueryInterface(REFIID riid, void** ppv) override {
        if (!ppv) return E_POINTER;
        if (riid == IID_IUnknown || riid == IID_IClassFactory) {
            *ppv = static_cast<IClassFactory*>(this);
            return S_OK;
        }
        *ppv = nullptr;
        return E_NOINTERFACE;
    }
    STDMETHODIMP_(ULONG) AddRef() override { return 2; }  // vive con la DLL
    STDMETHODIMP_(ULONG) Release() override { return 1; }
    STDMETHODIMP CreateInstance(IUnknown* outer, REFIID riid, void** ppv) override {
        if (!ppv) return E_POINTER;
        *ppv = nullptr;
        if (outer) return CLASS_E_NOAGGREGATION;
        Activate* a = new (std::nothrow) Activate();
        if (!a) return E_OUTOFMEMORY;
        HRESULT hr = a->Init();
        if (SUCCEEDED(hr)) hr = a->QueryInterface(riid, ppv);
        a->Release();
        Log("CreateInstance: 0x%08lx", hr);
        return hr;
    }
    STDMETHODIMP LockServer(BOOL lock) override {
        if (lock)
            ++g_locks;
        else
            --g_locks;
        return S_OK;
    }
};

Factory g_factory;

LONG SetKey(HKEY root, const wchar_t* path, const wchar_t* name, const wchar_t* value) {
    HKEY key = nullptr;
    LONG r = RegCreateKeyExW(root, path, 0, nullptr, 0, KEY_WRITE, nullptr, &key, nullptr);
    if (r != ERROR_SUCCESS) return r;
    r = RegSetValueExW(key, name, 0, REG_SZ, reinterpret_cast<const BYTE*>(value),
                       DWORD((wcslen(value) + 1) * sizeof(wchar_t)));
    RegCloseKey(key);
    return r;
}

const wchar_t* const kClsidKey = L"Software\\Classes\\CLSID\\" VEGACAM_CLSID_STRING;

}  // namespace

extern "C" BOOL WINAPI DllMain(HINSTANCE instance, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        g_module = instance;
        DisableThreadLibraryCalls(instance);
    }
    return TRUE;
}

STDAPI DllGetClassObject(REFCLSID clsid, REFIID riid, void** ppv) {
    if (clsid != CLSID_VegaCam) return CLASS_E_CLASSNOTAVAILABLE;
    return g_factory.QueryInterface(riid, ppv);
}

STDAPI DllCanUnloadNow() { return g_objects == 0 && g_locks == 0 ? S_OK : S_FALSE; }

// Con regsvr32 (como administrador): el servicio de cámaras solo mira en HKLM.
STDAPI DllRegisterServer() {
    wchar_t path[MAX_PATH];
    if (!GetModuleFileNameW(g_module, path, MAX_PATH)) return HRESULT_FROM_WIN32(GetLastError());
    wchar_t inproc[256];
    swprintf_s(inproc, L"%s\\InprocServer32", kClsidKey);
    LONG r = SetKey(HKEY_LOCAL_MACHINE, kClsidKey, nullptr, VEGACAM_NAME);
    if (r == ERROR_SUCCESS) r = SetKey(HKEY_LOCAL_MACHINE, inproc, nullptr, path);
    if (r == ERROR_SUCCESS) r = SetKey(HKEY_LOCAL_MACHINE, inproc, L"ThreadingModel", L"Both");
    return HRESULT_FROM_WIN32(r);
}

STDAPI DllUnregisterServer() {
    LONG r = RegDeleteTreeW(HKEY_LOCAL_MACHINE, kClsidKey);
    return r == ERROR_SUCCESS || r == ERROR_FILE_NOT_FOUND ? S_OK : HRESULT_FROM_WIN32(r);
}
