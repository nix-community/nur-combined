{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  meson,
  ninja,
  pkg-config,
  cmake,
  ruby,
  bison,
  python3,
  xxd,
  SDL2,
  SDL2_image,
  SDL2_ttf,
  SDL2_sound,
  openal,
  physfs,
  freetype,
  libogg,
  libvorbis,
  libtheora,
  pixman,
  zlib,
  libffi,
  libyaml,
  openssl,
  libiconv,
  libGL,
  libuchardet,
  fluidsynth,
  fmt,
  runtimeShell,
  soundfont-fluid,
  # General MIDI soundfont used by mkxp-z-run for games with MIDI music
  soundfont ? "${soundfont-fluid}/share/soundfonts/FluidR3_GM2-2.sf2",
}:

let
  # SDL2_sound before 2.0.4 (nixpkgs <= 25.05) ships no pkg-config or CMake
  # files; build mkxp-z's vendored copy instead.
  vendorSdlSound = lib.versionOlder SDL2_sound.version "2.0.4";

  # Sources for meson wraps that have no system equivalent (or, for Ruby, need
  # mkxp-z's own patches). They are placed into subprojects/packagecache so
  # meson can unpack them without network access.
  wrapSources = [
    (fetchurl {
      url = "https://github.com/ruby/ruby/archive/refs/tags/v3_1_3.tar.gz";
      name = "ruby-3_1_3.tar.gz";
      hash = "sha256-yH/EeJIzrZDLG4ZeVHolfTwVs+jmkYsVMZfh7U5HIms=";
    })
    (fetchurl {
      url = "https://github.com/icculus/theoraplay/archive/ec1aad1ee43592f216946cdc03b1ee4c4e1e2e59.tar.gz";
      name = "theoraplay-ec1aad1ee43592f216946cdc03b1ee4c4e1e2e59.tar.gz";
      hash = "sha256-8fKeXLiwvAjJW+hDgyKUw4oe+h3dsx7CFNI5gtsvzds=";
    })
    (fetchurl {
      url = "https://archive.ubuntu.com/ubuntu/pool/universe/g/gcem/gcem_1.18.0.orig.tar.gz";
      name = "gcem-1.18.0.tar.gz";
      hash = "sha256-CtUSUkb16SZ0mkkYhtM2YsFl1adwiRD4ETPEwhRO5k4=";
    })
  ]
  ++ lib.optional vendorSdlSound (fetchurl {
    url = "https://github.com/icculus/SDL_sound/releases/download/v2.0.4/SDL2_sound-2.0.4.tar.gz";
    name = "SDL2_sound-2.0.4.tar.gz";
    hash = "sha256-9z9nINui5nfAv3DQx2yjyW2GXQQCXkmosWFxFoWWGTE=";
  });
in
stdenv.mkDerivation (finalAttrs: {
  pname = "mkxp-z";
  version = "2.4.2-unstable-2026-11-22";

  src = fetchFromGitHub {
    owner = "mkxp-z";
    repo = "mkxp-z";
    rev = "a8f9d9ee331034b7778d0f6c3a5603de8b87388f";
    hash = "sha256-HKsFnfrKq7p8cdoDcVRqdoQQEMQY+XAF9sNQkf4UgNI=";
  };

  postPatch = ''
    echo "${builtins.substring 0 7 finalAttrs.src.rev}" > git-hash
    mkdir -p subprojects/packagecache
    ${lib.concatMapStringsSep "\n" (s: "cp ${s} subprojects/packagecache/${s.name}") wrapSources}
    patchShebangs subprojects

    # nixpkgs ships these as SDL2_*.pc, mkxp-z looks them up in lower case
    substituteInPlace src/meson.build \
      --replace-fail "dependency('sdl2_sound', allow_fallback" "dependency('SDL2_sound', allow_fallback" \
      --replace-fail "dependency('sdl2_ttf', allow_fallback" "dependency('SDL2_ttf', allow_fallback" \
      --replace-fail "dependency('sdl2_image', allow_fallback" "dependency('SDL2_image', allow_fallback"
  ''
  # SDL2_ttf < 2.24 names the struct "_TTF_Font"; mkxp-z's compile check can't
  # tell the typedef from the struct tag and picks the wrong one
  + lib.optionalString (lib.versionOlder SDL2_ttf.version "2.24") ''
    substituteInPlace src/meson.build \
      --replace-fail "'-DMKXPZ_TTF_FONT=TTF_Font'" "'-DMKXPZ_TTF_FONT=_TTF_Font'"
  '';

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    cmake
    ruby # baseruby for the vendored Ruby 3.1 build
    bison
    python3
    xxd
  ];

  buildInputs = [
    SDL2
    SDL2_image
    SDL2_ttf
    openal
    physfs
    freetype
    libogg
    libvorbis
    libtheora
    pixman
    zlib
    libffi
    libyaml
    openssl
    libiconv
    libGL
    libuchardet
    fluidsynth
    fmt
  ]
  ++ lib.optional (!vendorSdlSound) SDL2_sound;

  # cmake is only needed by meson for cmake subprojects
  dontUseCmakeConfigure = true;

  mesonFlags = [
    (lib.mesonOption "default_system" "enabled")
    # mkxp-z links against its own patched, statically built Ruby 3.1
    (lib.mesonOption "ruby_system" "disabled")
    # Run the game from the current directory instead of the binary's directory
    (lib.mesonBool "workdir_current" true)
    # ANGLE requires the vendored SDL; native OpenGL is fine on Linux
    (lib.mesonEnable "angle" false)
    (lib.mesonEnable "sdl_sound_system" (!vendorSdlSound))
  ];

  # meson installs a flat, portable layout into the prefix; keep it together in
  # lib/mkxp-z and expose the binary in bin/
  postInstall = ''
    mkdir -p $out/lib/mkxp-z $out/bin $out/share/doc/mkxp-z
    mv $out/mkxp-z.* $out/stdlib $out/scripts $out/lib/mkxp-z/
    mv $out/mkxp.json $out/share/doc/mkxp-z/mkxp.json.example
    mv $out/LICENSE*.txt $out/share/doc/mkxp-z/
    ln -s $out/lib/mkxp-z/mkxp-z.${stdenv.hostPlatform.uname.processor} $out/bin/mkxp-z

    substitute ${./mkxp-z-run.sh} $out/bin/mkxp-z-run \
      --subst-var-by runtimeShell ${runtimeShell} \
      --subst-var out \
      --subst-var-by soundfont ${soundfont}
    chmod +x $out/bin/mkxp-z-run
  '';

  meta = {
    description = "Open-source cross-platform player for RPG Maker XP, VX and VX Ace (RGSS1/2/3) games";
    homepage = "https://github.com/mkxp-z/mkxp-z";
    license = lib.licenses.gpl2Plus;
    maintainers =
      let
        m = lib.maintainers or { };
      in
      lib.optionals (m ? szanko) [ m.szanko ];
    mainProgram = "mkxp-z";
    platforms = lib.platforms.linux;
    # the build system requires meson >= 1.4 (nixpkgs 24.05 and newer)
    broken = lib.versionOlder meson.version "1.4.0";
  };
})
