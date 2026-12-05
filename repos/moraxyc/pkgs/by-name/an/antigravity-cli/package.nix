{
  lib,
  nixpkgs,
  sources,
  source ? sources.antigravity-cli,
}:
let
  manifest = lib.importJSON source.artifacts."manifest.json";
  mkSrc = key: {
    inherit (manifest.platforms.${key}) url sha512;
  };
in
nixpkgs.antigravity-cli.overrideAttrs (
  _finalAttrs: prevAttrs: {
    passthru = (prevAttrs.passthru or { }) // {
      sources = {
        inherit (source) version;
        platforms = {
          x86_64-linux = {
            glibc = mkSrc "linux-x64";
            musl = mkSrc "linux-x64-musl";
          };
          aarch64-linux = {
            glibc = mkSrc "linux-arm";
            musl = mkSrc "linux-arm-musl";
          };
          aarch64-darwin.libSystem = mkSrc "darwin-arm";
          x86_64-darwin.libSystem = mkSrc "darwin-x64";
        };
      };
      _ignoreOverride = true;
    };

    meta = prevAttrs.meta // {
      maintainers = with lib.maintainers; [ moraxyc ];
    };
  }
)
