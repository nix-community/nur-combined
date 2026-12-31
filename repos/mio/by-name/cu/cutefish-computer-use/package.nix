{
  mkCutefishDerivation,
  cutefish-toolkit,
  wayland,
  wayland-protocols,
  wayland-scanner,
  libpng,
  libjpeg_turbo,
  icu,
}:

mkCutefishDerivation {
  pname = "cutefish-computer-use";

  extraNativeBuildInputs = [ wayland-scanner ];

  extraBuildInputs = [
    cutefish-toolkit
    wayland
    wayland-protocols
    wayland-scanner
    libpng
    libjpeg_turbo
    icu
  ];

  meta = {
    description = "MCP server that lets agent apps see and use the Cutefish desktop";
    mainProgram = "cutefish-computer-use";
  };
}
