{
  appimageTools,
  git,
  lib,
  nix,
  python3,
  stdenvNoCC,
  undmg,
  writeShellApplication,
  pname,
  version,
  edition,
  executable,
  description,
}:

let
  platform = stdenvNoCC.hostPlatform;
  assets = {
    aarch64-darwin = "aarch64.dmg";
    x86_64-darwin = "x64.dmg";
    aarch64-linux = "aarch64.AppImage";
    x86_64-linux = "amd64.AppImage";
  };
  app = "Antigravity ${edition}.app";
  homepage = "https://github.com/lbjlaq/Antigravity-Manager";
  common = {
    inherit pname version;
    passthru.updateScript = writeShellApplication {
      name = "update-${pname}";
      runtimeInputs = [
        git
        nix
        python3
      ];
      text = ''
        exec python3 -I ${./update.py} ${pname} ${lib.escapeShellArg (builtins.toJSON assets)}
      '';
    };
    meta = {
      inherit description homepage;
      platforms = builtins.attrNames assets;
      downloadPage = "${homepage}/releases";
      license = lib.licenses.cc-by-nc-sa-40;
      mainProgram = pname;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    };
  };
in
{
  assetSuffix = assets.${platform.system};
  wrap =
    src:
    if platform.isDarwin then
      stdenvNoCC.mkDerivation (
        common
        // {
          inherit src;
          nativeBuildInputs = [ undmg ];
          sourceRoot = app;
          dontBuild = true;
          dontFixup = true;
          installPhase = ''
            runHook preInstall
            mkdir -p "$out/Applications/${app}" "$out/bin"
            cp -R . "$out/Applications/${app}"
            test -x "$out/Applications/${app}/Contents/MacOS/${executable}"
            ln -s "../Applications/${app}/Contents/MacOS/${executable}" "$out/bin/${pname}"
            runHook postInstall
          '';
        }
      )
    else
      let
        contents = appimageTools.extract { inherit pname version src; };
      in
      appimageTools.wrapType2 (
        common
        // {
          inherit src;
          extraInstallCommands = ''
            install -Dm444 ${contents}/usr/share/applications/*.desktop "$out/share/applications/${pname}.desktop"
            substituteInPlace "$out/share/applications/${pname}.desktop" \
              --replace-fail 'Exec=${executable}' 'Exec=${pname}'
            cp -r ${contents}/usr/share/icons "$out/share/"
          '';
        }
      );
}
