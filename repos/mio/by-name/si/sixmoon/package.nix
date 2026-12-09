{
  lib,
  fetchFromGitHub,
  nix-update,
  pkgsCross,
  wineWow64Packages,
  writeShellApplication,
}:

let
  windows = pkgsCross.mingw-msvcrt-x86_64.rustPlatform.buildRustPackage (finalAttrs: {
    pname = "sixmoon";
    version = "1.3.11";

    src = fetchFromGitHub {
      owner = "srmooon";
      repo = "sixmoon";
      tag = "v${finalAttrs.version}";
      hash = "sha256-IFQwLAEd+dMcwe3I2knmU3j14lrKhk34gl4UresF7OE=";
    };

    patches = [ ./disable-update-checker.patch ];
    patchFlags = [
      "-p1"
      "--binary"
    ];

    cargoHash = "sha256-d8VsVFc7izdT9Db7UgafBXegjL3o38Zv7GHLwT9vPsE=";
    cargoBuildFlags = [
      "-p"
      "sixmoon"
    ];
    env.SIXMOON_BUILD_NAME = "v${finalAttrs.version}";
    doCheck = false; # Cargo's tests target Windows.

    passthru.updateScript = writeShellApplication {
      name = "update-sixmoon";
      runtimeInputs = [ nix-update ];
      text = ''
        nix-update --flake sixmoon.windows "$@"
      '';
    };

    meta = {
      description = "Direct3D 12 compatibility layer for Xbox Series games on Windows";
      homepage = "https://github.com/srmooon/sixmoon";
      license = lib.licenses.gpl3Plus;
      mainProgram = "sixmoon.exe";
      platforms = [ "x86_64-windows" ];
    };
  });
in
writeShellApplication {
  name = "sixmoon";
  derivationArgs = { inherit (windows) pname version; };
  runtimeInputs = [ wineWow64Packages.full ];

  text = ''
    # The upstream GUI launcher requires Windows PowerShell and WPF.
    if [[ $# -eq 0 ]]; then
      set -- play
    fi
    exec wine ${windows}/bin/sixmoon.exe "$@"
  '';

  passthru = {
    inherit windows;
    inherit (windows) src cargoDeps updateScript;
  };

  meta = windows.meta // {
    mainProgram = "sixmoon";
    platforms = [ "x86_64-linux" ];
  };
}
