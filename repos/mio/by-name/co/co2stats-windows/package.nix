{
  lib,
  pkgsCross,
  python3,
  runCommand,
  vkd3d,
}:

let
  co2stats = pkgsCross.mingw-msvcrt-x86_64.callPackage ../co2stats/package.nix {
    inherit vkd3d;
  };
in
co2stats.overrideAttrs (
  finalAttrs: old: {
    # Override the Rust setup hook so SQLite is linked into the executable.
    preBuild = (old.preBuild or "") + ''
      export LIBSQLITE3_SYS_USE_PKG_CONFIG=0
    '';

    passthru.tests.shaders =
      runCommand "co2stats-windows-shaders"
        {
          nativeBuildInputs = [
            python3
            vkd3d
          ];
        }
        ''
          python3 ${./check-shaders.py} ${lib.getExe finalAttrs.finalPackage}
          touch "$out"
        '';
  }
)
