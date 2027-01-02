"""Move the v5.5.2 guest address space onto macOS 27's free host window and place guest ranges in free gaps."""

from pathlib import Path
import sys


def replace_once(text, old, new, label):
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"{label}: expected one anchor, found {count}")
    return text.replace(old, new, 1)


root = Path(sys.argv[1])


def patch(rel, edits):
    path = root / rel
    text = path.read_text()
    for label, old, new in edits:
        text = replace_once(text, old, new, f"{rel}: {label}")
    path.write_text(text)


patch(
    "runtime/include/nx/cpu.h",
    [
        (
            "NX_BASE comment",
            """// Where the modules are mapped. macOS on Apple silicon keeps 0x10_0000_0000..0x6F_FFFF_FFFF for itself (fixed
// mappings there fail) and puts the dyld shared cache at 0x1_8000_0000..0x3_0000_0000, so the guest address space
// moves to 0x3_0000_0000..0xF_FFFF_FFFF there, still inside Horizon's 39 bits. Generated code adds each module's
// offset to this.
#ifndef NX_BASE
#if defined(__APPLE__)
#define NX_BASE 0x0000000300000000ull
#else
#define NX_BASE 0x0000004000000000ull
#endif
#endif
""",
            """// Where the modules are mapped. On macOS the system owns most of the 39-bit window: the dyld shared cache and
// its shared pmap/guard mappings cover 0x0..0x70_0000_0000, and macOS 27 puts a random 24 GiB cage inside the
// remaining 0x70_0000_0000..0x80_0000_0000 window. That cage only starts at 0x71_8000_0000 or above, so the
// stable base of the free window is 0x70_0000_0000. Generated code adds each module's offset to this; the
// other guest ranges are reserved dynamically around this base in memory.cpp.
#ifndef NX_BASE
#if defined(__APPLE__)
#define NX_BASE 0x0000007000000000ull
#else
#define NX_BASE 0x0000004000000000ull
#endif
#endif
""",
        )
    ],
)

patch(
    "runtime/include/nx/runtime.h",
    [
        (
            "macOS alias size",
            """// macOS: only 0x3_0000_0000..0xF_FFFF_FFFF is free below 0x70_0000_0000 (see NX_BASE).
constexpr uint64_t kHeapBase = 0x400000000ull;
constexpr uint64_t kAliasBase = 0x600000000ull;
constexpr uint64_t kAliasSize = 0x400000000ull;""",
            """// macOS: memory.cpp places the heap/alias/stack/kernel ranges in free host gaps above the modules (see NX_BASE).
// The alias range is 8 GiB: the free gaps around macOS 27's randomized 24 GiB cage can be smaller than 16 GiB.
constexpr uint64_t kHeapBase = 0x400000000ull;
constexpr uint64_t kAliasBase = 0x600000000ull;
constexpr uint64_t kAliasSize = 0x200000000ull;""",
        )
    ],
)

patch(
    "runtime/src/kernel.h",
    [
        (
            "heap and kernel base declarations",
            """// PATCH-ALIAS-FALLBACK: likewise for the stack range (the guest picks thread stacks there).
extern uint64_t g_stack_base;
""",
            """// PATCH-ALIAS-FALLBACK: likewise for the stack range (the guest picks thread stacks there).
extern uint64_t g_stack_base;
// Heap base (dynamic on macOS, fixed on other platforms).
extern uint64_t g_heap_base;
#if defined(__APPLE__)
// The process heap and kernel ranges are placed dynamically on hosts with a crowded address space (macOS 27).
extern uint64_t g_kernel_base;
#endif
""",
        )
    ],
)

patch(
    "runtime/src/memory.cpp",
    [
        (
            "mach includes",
            """#include <map>
#include <mutex>

#include <nx/runtime.h>
""",
            """#include <map>
#include <mutex>

#if defined(__APPLE__)
#include <mach/mach.h>
#include <mach/mach_vm.h>
#endif

#include <nx/runtime.h>
""",
        ),
        (
            "base globals",
            """uint64_t g_alias_base = kAliasBase;
uint64_t g_stack_base = kStackBase;
""",
            """uint64_t g_alias_base = kAliasBase;
uint64_t g_stack_base = kStackBase;
uint64_t g_heap_base = kHeapBase;
#if defined(__APPLE__)
uint64_t g_kernel_base = kKernelBase;
#endif
""",
        ),
        (
            "gap allocator",
            """void reserve(uint64_t addr, uint64_t size, const char* what) {
    if (!plat::reserve(addr, size))
        fatal("cannot reserve %s at %llx (+%llx): the range is in use", what, (unsigned long long)addr,
              (unsigned long long)size);
}
""",
            """void reserve(uint64_t addr, uint64_t size, const char* what) {
    if (!plat::reserve(addr, size))
        fatal("cannot reserve %s at %llx (+%llx): the range is in use", what, (unsigned long long)addr,
              (unsigned long long)size);
}

#if defined(__APPLE__)
// macOS 27 maps the dyld shared cache and a 384 GiB guard over 0x0..0x70_0000_0000, and a per-process random
// 24 GiB cage inside 0x70_0000_0000..0x80_0000_0000. Fixed guest bases below the modules therefore collide.
// The modules stay at NX_BASE (the stable bottom of the top window); every other range is placed in a gap the
// kernel reports free above the modules.
uint64_t reserve_gap(uint64_t size, uint64_t align, const char* what) {
    const uint64_t lo = kModuleBase + 0x20000000ull;
    const uint64_t hi = kAddressSpaceBase + kAddressSpaceSize;
    uint64_t cursor = lo;
    while (cursor + size <= hi) {
        mach_vm_address_t region = cursor;
        mach_vm_size_t region_size = 0;
        vm_region_basic_info_data_64_t info{};
        mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
        mach_port_t object = MACH_PORT_NULL;
        const kern_return_t kr = mach_vm_region(mach_task_self(), &region, &region_size, VM_REGION_BASIC_INFO_64,
                                                reinterpret_cast<vm_region_info_t>(&info), &count, &object);
        const uint64_t gap_end = kr == KERN_SUCCESS ? uint64_t(region) : hi;
        const uint64_t base = (cursor + align - 1) & ~(align - 1);
        if (base + size <= gap_end && base + size > base && plat::reserve(base, size)) {
            log("memory: %s range at %llx (+%llx)", what, (unsigned long long)base, (unsigned long long)size);
            return base;
        }
        if (kr != KERN_SUCCESS) break;
        // Skip the mapping (and any gap too small for this range).
        uint64_t next = uint64_t(region) + uint64_t(region_size);
        if (next <= cursor) break;
        cursor = next;
    }
    return 0;
}
#endif
""",
        ),
        (
            "memory_init layout",
            """void memory_init() {
    reserve(kModuleBase, 0x20000000, "modules");
    reserve(kHeapBase, kHeapMax, "heap");
    if (!reserve_alias())
        fatal("cannot reserve the alias range at any candidate base (%llx first, %llx bytes)",
              (unsigned long long)kAliasBase, (unsigned long long)kAliasSize);
    g_stack_base = reserve_shifted(kStackBase, kStackSize, "stack");
    if (!g_stack_base) fatal("cannot reserve the stack range at any candidate base");
#if defined(_WIN32)
    // Only the kernel allocator creates pointers into this reservation. Lower
    // fallback bases remain above the modules and below the original upper
    // bound used by legacy pointer validation. Never overwrite an occupied map.
    g_kernel_base = kernel_region::choose(kKernelBase,kKernelSize,kModuleBase+0x20000000,
        kKernelBase+kKernelSize,{{{kModuleBase,0x20000000},{kHeapBase,kHeapMax},
                                 {g_alias_base,kAliasSize},{g_stack_base,kStackSize}}},
        [](uint64_t base,uint64_t size){return plat::reserve(base,size);});
    if(!g_kernel_base)fatal("cannot reserve kernel at any safe candidate base (%llx first, %llx bytes)",
        (unsigned long long)kKernelBase,(unsigned long long)kKernelSize);
    if(g_kernel_base!=kKernelBase)log("memory: kernel range moved to %llx (+%llx): preferred %llx unavailable",
        (unsigned long long)g_kernel_base,(unsigned long long)kKernelSize,(unsigned long long)kKernelBase);
    g_kernel_next=g_kernel_base;
#else
    reserve(kKernelBase, kKernelSize, "kernel");
#endif
""",
            """void memory_init() {
    reserve(kModuleBase, 0x20000000, "modules");
#if defined(__APPLE__)
    // Request the largest range first, so the later smaller ranges still find a free gap.
    g_alias_base = reserve_gap(kAliasSize, 0x10000, "alias");
    if (!g_alias_base) fatal("cannot reserve the alias range in any free host gap (%llx bytes)",
                             (unsigned long long)kAliasSize);
    g_heap_base = reserve_gap(kHeapMax, 0x10000, "heap");
    if (!g_heap_base) fatal("cannot reserve the heap range in any free host gap (%llx bytes)",
                            (unsigned long long)kHeapMax);
    g_stack_base = reserve_gap(kStackSize, 0x10000, "stack");
    if (!g_stack_base) fatal("cannot reserve the stack range in any free host gap (%llx bytes)",
                             (unsigned long long)kStackSize);
    g_kernel_base = reserve_gap(kKernelSize, 0x10000, "kernel");
    if (!g_kernel_base) fatal("cannot reserve the kernel range in any free host gap (%llx bytes)",
                              (unsigned long long)kKernelSize);
    g_kernel_next = g_kernel_base;
#else
    g_heap_base = kHeapBase;
    reserve(kHeapBase, kHeapMax, "heap");
    if (!reserve_alias())
        fatal("cannot reserve the alias range at any candidate base (%llx first, %llx bytes)",
              (unsigned long long)kAliasBase, (unsigned long long)kAliasSize);
    g_stack_base = reserve_shifted(kStackBase, kStackSize, "stack");
    if (!g_stack_base) fatal("cannot reserve the stack range at any candidate base");
#if defined(_WIN32)
    g_kernel_base = kernel_region::choose(kKernelBase,kKernelSize,kModuleBase+0x20000000,
        kKernelBase+kKernelSize,{{{kModuleBase,0x20000000},{kHeapBase,kHeapMax},
                                 {g_alias_base,kAliasSize},{g_stack_base,kStackSize}}},
        [](uint64_t base,uint64_t size){return plat::reserve(base,size);});
    if(!g_kernel_base)fatal("cannot reserve kernel at any safe candidate base (%llx first, %llx bytes)",
        (unsigned long long)kKernelBase,(unsigned long long)kKernelSize);
    if(g_kernel_base!=kKernelBase)log("memory: kernel range moved to %llx (+%llx): preferred %llx unavailable",
        (unsigned long long)g_kernel_base,(unsigned long long)kKernelSize,(unsigned long long)kKernelBase);
    g_kernel_next=g_kernel_base;
#else
    reserve(kKernelBase, kKernelSize, "kernel");
#endif
#endif
""",
        ),
        (
            "guest memory map",
            """    // Only the alias and stack regions are free for the guest to pick addresses in (nn::os maps shared memory,
    // transfer memory and thread stacks at random free addresses); everything else is reported inaccessible.
    uint64_t end = kAddressSpaceBase + kAddressSpaceSize;
    vm_set(kAddressSpaceBase, g_alias_base - kAddressSpaceBase, kMemInaccessible, 0);
    if (g_alias_base + kAliasSize < g_stack_base)  // Android/fallback: the alias sits below the modules
        vm_set(g_alias_base + kAliasSize, g_stack_base - (g_alias_base + kAliasSize), kMemInaccessible, 0);
    vm_set(g_stack_base + kStackSize, end - (g_stack_base + kStackSize), kMemInaccessible, 0);
""",
            """    // Only the alias and stack regions are free for the guest to pick addresses in (nn::os maps shared memory,
    // transfer memory and thread stacks at random free addresses); everything else is reported inaccessible.
    // Mark the whole space first, then carve out the two free ranges, so their order on the host does not matter.
    uint64_t end = kAddressSpaceBase + kAddressSpaceSize;
    vm_set(kAddressSpaceBase, end - kAddressSpaceBase, kMemInaccessible, 0);
    vm_set(g_alias_base, kAliasSize, kMemFree, 0);
    vm_set(g_stack_base, kStackSize, kMemFree, 0);
""",
        ),
    ],
)

patch(
    "runtime/src/kernel.cpp",
    [
        (
            "SetHeapSize base",
            """            if (size > g_heap_size) commit(kHeapBase + g_heap_size, size - g_heap_size);
            vm_set(kHeapBase, kHeapMax, kMemInaccessible, 0);
            if (size) vm_set(kHeapBase, size, kMemHeap, 3);
            g_heap_size = size;
            c.x[1] = kHeapBase;""",
            """            if (size > g_heap_size) commit(g_heap_base + g_heap_size, size - g_heap_size);
            vm_set(g_heap_base, kHeapMax, kMemInaccessible, 0);
            if (size) vm_set(g_heap_base, size, kMemHeap, 3);
            g_heap_size = size;
            c.x[1] = g_heap_base;""",
        ),
        (
            "UnmapPhysicalMemory alias base",
            """            vm_set(c.x[0], c.x[1], c.x[0] - kAliasBase < kAliasSize ? kMemFree : kMemInaccessible, 0);""",
            """            vm_set(c.x[0], c.x[1], c.x[0] - g_alias_base < kAliasSize ? kMemFree : kMemInaccessible, 0);""",
        ),
    ],
)

patch(
    "runtime/src/hle_os.cpp",
    [
        (
            "heap base",
            """    uint64_t base = kHeapBase;""",
            """    uint64_t base = g_heap_base;""",
        )
    ],
)

patch(
    "runtime/src/svc_process.cpp",
    [
        (
            "GetInfo heap base",
            """        case 4: return kHeapBase;""",
            """        case 4: return g_heap_base;""",
        )
    ],
)

patch(
    "runtime/src/hle_audio.cpp",
    [
        (
            "pointer range",
            """    auto valid = [](uint64_t p) { return p >= kModuleBase && p < kKernelBase + kKernelSize && (p & 7) == 0; };""",
            """#if defined(__APPLE__)
    auto valid = [](uint64_t p) { return p >= kModuleBase && p < kAddressSpaceBase + kAddressSpaceSize && (p & 7) == 0; };
#else
    auto valid = [](uint64_t p) { return p >= kModuleBase && p < kKernelBase + kKernelSize && (p & 7) == 0; };
#endif""",
        )
    ],
)
