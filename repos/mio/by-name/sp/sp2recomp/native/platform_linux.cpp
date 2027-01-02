// platform_linux.cpp -- the host layer the MIT Splatoon 2 runtime needs on Linux (x86-64 and aarch64).
//
// This is the same contract platform_mac.cpp implements on Apple silicon, built for Linux: mmap at fixed guest
// addresses, pthreads, an SDL3 window with a Vulkan surface, SDL3 gamepad + keyboard, SDL3 audio, a signal crash
// handler and main(). The renderer is the runtime's own Vulkan backend, so no Metal layer exists here: the surface
// comes from SDL (X11, Wayland, or a headless VK_EXT_headless_surface when there is no display at all).
//
// SDL owns the event loop on the main thread: main() starts the game (nx::boot) on its own thread and then polls
// events. Anything that touches the window (creating it, its surface) is done there; the game's threads ask for it
// and wait. Input is sampled on the main thread into a snapshot read_pad() copies.
//
// Data: NX_DATA_ROOT or game's pc_data_root ("private/<game>"): analysis/{main,sdk}.bin, extract/romfs, user/.
// Settings: NX_<KEY> environment variables, as on Windows and macOS.
#include <dlfcn.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <time.h>
#include <ucontext.h>
#include <unistd.h>

#include <algorithm>
#include <atomic>
#include <cctype>
#include <cerrno>
#include <climits>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <filesystem>
#include <functional>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

#include <SDL3/SDL.h>
#include <SDL3/SDL_vulkan.h>

#define VK_NO_PROTOTYPES
#include <vulkan/vulkan.h>

#include <nx/game.h>
#include <nx/runtime.h>

#include "kernel.h"
#include "platform.h"

namespace nx {
void boot();
}

namespace nx::plat {

namespace {

// Work for the main thread (window creation, surface creation), run between event polls.
std::mutex g_main_lock;
std::deque<std::function<void()>> g_main_work;
std::thread::id g_main_thread;
std::atomic<bool> g_video{false};

void run_on_main(std::function<void()> fn) {
    if (std::this_thread::get_id() == g_main_thread) {
        fn();
        return;
    }
    std::mutex m;
    std::condition_variable cv;
    bool done = false;
    {
        std::lock_guard lk(g_main_lock);
        g_main_work.push_back([&] {
            fn();
            std::lock_guard l2(m);
            done = true;
            cv.notify_one();
        });
    }
    std::unique_lock lk(m);
    cv.wait(lk, [&] { return done; });
}

SDL_Window* g_window = nullptr;
std::atomic<bool> g_minimized{false};
std::atomic<uint32_t> g_pixel_w{0}, g_pixel_h{0};

std::mutex g_pad_lock;
PadState g_pad;

}  // namespace

// ---- memory ---------------------------------------------------------------------------------------------------

// MAP_FIXED_NOREPLACE gives exactly the address asked for or fails; no probing loop needed (Linux 4.17+).
bool reserve(uint64_t addr, uint64_t size) {
    void* p = mmap(reinterpret_cast<void*>(addr), size, PROT_NONE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE | MAP_FIXED_NOREPLACE, -1, 0);
    if (p == MAP_FAILED) return false;
    if (reinterpret_cast<uint64_t>(p) == addr) return true;
    munmap(p, size);  // an older kernel treated the flag as a hint
    return false;
}

// The loader commits module memory without a preceding reserve on some paths, so a bare mprotect can fail with
// ENOMEM: install the mapping outright in that case.
bool commit(uint64_t addr, uint64_t size) {
    if (mprotect(reinterpret_cast<void*>(addr), size, PROT_READ | PROT_WRITE) == 0) return true;
    void* p = mmap(reinterpret_cast<void*>(addr), size, PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED, -1, 0);
    return p != MAP_FAILED && reinterpret_cast<uint64_t>(p) == addr;
}

void decommit(uint64_t addr, uint64_t size) {
    (void)madvise(reinterpret_cast<void*>(addr), size, MADV_DONTNEED);
    (void)mprotect(reinterpret_cast<void*>(addr), size, PROT_NONE);
}

// ---- threads and time -----------------------------------------------------------------------------------------

struct ThreadStart {
    ThreadFn fn;
    void* arg;
};

static void* thread_entry(void* p) {
    ThreadStart s = *static_cast<ThreadStart*>(p);
    delete static_cast<ThreadStart*>(p);
    s.fn(s.arg);
    return nullptr;
}

void start_thread(ThreadFn fn, void* arg, size_t stack_size) {
    pthread_attr_t a;
    pthread_attr_init(&a);
    pthread_attr_setstacksize(&a, (stack_size + 0x3FFF) & ~size_t(0x3FFF));
    pthread_attr_setdetachstate(&a, PTHREAD_CREATE_DETACHED);
    pthread_t t;
    pthread_create(&t, &a, thread_entry, new ThreadStart{fn, arg});
    pthread_attr_destroy(&a);
}

void exit_thread() { pthread_exit(nullptr); }
void exit_process(int code) { _exit(code); }

void sleep_ns(int64_t ns) {
    if (ns <= 0) return;
    timespec ts{time_t(ns / 1000000000), long(ns % 1000000000)};
    while (nanosleep(&ts, &ts) == -1 && errno == EINTR) {
    }
}

// Wonder's job system yields after every job item and in its barriers; sched_yield is the cheap Linux call (no
// Darwin thread_switch priority penalty to work around).
void yield() { sched_yield(); }

void set_thread_name(const char* name) {
    if (name == nullptr) return;
    char buf[16];
    std::strncpy(buf, name, sizeof(buf) - 1);
    buf[sizeof(buf) - 1] = '\0';
    (void)pthread_setname_np(pthread_self(), buf);
}

int64_t current_thread_id() { return static_cast<int64_t>(gettid()); }

bool profile(const int64_t*, const uint64_t* const*, size_t, int, const std::string&) { return false; }  // use perf

uint64_t monotonic_ns() {
    timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return static_cast<uint64_t>(ts.tv_sec) * 1000000000ull + static_cast<uint64_t>(ts.tv_nsec);
}

// ---- files and output -----------------------------------------------------------------------------------------

FILE* fopen_utf8(const std::string& path, const char* mode) { return std::fopen(path.c_str(), mode); }
int64_t ftell64(FILE* f) { return static_cast<int64_t>(ftello(f)); }
int fseek64(FILE* f, int64_t off, int origin) { return fseeko(f, static_cast<off_t>(off), origin); }

uint64_t read_at(FILE* f, int64_t off, void* buf, uint64_t size) {
    if (f == nullptr || buf == nullptr) return 0;
    if (size > uint64_t(SSIZE_MAX)) return 0;  // the game passes -1 as "everything": fread read nothing
    const int fd = fileno(f);
    uint64_t done = 0;
    while (done < size) {
        ssize_t n = pread(fd, static_cast<uint8_t*>(buf) + done, size_t(size - done), off + int64_t(done));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) break;
        done += uint64_t(n);
    }
    return done;
}

bool make_dirs(const std::string& path) {
    std::error_code ec;
    std::filesystem::create_directories(path, ec);
    return !ec;
}

void log_line(const char* line) {
    if (line == nullptr) return;
    std::fprintf(stderr, "%s\n", line);
}

// The line offsets of the diagnostics probes are a Windows-log feature (platform_win.cpp).
uint64_t log_pos() { return 0; }

std::string data_root() {
    const char* r = std::getenv("NX_DATA_ROOT");
    return r ? r : nx::game::kInfo.pc_data_root;
}

std::string setting(const std::string& key) {
    std::string env = "NX_";
    for (char ch : key) env += char(std::toupper(static_cast<unsigned char>(ch)));
    const char* v = std::getenv(env.c_str());
    return v ? v : "";
}

// ---- diagnostics the Windows host provides (census_win.cpp) ----------------------------------------------------

void native_threads_report(int ms) { (void)ms; }
void native_thread_note(int32_t host_tid, const char* what) {
    (void)host_tid;
    (void)what;
}

// CPU time of the whole process (100 ns units), kernel + user, all threads.
bool process_cpu_100ns(uint64_t& out) {
    rusage usage{};
    if (getrusage(RUSAGE_SELF, &usage) != 0) return false;
    out = (uint64_t(usage.ru_utime.tv_sec) + uint64_t(usage.ru_stime.tv_sec)) * 10'000'000ull
        + (uint64_t(usage.ru_utime.tv_usec) + uint64_t(usage.ru_stime.tv_usec)) * 10ull;
    return true;
}

uint64_t memguard_overlap_ns(uint64_t, uint64_t) { return 0; }

// ---- memory guard (memguard_mac.cpp's counterpart): the process's resident size is checked every 250 ms; past the
// limit the process ends at once, so a leak can never push the machine into swap until it freezes. NX_MEM_LIMIT_GB
// sets the limit explicitly; otherwise it is sized from the machine (three quarters of the memory the process may
// use, capped at that minus a 2 GiB reserve and never below half of it). The footprint is logged every 30 s so
// growth shows before it matters.
namespace {

uint64_t resident_bytes() {
    FILE* f = std::fopen("/proc/self/status", "r");
    if (!f) return 0;
    char line[256];
    uint64_t kb = 0;
    while (std::fgets(line, sizeof line, f)) {
        if (std::sscanf(line, "VmRSS: %llu kB", reinterpret_cast<unsigned long long*>(&kb)) == 1) break;
    }
    std::fclose(f);
    return kb * 1024ull;
}

// Physical memory, or the container's cgroup limit when that is lower: /proc/meminfo
// and sysconf report the host's RAM inside a container.
uint64_t available_bytes() {
    long pages = sysconf(_SC_PHYS_PAGES);
    long page = sysconf(_SC_PAGE_SIZE);
    uint64_t total = pages > 0 && page > 0 ? uint64_t(pages) * uint64_t(page) : 0;
    const char* const cgroups[] = {
        "/sys/fs/cgroup/memory.max",                    // cgroup v2: "max" means unlimited
        "/sys/fs/cgroup/memory/memory.limit_in_bytes",  // cgroup v1: a sentinel means unlimited
    };
    for (const char* path : cgroups) {
        FILE* f = std::fopen(path, "r");
        if (!f) continue;
        char buf[64] = {};
        const bool line = std::fgets(buf, sizeof buf, f) != nullptr;
        std::fclose(f);
        unsigned long long v = 0;
        if (line && std::sscanf(buf, "%llu", &v) == 1 && v > 0 && (total == 0 || v < total)) total = v;
        break;
    }
    return total;
}

}  // namespace

void start_memory_guard() {
    const char* e = std::getenv("NX_MEM_LIMIT_GB");
    const double explicit_gb = e ? std::atof(e) : 0.0;
    const double available_gb = double(available_bytes()) / double(1ull << 30);
    double gb;
    if (explicit_gb > 0) {
        gb = explicit_gb;
    } else if (available_gb > 0) {
        gb = available_gb * 0.75;
        if (gb > available_gb - 2.0) gb = available_gb - 2.0;
        if (gb < available_gb * 0.5) gb = available_gb * 0.5;
    } else {
        gb = 8.0;  // no memory information available: keep the old fixed default
    }
    const uint64_t limit = uint64_t(gb * double(1ull << 30));
    // stderr, like the over-limit message: the runtime log sink is not set up
    // this early, and the chosen limit must be visible from the first run.
    std::fprintf(stderr, "memory: limit %.2f GB (%s, %.2f GB available)\n", gb,
                 explicit_gb > 0 ? "NX_MEM_LIMIT_GB" : "auto-sized", available_gb);
    std::thread([limit, gb] {
        uint64_t ticks = 0, peak = 0;
        for (;;) {
            std::this_thread::sleep_for(std::chrono::milliseconds(250));
            uint64_t f = resident_bytes();
            if (f > peak) peak = f;
            if (++ticks % 120 == 0)
                log("memory: %.2f GB (peak %.2f GB, limit %.1f GB)", double(f) / double(1ull << 30),
                    double(peak) / double(1ull << 30), gb);
            if (f > limit) {
                char msg[160];
                std::snprintf(msg, sizeof msg,
                              "memory: %.2f GB is over the %.1f GB limit (NX_MEM_LIMIT_GB): stopping",
                              double(f) / double(1ull << 30), gb);
                log("%s", msg);
                std::fprintf(stderr, "%s\n", msg);
                _exit(3);
            }
        }
    }).detach();
}

// ---- window ---------------------------------------------------------------------------------------------------

bool headless() {
    static const bool on = std::getenv("NX_HEADLESS") != nullptr;
    return on;
}

namespace {

bool video_available() { return g_video.load(); }

// Only X11 and Wayland can host a Vulkan surface here; SDL's dummy driver (SDL_VIDEODRIVER=dummy) cannot.
bool windowing_driver() {
    if (!video_available()) return false;
    const char* driver = SDL_GetCurrentVideoDriver();
    return driver && (std::strcmp(driver, "x11") == 0 || std::strcmp(driver, "wayland") == 0);
}

}  // namespace

void* create_window() {
    if (!windowing_driver()) return nullptr;  // no display: the Vulkan backend gets a headless surface instead
    run_on_main([] {
        if (g_window) return;
        int w = 1280, h = 720;
        std::string r = setting("resolution");
        if (!r.empty()) std::sscanf(r.c_str(), "%dx%d", &w, &h);
        g_window = SDL_CreateWindow(nx::game::kInfo.title, w, h,
                                    SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY | SDL_WINDOW_VULKAN |
                                        (headless() ? SDL_WINDOW_HIDDEN : 0));
        if (!g_window) {
            log_line(SDL_GetError());
            return;
        }
        if (!headless()) SDL_RaiseWindow(g_window);
        int pw = 0, ph = 0;
        SDL_GetWindowSizeInPixels(g_window, &pw, &ph);
        g_pixel_w = uint32_t(pw), g_pixel_h = uint32_t(ph);
    });
    return g_window;
}

void release_window(void*) {}
uint64_t window_generation() { return 1; }
bool window_minimized() { return g_minimized; }

void window_size(uint32_t& w, uint32_t& h) {
    w = g_pixel_w;
    h = g_pixel_h;
}

void screen_size(uint32_t& w, uint32_t& h) { window_size(w, h); }
float default_render_scale() { return 1.0f; }

// ---- input: first SDL gamepad + keyboard (sampled on the main thread) ------------------------------------------

static void sample_input() {
    PadState p;
    static SDL_Gamepad* pad = nullptr;
    if (!pad) {
        int n = 0;
        SDL_JoystickID* ids = SDL_GetGamepads(&n);
        if (ids && n > 0) pad = SDL_OpenGamepad(ids[0]);
        SDL_free(ids);
    }
    if (pad && !SDL_GamepadConnected(pad)) {
        SDL_CloseGamepad(pad);
        pad = nullptr;
    }
    if (pad) {
        // SDL names buttons by position (south/east/...); Nintendo's A is the east button, B the south one.
        struct Map {
            SDL_GamepadButton b;
            uint64_t bit;
        };
        static const Map map[] = {
            {SDL_GAMEPAD_BUTTON_EAST, kA},           {SDL_GAMEPAD_BUTTON_SOUTH, kB},
            {SDL_GAMEPAD_BUTTON_NORTH, kX},          {SDL_GAMEPAD_BUTTON_WEST, kY},
            {SDL_GAMEPAD_BUTTON_LEFT_SHOULDER, kL},  {SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER, kR},
            {SDL_GAMEPAD_BUTTON_START, kPlus},       {SDL_GAMEPAD_BUTTON_BACK, kMinus},
            {SDL_GAMEPAD_BUTTON_LEFT_STICK, kStickL}, {SDL_GAMEPAD_BUTTON_RIGHT_STICK, kStickR},
            {SDL_GAMEPAD_BUTTON_DPAD_LEFT, kLeft},   {SDL_GAMEPAD_BUTTON_DPAD_UP, kUp},
            {SDL_GAMEPAD_BUTTON_DPAD_RIGHT, kRight}, {SDL_GAMEPAD_BUTTON_DPAD_DOWN, kDown},
        };
        for (const Map& m : map)
            if (SDL_GetGamepadButton(pad, m.b)) p.buttons |= m.bit;
        if (SDL_GetGamepadAxis(pad, SDL_GAMEPAD_AXIS_LEFT_TRIGGER) > 12000) p.buttons |= kZL;
        if (SDL_GetGamepadAxis(pad, SDL_GAMEPAD_AXIS_RIGHT_TRIGGER) > 12000) p.buttons |= kZR;
        auto axis = [&](SDL_GamepadAxis a, bool invert) {
            int v = SDL_GetGamepadAxis(pad, a);
            if (v > -7849 && v < 7849) return 0;
            v = std::clamp(v, -kStickMax, kStickMax);
            return invert ? -v : v;
        };
        p.lx = axis(SDL_GAMEPAD_AXIS_LEFTX, false);
        p.ly = axis(SDL_GAMEPAD_AXIS_LEFTY, true);  // SDL: down is positive; Horizon: up is positive
        p.rx = axis(SDL_GAMEPAD_AXIS_RIGHTX, false);
        p.ry = axis(SDL_GAMEPAD_AXIS_RIGHTY, true);
    }
    // Keyboard: WASD / arrows move, Space A, Shift B (run), J X, K Y, Q/E L/R, Z/C ZL/ZR, Enter +, Esc -.
    if (g_window && (SDL_GetWindowFlags(g_window) & SDL_WINDOW_INPUT_FOCUS)) {
        const bool* k = SDL_GetKeyboardState(nullptr);
        if (k[SDL_SCANCODE_A] || k[SDL_SCANCODE_LEFT]) p.lx = -kStickMax, p.buttons |= kLeft;
        if (k[SDL_SCANCODE_D] || k[SDL_SCANCODE_RIGHT]) p.lx = kStickMax, p.buttons |= kRight;
        if (k[SDL_SCANCODE_W] || k[SDL_SCANCODE_UP]) p.ly = kStickMax, p.buttons |= kUp;
        if (k[SDL_SCANCODE_S] || k[SDL_SCANCODE_DOWN]) p.ly = -kStickMax, p.buttons |= kDown;
        if (k[SDL_SCANCODE_SPACE]) p.buttons |= kA;
        if (k[SDL_SCANCODE_LSHIFT] || k[SDL_SCANCODE_RSHIFT]) p.buttons |= kB;
        if (k[SDL_SCANCODE_J]) p.buttons |= kX;
        if (k[SDL_SCANCODE_K]) p.buttons |= kY;
        if (k[SDL_SCANCODE_Q]) p.buttons |= kL;
        if (k[SDL_SCANCODE_E]) p.buttons |= kR;
        if (k[SDL_SCANCODE_Z]) p.buttons |= kZL;
        if (k[SDL_SCANCODE_C]) p.buttons |= kZR;
        if (k[SDL_SCANCODE_RETURN]) p.buttons |= kPlus;
        if (k[SDL_SCANCODE_ESCAPE]) p.buttons |= kMinus;
    }
    std::lock_guard lk(g_pad_lock);
    g_pad = p;
}

void read_pad(PadState& p) {
    std::lock_guard lk(g_pad_lock);
    p.buttons |= g_pad.buttons;
    if (g_pad.lx) p.lx = g_pad.lx;
    if (g_pad.ly) p.ly = g_pad.ly;
    if (g_pad.rx) p.rx = g_pad.rx;
    if (g_pad.ry) p.ry = g_pad.ry;
    input_script(p);
}

// ---- audio: SDL3 stream, s16 stereo 48 kHz, fed from the queue of submitted buffers ----------------------------

namespace {
struct Pending {
    const uint8_t* data;
    size_t size, pos;
    void* ctx;
};
AudioDone g_done = nullptr;
SDL_AudioStream* g_stream = nullptr;
std::mutex g_audio;
std::deque<Pending> g_pending;

void SDLCALL audio_cb(void*, SDL_AudioStream* s, int additional, int) {
    uint8_t buf[4096];
    while (additional > 0) {
        int n = std::min<int>(additional, sizeof buf);
        int filled = 0;
        std::vector<void*> finished;
        {
            std::lock_guard lk(g_audio);
            while (filled < n && !g_pending.empty()) {
                Pending& p = g_pending.front();
                size_t take = std::min(size_t(n - filled), p.size - p.pos);
                std::memcpy(buf + filled, p.data + p.pos, take);
                filled += int(take);
                p.pos += take;
                if (p.pos == p.size) {
                    finished.push_back(p.ctx);
                    g_pending.pop_front();
                }
            }
        }
        if (filled < n) std::memset(buf + filled, 0, size_t(n - filled));  // underrun: silence
        SDL_PutAudioStreamData(s, buf, n);
        for (void* ctx : finished) g_done(ctx);
        additional -= n;
    }
}
}  // namespace

bool audio_open(AudioDone done) {
    g_done = done;
    // Headless test runs (and NX_MUTE=1) are silent: no device, the callers pace themselves with a timer.
    if (headless() || std::getenv("NX_MUTE")) return false;
    SDL_AudioSpec spec{SDL_AUDIO_S16LE, 2, 48000};
    g_stream = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, audio_cb, nullptr);
    if (!g_stream) return false;
    SDL_ResumeAudioStreamDevice(g_stream);
    return true;
}

bool audio_submit(const void* data, size_t bytes, void* ctx) {
    if (!g_stream) return false;
    std::lock_guard lk(g_audio);
    g_pending.push_back({static_cast<const uint8_t*>(data), bytes, 0, ctx});
    return true;
}

uint32_t audio_queued() {
    std::lock_guard lk(g_audio);
    return uint32_t(g_pending.size());
}

void audio_pause(bool paused) {
    if (!g_stream) return;
    if (paused)
        SDL_PauseAudioStreamDevice(g_stream);
    else
        SDL_ResumeAudioStreamDevice(g_stream);
}

// ---- Vulkan (the system loader: SDL's when there is a window, dlopen when there is none) ------------------------

void* vulkan_get_instance_proc_addr() {
    static void* gipa = [] {
        if (video_available()) {
            if (!SDL_Vulkan_LoadLibrary(nullptr)) {
                log_line(SDL_GetError());
                return static_cast<void*>(nullptr);
            }
            return reinterpret_cast<void*>(SDL_Vulkan_GetVkGetInstanceProcAddr());
        }
        void* loader = dlopen("libvulkan.so.1", RTLD_NOW | RTLD_LOCAL);
        return loader ? dlsym(loader, "vkGetInstanceProcAddr") : nullptr;
    }();
    return gipa;
}

// SDL picks the window-system extension for us; without a display, VK_EXT_headless_surface keeps a real surface (and
// therefore a present-capable queue) available to the renderer.
const char* vulkan_surface_extension() {
    if (!windowing_driver()) return "VK_EXT_headless_surface";
    const char* driver = SDL_GetCurrentVideoDriver();
    if (driver && std::strcmp(driver, "wayland") == 0) return "VK_KHR_wayland_surface";
    return "VK_KHR_xlib_surface";
}

int vulkan_create_surface(void* instance, void* native_window, uint64_t* surface, void* gipa) {
    *surface = 0;
    if (native_window) {
        int result = VK_ERROR_INITIALIZATION_FAILED;
        run_on_main([&] {
            VkSurfaceKHR s = VK_NULL_HANDLE;
            if (SDL_Vulkan_CreateSurface(static_cast<SDL_Window*>(native_window), static_cast<VkInstance>(instance),
                                         nullptr, &s))
                result = int(VK_SUCCESS);
            else
                log_line(SDL_GetError());
            *surface = reinterpret_cast<uint64_t>(s);
        });
        return result;
    }
    auto gipa_fn = reinterpret_cast<void* (*)(void*, const char*)>(gipa);
    auto create = reinterpret_cast<int (*)(void*, const void*, const void*, uint64_t*)>(
        gipa_fn(instance, "vkCreateHeadlessSurfaceEXT"));
    if (create == nullptr) return VK_ERROR_EXTENSION_NOT_PRESENT;
    // VkHeadlessSurfaceCreateInfoEXT{ sType=1000257000, pNext, flags } -- spelled out: the header only exposes it
    // with the matching VK_USE_PLATFORM_* define.
    struct {
        uint32_t sType;
        const void* pNext;
        uint32_t flags;
    } ci = {1000257000u, nullptr, 0u};
    uint64_t s = 0;
    int r = create(instance, &ci, nullptr, &s);
    *surface = s;
    return r;
}

// Write-watch (Windows MEM_WRITE_WATCH) is unavailable on Linux; disable it.
bool write_watch_enabled() { return false; }
bool write_watch_covers(uintptr_t, uint64_t) { return false; }
bool write_watch_chunk_blacklisted(uintptr_t, uint64_t) { return false; }
bool write_watch_track_range(uintptr_t, uint64_t, uint32_t) { return false; }
uint16_t write_watch_chunk_index_if_single(uintptr_t, uint64_t) { return 0xFFFFu; }
bool write_watch_chunk_fast_clean(uint16_t, uint32_t, uint32_t) { return false; }
bool write_watch_chunk_is_drained(uint16_t, uint32_t, uint32_t) { return true; }
bool write_watch_range_drained(uintptr_t, uint64_t, uint32_t, uint32_t) { return false; }
void write_watch_mark_chunk_dirty(uintptr_t, uint64_t, uint32_t) {}
uint32_t write_watch_chunk_count() { return 0; }
uint32_t write_watch_blacklisted_count() { return 0; }
uint64_t write_watch_syscalls_skipped() { return 0; }
void write_watch_drain_epoch(uint32_t, void (*)(uintptr_t, void*), void*) {}
bool write_watch_texture_clean(uintptr_t, uint64_t, uint32_t, uint64_t) { return false; }
void write_watch_tex_stats(uint32_t* c, uint64_t* h, uint64_t* d) { if (c) *c = 0; if (h) *h = 0; if (d) *d = 0; }
}  // namespace nx::plat

// ---- crash handler and entry ----------------------------------------------------------------------------------

namespace {

void crash_handler(int sig, siginfo_t* info, void* uc) {
    if ((sig == SIGSEGV || sig == SIGBUS) && nx::plat::write_watch_fault(info->si_addr)) return;  // write_watch.cpp
    const auto* context = static_cast<ucontext_t*>(uc);
    uint64_t pc = 0;
#if defined(__x86_64__)
    pc = uint64_t(context->uc_mcontext.gregs[REG_RIP]);
#elif defined(__aarch64__)
    pc = uint64_t(context->uc_mcontext.pc);
#endif
    Dl_info d{};
    dladdr(reinterpret_cast<void*>(pc), &d);
    nx::log("CRASH: signal %d at %s+%llx, data address %llx", sig, d.dli_fname ? d.dli_fname : "?",
            (unsigned long long)(pc - uint64_t(d.dli_fbase)), (unsigned long long)uint64_t(info->si_addr));
    nx::CPU& c = nx::current_cpu();
    nx::log("  guest lr %s  sp %llx", nx::describe(c.x[30]).c_str(), (unsigned long long)c.x[31]);
    for (int k = 0; k < 32; k += 4)
        nx::log("  x%-2d %016llx %016llx %016llx %016llx", k, (unsigned long long)c.x[k], (unsigned long long)c.x[k + 1],
                (unsigned long long)c.x[k + 2], (unsigned long long)c.x[k + 3]);
    nx::backtrace(c);
    signal(sig, SIG_DFL);
    raise(sig);
}

void game_thread() {
    try {
        nx::boot();
    } catch (const nx::LongJmp& j) {
        nx::fatal("longjmp to buffer %llx with no setjmp frame", (unsigned long long)j.buf);
    } catch (const std::exception& e) {
        nx::fatal("host exception: %s", e.what());
    }
}

}  // namespace

int main() {
    struct sigaction sa{};
    sa.sa_sigaction = crash_handler;
    sa.sa_flags = SA_SIGINFO | SA_ONSTACK;
    sigaction(SIGSEGV, &sa, nullptr);
    sigaction(SIGBUS, &sa, nullptr);
    sigaction(SIGILL, &sa, nullptr);
    sigaction(SIGFPE, &sa, nullptr);

    nx::plat::g_main_thread = std::this_thread::get_id();

    if (!SDL_Init(SDL_INIT_VIDEO | SDL_INIT_GAMEPAD | SDL_INIT_AUDIO)) {
        // No display (a container, a CI runner): render headless rather than refuse to boot, as NX_HEADLESS does.
        if (!nx::plat::headless()) {
            std::fprintf(stderr, "SDL_Init: %s\n", SDL_GetError());
            return 1;
        }
        std::fprintf(stderr, "SDL_Init: %s (continuing headless)\n", SDL_GetError());
    }
    nx::plat::g_video = SDL_WasInit(SDL_INIT_VIDEO) != 0;

    nx::plat::start_memory_guard();  // before anything can grow: a leak must never freeze the machine

    // The game on its own thread, with a big stack (recompiled calls nest deeply); the main thread keeps the SDL
    // event loop and creates the window.
    nx::plat::start_thread(
        [](void*) {
            game_thread();
            nx::plat::exit_process(0);
        },
        nullptr, 64ull << 20);

    using namespace nx::plat;
    for (;;) {
        if (nx::plat::g_video.load()) {
            SDL_Event e;
            while (SDL_PollEvent(&e)) {
                switch (e.type) {
                case SDL_EVENT_QUIT:
                    nx::log("platform: quit requested (window closed)");
                    exit_process(0);
                case SDL_EVENT_WINDOW_MINIMIZED:
                case SDL_EVENT_WINDOW_HIDDEN:
                    g_minimized = true;
                    break;
                case SDL_EVENT_WINDOW_RESTORED:
                case SDL_EVENT_WINDOW_SHOWN:
                    g_minimized = false;
                    break;
                case SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED:
                    g_pixel_w = uint32_t(e.window.data1), g_pixel_h = uint32_t(e.window.data2);
                    break;
                case SDL_EVENT_KEY_DOWN:
                    if (e.key.scancode == SDL_SCANCODE_F11 && g_window)
                        SDL_SetWindowFullscreen(g_window, !(SDL_GetWindowFlags(g_window) & SDL_WINDOW_FULLSCREEN));
                    break;
                default:
                    break;
                }
            }
        } else {
            std::this_thread::sleep_for(std::chrono::milliseconds(2));
        }
        std::deque<std::function<void()>> work;
        {
            std::lock_guard lk(g_main_lock);
            work.swap(g_main_work);
        }
        for (auto& fn : work) fn();
        sample_input();
        if (nx::plat::g_video.load()) SDL_Delay(2);
    }
}
