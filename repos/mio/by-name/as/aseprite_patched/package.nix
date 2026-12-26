{
  aseprite,
  skia-aseprite,
}:

let
  # Clang 23 removed the internal `__builtin_ia32_vcvtph2ps256` builtin in favor
  # of `_mm256_cvtph_ps` (implemented via `__builtin_convertvector` in
  # `f16cintrin.h`), breaking `skcms_TransformHsw.cc` in `skia-aseprite`.
  skia-aseprite' = skia-aseprite.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./skcms-f16c-clang23.patch
    ];
  });
in
aseprite.override {
  skia-aseprite = skia-aseprite';
}
