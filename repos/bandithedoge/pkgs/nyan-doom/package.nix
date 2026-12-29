{
  fetchFromGitHub,
  lib,
  nix-update-script,
  stdenv,

  cmake,
  discord-rpc,
  fluidsynth,
  libGLU,
  libebur128,
  libmad,
  libopenmpt,
  libsndfile,
  libspng,
  libvorbis,
  libzip,
  ninja,
  openal,
  portmidi,
  rapidjson,
  sdl3,
  zlib,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "nyan-doom";
  version = "1.6.66";
  src = fetchFromGitHub {
    owner = "andrikpowell";
    repo = "nyan-doom";
    rev = "v${finalAttrs.version}";
    hash = "sha256-5I3SmPZyWjgTJZ4+NFmUb86T5SLh3Q9CuP515cI2mcI=";
  };
  sourceRoot = "source/prboom2";

  nativeBuildInputs = [
    cmake
    ninja
  ];

  buildInputs = [
    discord-rpc
    fluidsynth
    libGLU
    libebur128
    libmad
    libopenmpt
    libsndfile
    libspng
    libvorbis
    libzip
    openal
    portmidi
    rapidjson
    sdl3
    zlib
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "The most cuddly Doom Source Port, with an emphasis on innovative and quality-of-life features";
    homepage = "https://github.com/andrikpowell/nyan-doom";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.unix;
    mainProgram = "nyan-doom";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
