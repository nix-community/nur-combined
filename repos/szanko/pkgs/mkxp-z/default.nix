{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  cmake,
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
  # packaged separately in this repository
  theoraplay,
  mkxp-z-ruby,
  # SDL2_sound >= 2.0.4; nixpkgs <= 25.05 only has 2.0.1, which ships no
  # pkg-config or CMake files
  sdl2-sound,
  # General MIDI soundfont used by mkxp-z-run for games with MIDI music
  soundfont ? "${soundfont-fluid}/share/soundfonts/FluidR3_GM2-2.sf2",
}:

let
  sdlSound =
    if lib.versionOlder SDL2_sound.version "2.0.4" then sdl2-sound else SDL2_sound;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "mkxp-z";
  version = "2.4.2-unstable-2026-11-22";

  src = import ./source.nix { inherit fetchFromGitHub; };

  postPatch = ''
    echo "${builtins.substring 0 7 finalAttrs.src.rev}" > git-hash
    patchShebangs subprojects

    # nixpkgs ships these as SDL2_*.pc, mkxp-z looks them up in lower case
    substituteInPlace src/meson.build \
      --replace-fail "dependency('sdl2_sound', allow_fallback" "dependency('SDL2_sound', allow_fallback" \
      --replace-fail "dependency('sdl2_ttf', allow_fallback" "dependency('SDL2_ttf', allow_fallback" \
      --replace-fail "dependency('sdl2_image', allow_fallback" "dependency('SDL2_image', allow_fallback"

    # theoraplay is always vendored upstream; use the separate package
    # (built with threading support)
    substituteInPlace src/meson.build \
      --replace-fail \
        "theoraplay = subproject('theoraplay', default_options: theoraplay_options).get_variable('theoraplay')" \
        "theoraplay = dependency('theoraplay')" \
      --replace-fail \
        "if not subproject('theoraplay', default_options: theoraplay_options).get_variable('have_thread')" \
        "if false"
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
    theoraplay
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
    sdlSound
    mkxp-z-ruby
  ];

  # cmake is only needed by meson for cmake subprojects
  dontUseCmakeConfigure = true;

  mesonFlags = [
    (lib.mesonOption "default_system" "enabled")
    # patched, static Ruby 3.1 from mkxp-z-ruby (found via ruby-3.1.pc)
    (lib.mesonOption "ruby_system" "enabled")
    # Run the game from the current directory instead of the binary's directory
    (lib.mesonBool "workdir_current" true)
    # ANGLE requires the vendored SDL; native OpenGL is fine on Linux
    (lib.mesonEnable "angle" false)
  ];

  # meson installs a flat, portable layout into the prefix; keep it together in
  # lib/mkxp-z and expose the binary in bin/
  postInstall = ''
    mkdir -p $out/lib/mkxp-z $out/bin $out/share/doc/mkxp-z
    mv $out/mkxp-z.* $out/scripts $out/lib/mkxp-z/
    ln -s ${mkxp-z-ruby}/lib/ruby/3.1.0 $out/lib/mkxp-z/stdlib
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
