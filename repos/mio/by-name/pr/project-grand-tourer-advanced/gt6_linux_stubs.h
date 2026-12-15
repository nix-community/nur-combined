#pragma once
/*
 * Linux link stubs for symbols the runner always names but that are missing
 * without the firmware PRX lift / without the Windows-only sampler path.
 *
 * - g_ps3_samp_frame_fn / ps3_sampler_start: main.cpp always wires them;
 *   ps3recomp's ppu_loader.cpp only defines the sampler under a nested
 *   `_WIN32` block, so the POSIX empty stub never ships. Always include.
 * - libsre_*: stubs.cpp loads the lifted firmware module; without
 *   prx_src/libsre the tables would be undefined. Use `extern const` so the
 *   definitions keep external linkage (plain `const` in C++ is internal).
 *   Define GT6_LINUX_LIBSRE_STUBS before including when prx_src/libsre is
 *   absent; omit that define when the real exports are linked.
 */
#include <stdint.h>
#include <stddef.h>

#ifdef GT6_LINUX_LIBSRE_STUBS
#include "ps3recomp/runtime/prx/prx_loader.h"
#endif

extern "C" {
unsigned (*g_ps3_samp_frame_fn)(void) = nullptr;
#ifdef GT6_LINUX_LIBSRE_STUBS
extern const prx_func_entry libsre_function_table[1] = {{0, nullptr, nullptr}};
extern const uint64_t libsre_function_table_count = 0;
extern const prx_export libsre_exports[1] = {{0, 0}};
extern const uint32_t libsre_export_count = 0;
#endif
}

inline void ps3_sampler_start(void) {}
