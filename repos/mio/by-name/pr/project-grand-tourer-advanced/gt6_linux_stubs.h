#pragma once
#include <stdint.h>
#include <stddef.h>
#include "ps3recomp/runtime/prx/prx_loader.h"

extern "C" {
int g_spu_fix_count = 0;
volatile long long g_spu_fix_lanes[9] = {0};
volatile uintptr_t g_spu_fix_ring[4096] = {0};
unsigned g_spu_fix_ring_n = 0;
int g_spu_fix_vec = 0;
int g_spu_intsw = 0;

unsigned (*g_ps3_samp_frame_fn)(void) = nullptr;

extern const prx_func_entry libsre_function_table[1];
extern const uint64_t libsre_function_table_count;
extern const prx_export libsre_exports[1];
extern const uint32_t libsre_export_count;
}

extern "C" {
extern const prx_func_entry libsre_function_table[1] = { {0, nullptr, nullptr} };
extern const uint64_t libsre_function_table_count = 0;
extern const prx_export libsre_exports[1] = { {0, 0} };
extern const uint32_t libsre_export_count = 0;
}

inline void ps3_sampler_start(void) {}