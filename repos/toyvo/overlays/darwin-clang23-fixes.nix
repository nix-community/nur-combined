# Stopgaps for build failures on Darwin with the current nixpkgs
# (clang 23 / LLVM 23), which turned -Wincompatible-pointer-types from a
# warning into an error and whose lldb cannot codesign in the sandbox.
# Drop each fix as nixpkgs/upstream patch the packages properly.
#
# 1. gfxstream 0.1.2 (via rutabaga_gfx -> libkrun -> podman):
#    host/gl/glestranslator/EGL/MacNative.m declares
#      IOSurfaceRef* surface = (IOSurfaceRef*)iosurface;
#    but IOSurfaceRef is already a pointer type, so every use passes an
#    IOSurfaceRef* where an IOSurfaceRef is expected. Drop the spurious
#    extra pointer level.
#
# 2. zig (all packaged versions, via herdr for 0.16): the generated
#    stage-2 C code (zig2.c) passes uintptr_t* (unsigned long*) to
#    helpers such as zig_addo_u64 taking uint64_t* (unsigned long long*)
#    in stage1/zig.h. On Darwin those are distinct types of the same
#    size/representation, so this was a harmless warning until clang 23.
#    Downgrade the diagnostic back to a warning for zig's own build.
#
# 3. lldb 23: tools/{driver,lldb-server,lldb-rpc}/CMakeLists.txt default
#    LLVM_CODESIGNING_IDENTITY to "-"/lldb_codesign on Apple platforms,
#    which makes the build run `xcrun codesign` post-link. The sandbox
#    has no codesign tool ("tool 'codesign' not found"). Empty the
#    default identities so llvm_codesign() returns early; ld64 already
#    ad-hoc signs the binaries it creates on arm64.
# TODO: drop once nixpkgs patches lldb for sandbox codesigning.
final: prev:
let
  inherit (prev) stdenv;
in
prev.lib.optionalAttrs stdenv.hostPlatform.isDarwin {
  gfxstream = prev.gfxstream.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace host/gl/glestranslator/EGL/MacNative.m \
        --replace-fail "IOSurfaceRef* surface = (IOSurfaceRef*)iosurface;" \
                       "IOSurfaceRef surface = (IOSurfaceRef)iosurface;"
    '';
  });

  zig = prev.zig.overrideAttrs (old: {
    NIX_CFLAGS_COMPILE = (old.NIX_CFLAGS_COMPILE or "") + " -Wno-error=incompatible-pointer-types";
  });
  zig_0_15 = prev.zig_0_15.overrideAttrs (old: {
    NIX_CFLAGS_COMPILE = (old.NIX_CFLAGS_COMPILE or "") + " -Wno-error=incompatible-pointer-types";
  });
  zig_0_16 = prev.zig_0_16.overrideAttrs (old: {
    NIX_CFLAGS_COMPILE = (old.NIX_CFLAGS_COMPILE or "") + " -Wno-error=incompatible-pointer-types";
  });
  zig_0_17 = prev.zig_0_17.overrideAttrs (old: {
    NIX_CFLAGS_COMPILE = (old.NIX_CFLAGS_COMPILE or "") + " -Wno-error=incompatible-pointer-types";
  });

  lldb = prev.lldb.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace tools/driver/CMakeLists.txt \
        --replace-fail 'set(LLVM_CODESIGNING_IDENTITY "-")' 'set(LLVM_CODESIGNING_IDENTITY "")'
      substituteInPlace tools/lldb-rpc/CMakeLists.txt \
        --replace-fail 'set(LLVM_CODESIGNING_IDENTITY -)' 'set(LLVM_CODESIGNING_IDENTITY "")'
      substituteInPlace tools/lldb-server/CMakeLists.txt \
        --replace-fail 'set(LLVM_CODESIGNING_IDENTITY lldb_codesign)' 'set(LLVM_CODESIGNING_IDENTITY "")'
    '';
  });
}
