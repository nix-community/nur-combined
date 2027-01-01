#ifndef _WIN32
/* ---- Stubs for Windows-only helpers added in the 2026-12-18 upstream ---- */
/* (mouse injection, upscaler bridge, SHDS scanner). Inert on Linux. */
#ifndef GT6_POSIX_STUBS_20261218
#define GT6_POSIX_STUBS_20261218
typedef struct { long x; long y; } POINT;
typedef struct { long left, top, right, bottom; } RECT;
typedef void* HCURSOR;
#ifndef CP_UTF8
#define CP_UTF8 65001
#endif
#ifndef GCLP_HCURSOR
#define GCLP_HCURSOR (-12)
#endif
#ifndef SM_SWAPBUTTON
#define SM_SWAPBUTTON 23
#endif
#ifndef VK_LBUTTON
#define VK_LBUTTON 0x01
#endif
#ifndef VK_RBUTTON
#define VK_RBUTTON 0x02
#endif
#ifndef FILE_SHARE_READ
#define FILE_SHARE_READ 0x00000001
#endif
#ifndef FILE_SHARE_WRITE
#define FILE_SHARE_WRITE 0x00000002
#endif
#ifndef GENERIC_READ
#define GENERIC_READ 0x80000000u
#endif
#ifndef OPEN_EXISTING
#define OPEN_EXISTING 3
#endif
#ifndef FILE_FLAG_SEQUENTIAL_SCAN
#define FILE_FLAG_SEQUENTIAL_SCAN 0x08000000
#endif
#ifndef FILE_MAP_READ
#define FILE_MAP_READ 0x0004
#endif
#ifndef INVALID_FILE_ATTRIBUTES
#define INVALID_FILE_ATTRIBUTES 0xFFFFFFFFu
#endif
#ifndef MAKEINTRESOURCEW
#define MAKEINTRESOURCEW(i) ((LPWSTR)((ULONG_PTR)(i)))
#endif
static inline HCURSOR CreateCursor(HINSTANCE h, int xh, int yh, int w, int hh, const void* a, const void* x) { (void)h;(void)xh;(void)yh;(void)w;(void)hh;(void)a;(void)x; return NULL; }
static inline HCURSOR LoadCursorW(HINSTANCE h, LPCWSTR n) { (void)h;(void)n; return NULL; }
static inline ULONG_PTR SetClassLongPtrW(HWND hwnd, int idx, LONG_PTR v) { (void)hwnd;(void)idx;(void)v; return 0; }
static inline BOOL GetCursorPos(POINT* pt) { (void)pt; return FALSE; }
static inline HWND WindowFromPoint(POINT pt) { (void)pt; return NULL; }
static inline HANDLE CreateFileMappingW(HANDLE hf, void* sa, DWORD prot, DWORD hi, DWORD lo, LPCWSTR name) { (void)hf;(void)sa;(void)prot;(void)hi;(void)lo;(void)name; return NULL; }
static inline LPVOID MapViewOfFile(HANDLE h, DWORD acc, DWORD oh, DWORD ol, SIZE_T b) { (void)h;(void)acc;(void)oh;(void)ol;(void)b; return NULL; }
static inline BOOL UnmapViewOfFile(LPCVOID base) { (void)base; return TRUE; }
static inline BOOL GetFileSizeEx(HANDLE h, LARGE_INTEGER* sz) { (void)h; if (sz) sz->QuadPart = 0; return FALSE; }
static inline DWORD GetFileAttributesW(LPCWSTR path) { (void)path; return INVALID_FILE_ATTRIBUTES; }
static inline DWORD GetEnvironmentVariableW(LPCWSTR n, LPWSTR b, DWORD c) { (void)n;(void)b;(void)c; return 0; }
static inline BOOL FreeLibrary(HMODULE m) { (void)m; return TRUE; }
static inline HMODULE LoadLibraryW(LPCWSTR p) { (void)p; return NULL; }
#ifdef __cplusplus
extern "C" inline void gt6_menu_apply_boot_video_settings(void) { }
#else
static inline void gt6_menu_apply_boot_video_settings(void) { }
#endif
static inline BOOL SetCursorPos(int x, int y) { (void)x;(void)y; return FALSE; }
static inline BOOL ScreenToClient(HWND hwnd, POINT* pt) { (void)hwnd;(void)pt; return FALSE; }
static inline BOOL GetClientRect(HWND hwnd, RECT* r) { (void)hwnd;(void)r; return FALSE; }
static inline int GetSystemMetrics(int idx) { (void)idx; return 0; }
static inline int MultiByteToWideChar(unsigned int cp, DWORD flags, const char* src, int cb, LPWSTR dst, int cch) { (void)cp;(void)flags;(void)src;(void)cb;(void)dst;(void)cch; return 0; }
static inline HANDLE CreateFileW(LPCWSTR name, DWORD access, DWORD share, void* sa, DWORD disp, DWORD flags, HANDLE tmpl) { (void)name;(void)access;(void)share;(void)sa;(void)disp;(void)flags;(void)tmpl; return NULL; }
#endif /* GT6_POSIX_STUBS_20261218 */
#endif /* !_WIN32 */

#ifndef _WIN32
/* ---- Stubs for POSIX compatibility of the 2026-12-23 upstream ---- */
#ifndef GT6_POSIX_STUBS_20261223
#define GT6_POSIX_STUBS_20261223
#ifndef PS3RECOMP_MSVC_COMPAT_H
static inline int fopen_s(FILE** fp, const char* path, const char* mode)
{
    if (!fp) return -1;
    *fp = fopen(path, mode);
    return *fp ? 0 : -1;
}
#endif
#ifndef CpuSetInformation
typedef enum { CpuSetInformation = 0 } GT6_CPU_SET_INFORMATION_TYPE;
#endif
typedef struct {
    DWORD Size;
    DWORD Type;
    struct {
        DWORD Id;
        WORD Group;
        BYTE LogicalProcessorIndex;
        BYTE CoreIndex;
        BYTE LastLevelCacheIndex;
        BYTE NumaNodeIndex;
        BYTE EfficiencyClass;
        union { BYTE AllFlags; struct { BYTE Parked:1; BYTE Allocated:1; BYTE AllocatedToTargetProcess:1; BYTE RealTime:1; BYTE ReservedFlags:4; }; };
        DWORD Reserved;
        DWORD64 AllocationTag;
    } CpuSet;
} SYSTEM_CPU_SET_INFORMATION;
typedef SYSTEM_CPU_SET_INFORMATION* PSYSTEM_CPU_SET_INFORMATION;
#ifndef RelationProcessorCore
typedef enum { RelationProcessorCore = 0 } GT6_LOGICAL_PROCESSOR_RELATIONSHIP;
#endif
typedef struct {
    WORD GroupCount;
    struct { DWORD_PTR Mask; WORD Group; WORD Reserved[3]; } GroupMask[64];
} GT6_PROCESSOR_INFO;
typedef struct {
    DWORD Size;
    DWORD Relationship;
    union {
        GT6_PROCESSOR_INFO Processor;
    };
} SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX;
typedef SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX* PSYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX;
static inline BOOL GetProcessGroupAffinity(HANDLE process, USHORT* count, USHORT* groups)
{ (void)process; (void)count; (void)groups; return FALSE; }
static inline BOOL GetProcessAffinityMask(HANDLE process, DWORD_PTR* mask, DWORD_PTR* system)
{ (void)process; (void)mask; (void)system; return FALSE; }
static inline BOOL GetProcessDefaultCpuSets(HANDLE process, ULONG* ids, ULONG count, ULONG* needed)
{ (void)process; (void)ids; (void)count; (void)needed; return FALSE; }
static inline BOOL GetSystemCpuSetInformation(PSYSTEM_CPU_SET_INFORMATION info, ULONG size, ULONG* returned, HANDLE process, ULONG flags)
{ (void)info; (void)size; (void)returned; (void)process; (void)flags; return FALSE; }
static inline BOOL GetLogicalProcessorInformationEx(int relationship, PSYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX info, DWORD* size)
{ (void)relationship; (void)info; (void)size; return FALSE; }
static inline BOOL GetSystemTimes(FILETIME* idle, FILETIME* kernel, FILETIME* user)
{ (void)idle; (void)kernel; (void)user; return FALSE; }
#ifndef GT6_POSIX_STUBS_ARM64_INTRINSICS
#define GT6_POSIX_STUBS_ARM64_INTRINSICS
#if !defined(__x86_64__) && !defined(__i386__) && !defined(__amd64__)
#include <time.h>
static inline unsigned long long __rdtsc(void)
{
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (unsigned long long)ts.tv_sec * 1000000000ull + (unsigned long long)ts.tv_nsec;
}
static inline unsigned _mm_getcsr(void) { return 0; }
#endif
#endif /* GT6_POSIX_STUBS_ARM64_INTRINSICS */

#endif /* GT6_POSIX_STUBS_20261223 */
#endif /* !_WIN32 */
