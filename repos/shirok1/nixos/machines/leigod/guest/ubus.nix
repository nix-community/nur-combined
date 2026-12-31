{
  lib,
  stdenv,
  nlohmann_json,
  uci,
}:

stdenv.mkDerivation {
  name = "leigod-ubus";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./ubus.cpp
      ./rtnetlink.hpp
    ];
  };
  strictDeps = true;
  buildInputs = [
    nlohmann_json
    uci
  ];

  buildPhase = ''
    runHook preBuild
    $CXX -std=c++17 -O2 -Wall -Wextra ubus.cpp -luci -o ubus
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 ubus "$out/bin/ubus"
    runHook postInstall
  '';

  meta = {
    description = "Read-only OpenWrt RPC subset for the Leigod microVM";
    mainProgram = "ubus";
    platforms = lib.platforms.linux;
  };
}
