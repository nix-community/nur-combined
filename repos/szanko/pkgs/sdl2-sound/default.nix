# SDL2_sound 2.0.4; nixpkgs <= 25.05 only has 2.0.1, which ships no
# pkg-config or CMake files
{
  lib,
  stdenv,
  fetchurl,
  cmake,
  SDL2,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "SDL2_sound";
  version = "2.0.4";

  src = fetchurl {
    url = "https://github.com/icculus/SDL_sound/releases/download/v${finalAttrs.version}/SDL2_sound-${finalAttrs.version}.tar.gz";
    hash = "sha256-9z9nINui5nfAv3DQx2yjyW2GXQQCXkmosWFxFoWWGTE=";
  };

  nativeBuildInputs = [ cmake ];

  buildInputs = [ SDL2 ];

  cmakeFlags = [
    (lib.cmakeBool "SDLSOUND_BUILD_SHARED" true)
    (lib.cmakeBool "SDLSOUND_BUILD_STATIC" false)
    (lib.cmakeBool "SDLSOUND_BUILD_TEST" false)
  ];

  meta = {
    description = "SDL2 sound library";
    homepage = "https://github.com/icculus/SDL_sound";
    license = lib.licenses.zlib;
    maintainers =
      let
        m = lib.maintainers or { };
      in
      lib.optionals (m ? szanko) [ m.szanko ];
    platforms = lib.platforms.unix;
  };
})
