_:
# Makes nixpkgs' Abseil and protobuf build for mingw, as static libraries. As DLLs, Abseil's
# test helpers make out refer to gtest, and libprotoc's import library is empty
# (https://github.com/protocolbuffers/protobuf/issues/32399). Remove once both are fixed in
# nixpkgs.
final: prev:
let
  inherit (prev) lib;
  inherit (prev.stdenv.hostPlatform) isMinGW;
in
{
  abseil-cpp =
    if isMinGW then
      prev.abseil-cpp.overrideAttrs (old: {
        cmakeFlags = old.cmakeFlags ++ [ (lib.cmakeBool "BUILD_SHARED_LIBS" false) ];

        # Abseil uses pthreads on mingw, and its dependents have to link them too. Remove once
        # https://github.com/NixOS/nixpkgs/issues/338152 is fixed.
        propagatedBuildInputs = old.propagatedBuildInputs or [ ] ++ [ final.windows.pthreads ];

        # Windows has no O_NONBLOCK. Remove with the first Abseil release that has
        # https://github.com/abseil/abseil-cpp/commit/ddbdebc6c8fd305597fe03a0fc00411cf09801b0,
        # which 20260817.0 doesn't.
        env = old.env or { } // {
          NIX_CFLAGS_COMPILE = "${old.env.NIX_CFLAGS_COMPILE or ""} -DO_NONBLOCK=0";
        };
      })
    else
      prev.abseil-cpp;

  protobuf = if isMinGW then prev.protobuf.override { enableShared = false; } else prev.protobuf;
}
