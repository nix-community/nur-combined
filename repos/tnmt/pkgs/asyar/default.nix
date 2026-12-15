{
  lib,
  stdenv,
  fetchurl,
  appimageTools,
  autoPatchelfHook,
}:

let
  pname = "asyar";
  version = "0.1.3-2";
  base = "https://github.com/Xoshbin/asyar/releases/download/v${version}";

  linuxArch =
    {
      x86_64-linux = "amd64";
      aarch64-linux = "aarch64";
    }
    .${stdenv.hostPlatform.system} or null;

  appImage = fetchurl {
    url = "${base}/asyar_${version}_${linuxArch}.AppImage";
    hash =
      {
        amd64 = "sha256-28FI8m4MVDiIW5BD2xdFuH7bbCfO2WvJ+1r5FUXpekc=";
        aarch64 = "sha256-jSxia4RnqFb6yUFAfHrryhZTbJYaGp001E/qp23WEXk=";
      }
      .${linuxArch};
  };

  # Wayland ではアプリがグローバルショートカットを取れないため、WM のキー
  # バインドから呼ぶ起動用コマンド。配布バイナリのインタープリタが
  # /lib64/ld-linux-x86-64.so.2 固定で NixOS では実行できないため patchelf する。
  summon = stdenv.mkDerivation {
    pname = "asyar-summon";
    inherit version;

    src = fetchurl {
      url = "${base}/asyar-summon_${linuxArch}";
      hash =
        {
          amd64 = "sha256-5EN+rQInRBIvVpmW7EY9CYxWelg6zHPhQO62aW2iQyA=";
          aarch64 = "sha256-JQP0oZLTp6Orl+/0IV5YavOIeD5+W9IPVTwZekW8FTY=";
        }
        .${linuxArch};
    };

    dontUnpack = true;
    nativeBuildInputs = [ autoPatchelfHook ];
    buildInputs = [ stdenv.cc.cc.lib ];

    installPhase = ''
      runHook preInstall
      install -Dm755 $src $out/bin/asyar-summon
      runHook postInstall
    '';
  };

  meta = {
    description = "Fast cross-platform launcher built with Tauri and Rust";
    homepage = "https://github.com/Xoshbin/asyar";
    changelog = "https://github.com/Xoshbin/asyar/releases/tag/v${version}";
    license = lib.licenses.agpl3Only;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    mainProgram = "asyar";
  };
in
if stdenv.hostPlatform.isDarwin then
  stdenv.mkDerivation {
    inherit pname version meta;

    src = fetchurl {
      url = "${base}/asyar_${if stdenv.hostPlatform.isAarch64 then "arm64" else "x64"}.app.tar.gz";
      hash =
        if stdenv.hostPlatform.isAarch64 then
          "sha256-F4IJqOCh8hLf2ip4X+q7SRLISfbqZ9P04zzeuZtL5r0="
        else
          "sha256-iUySbqDbaZVmxi1RDEp3WLQGxg3qVzAyA9OMF9HhbH0=";
    };

    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    # 署名済みの .app を壊さない。
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications $out/bin
      cp -R *.app $out/Applications/
      ln -s "$out/Applications/asyar.app/Contents/MacOS/asyar" $out/bin/asyar
      runHook postInstall
    '';
  }
else
  let
    contents = appimageTools.extract {
      inherit pname version;
      src = appImage;
    };
  in
  appimageTools.wrapType2 {
    inherit pname version meta;
    src = appImage;

    extraInstallCommands = ''
      install -Dm755 ${summon}/bin/asyar-summon $out/bin/asyar-summon
      install -Dm644 ${contents}/asyar.desktop $out/share/applications/asyar.desktop
    '';
  }
