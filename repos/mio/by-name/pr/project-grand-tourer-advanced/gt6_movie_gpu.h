#pragma once
/* Linux stub for the Windows/D3D11 movie converter. The movie-post path
 * always falls back to the original SPU conversion on non-Windows. */
#include <cstdint>

namespace gt6_movie_gpu {
struct Converter {
    static bool supports(uint32_t, uint32_t, uint32_t, uint32_t) { return false; }
    bool convert(const void*, void*, uint32_t, uint32_t) { return false; }
};
}