#include <FidelityFX/host/ffx_types.h>
#include <FidelityFX/host/ffx_interface.h>
#include "ffx_shader_blobs.h"

extern "C" {

FfxErrorCode ffxGetPermutationBlobByIndex(FfxEffect effectId,
    FfxPass passId,
    FfxBindStage bindStage,
    uint32_t permutationOptions,
    FfxShaderBlob* outBlob) {
    (void)effectId; (void)passId; (void)bindStage; (void)permutationOptions; (void)outBlob;
    return FFX_ERROR_INVALID_POINTER;
}

FfxErrorCode ffxIsWave64(FfxEffect effectId, uint32_t permutationOptions, bool& isWave64) {
    (void)effectId; (void)permutationOptions;
    isWave64 = false;
    return FFX_OK;
}

} // extern "C"
