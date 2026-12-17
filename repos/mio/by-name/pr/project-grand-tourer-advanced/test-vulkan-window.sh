#!/usr/bin/env bash
# Run with a Wayland compositor and Vulkan available, passing the built launcher.
# A C compiler and Vulkan headers must be on the build environment's search path.
set -euo pipefail
launcher=$(realpath "${1:?Pass the built bin/GT6Recomp launcher}")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"${CC:-cc}" -shared -fPIC -x c - -ldl -o "$work/surface-formats.so" <<'C'
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <vulkan/vulkan.h>

static PFN_vkGetInstanceProcAddr real_get_proc;
static PFN_vkGetPhysicalDeviceSurfaceFormatsKHR real_get_formats;

static VKAPI_ATTR VkResult VKAPI_CALL get_formats(
    VkPhysicalDevice device, VkSurfaceKHR surface, uint32_t *count,
    VkSurfaceFormatKHR *formats)
{
    static int retry_started;

    if (!formats) {
        VkResult result = real_get_formats(device, surface, count, NULL);
        if (result == VK_SUCCESS) {
            if (retry_started)
                fputs("test: queried the surface format count again\n", stderr);
            else
                *count += 65;
        }
        return result;
    }

    if (!retry_started) {
        if (*count > 64) {
            retry_started = 1;
            fputs("test: forcing VK_INCOMPLETE with allocation above 64 formats\n", stderr);
        }
        return VK_INCOMPLETE;
    }
    return real_get_formats(device, surface, count, formats);
}

static VKAPI_ATTR PFN_vkVoidFunction VKAPI_CALL get_proc(
    VkInstance instance, const char *name)
{
    PFN_vkVoidFunction proc = real_get_proc(instance, name);
    if (proc && strcmp(name, "vkGetPhysicalDeviceSurfaceFormatsKHR") == 0) {
        real_get_formats = (PFN_vkGetPhysicalDeviceSurfaceFormatsKHR)proc;
        return (PFN_vkVoidFunction)get_formats;
    }
    return proc;
}

void *dlsym(void *handle, const char *name)
{
    void *(*real_dlsym)(void *, const char *) = dlvsym(RTLD_NEXT, "dlsym", "GLIBC_2.2.5");
    void *symbol = real_dlsym(handle, name);
    if (symbol && strcmp(name, "vkGetInstanceProcAddr") == 0) {
        real_get_proc = (PFN_vkGetInstanceProcAddr)symbol;
        return get_proc;
    }
    return symbol;
}
C

status=0
timeout --kill-after=5s 15s env SDL_VIDEODRIVER=wayland \
    XDG_DATA_HOME="$work/data" PS3RECOMP_VK_WINDOW=1 \
    PS3_HDD0_ROOT="$work/data/project-grand-tourer-advanced/hdd0" \
    PS3_HDD1_ROOT="$work/data/project-grand-tourer-advanced/hdd1" \
    PS3_DEV_FLASH="$work/data/project-grand-tourer-advanced/dev_flash" \
    LD_PRELOAD="$work/surface-formats.so" "$launcher" >"$work/boot.log" 2>&1 || status=$?

# GNU timeout returns 137 if it has to kill a runner that ignored TERM.
if [[ $status != 0 && $status != 124 && $status != 137 ]] ||
   ! grep -q '^test: forcing VK_INCOMPLETE' "$work/boot.log" ||
   ! grep -q '^test: queried the surface format count again' "$work/boot.log" ||
   ! grep -q '^\[RSX vulkan\] window swapchain ' "$work/boot.log"; then
    grep -E 'test:|\[RSX vulkan\]' "$work/boot.log" >&2 || true
    exit 1
fi
grep -E 'test:|^\[RSX vulkan\] window swapchain ' "$work/boot.log"
