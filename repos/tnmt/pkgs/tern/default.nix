{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  unzip,
  alsa-lib,
  fontconfig,
  libGL,
  libpulseaudio,
  libxkbcommon,
  libxcb,
  libx11,
  pam,
  vulkan-loader,
  wayland,
}:

let
  version = "1.0.1";
  buildId = "20261220-234644-5803524";
  base = "https://dl.stencil.so/builds/tern/${buildId}";

  # 配布物は build.stencil.so の署名付きマニフェストに載っている。
  # sha256 はマニフェストの値で、手元でダウンロードした archive とも一致を確認している。
  sources = {
    x86_64-linux = {
      file = "linux-x86_64.tar.gz";
      sha256 = "a9f4557a71b31d804125197492a7bf7c884b9b7b59ec417e95fae371815fdb71";
    };
    aarch64-linux = {
      file = "linux-arm64.tar.gz";
      sha256 = "65a860b824bb02278528987952500bbce7a1e9ede0b2391d117f3affbe7ef4f6";
    };
    x86_64-darwin = {
      file = "macos-x86_64.zip";
      sha256 = "4ce8a9cb10565068e0cf0f9c6cb4b167768e03d3f3e84f6bd0e37c908219aace";
    };
    aarch64-darwin = {
      file = "macos-arm64.zip";
      sha256 = "ce92d920a8ad2b68d91c1faa231eeb805fcf8d3c50da1dfa2988269df9cca463";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "tern: unsupported platform ${stdenv.hostPlatform.system}");

  src = fetchurl {
    url = "${base}/Tern-${version}-${source.file}";
    inherit (source) sha256;
  };

  # dlopen で読まれるのでリンカの NEEDED には現れない。
  runtimeLibraries = [
    alsa-lib
    fontconfig
    libGL
    libpulseaudio
    libxkbcommon
    libxcb
    libx11
    pam
    vulkan-loader
    wayland
  ];

  meta = {
    description = "Multiplexing terminal on a native Rust UI stack, by Stencil Labs";
    homepage = "https://stencil.so/tern";
    changelog = "https://github.com/stencil-hq/tern/blob/main/app/tern/CHANGELOG.md";
    license = lib.licenses.mit;
    # 上流の配布物はビルド済みバイナリ。ソースは MIT だが nightly Rust と
    # 外部アセットを要するため、ここでは配布 archive を使う。
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = builtins.attrNames sources;
    mainProgram = "tern";
  };
in
if stdenv.hostPlatform.isDarwin then
  stdenv.mkDerivation {
    pname = "tern";
    inherit version src meta;

    nativeBuildInputs = [ unzip ];

    sourceRoot = ".";

    # コード署名を壊すので .app の中身は書き換えない(fixup も止める)。
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications $out/bin
      cp -R Tern.app $out/Applications/Tern.app
      ln -s $out/Applications/Tern.app/Contents/MacOS/tern $out/bin/tern
      runHook postInstall
    '';
  }
else
  stdenv.mkDerivation {
    pname = "tern";
    inherit version src meta;

    sourceRoot = "tern";

    nativeBuildInputs = [
      autoPatchelfHook
      makeWrapper
    ];

    buildInputs = [ stdenv.cc.cc.lib ] ++ runtimeLibraries;

    installPhase = ''
      runHook preInstall
      install -Dm755 tern $out/bin/.tern-wrapped
      makeWrapper $out/bin/.tern-wrapped $out/bin/tern \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibraries}
      install -Dm644 LICENSE $out/share/licenses/tern/LICENSE
      install -Dm644 THIRD-PARTY-NOTICES.txt $out/share/licenses/tern/THIRD-PARTY-NOTICES.txt
      runHook postInstall
    '';
  }
