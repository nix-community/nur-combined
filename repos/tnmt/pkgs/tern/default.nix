{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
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

  # Linux ビルドは build.stencil.so の署名付きマニフェストで配布される。
  # sha256 はマニフェストの値で、手元でダウンロードした tarball とも一致を確認している。
  sources = {
    x86_64-linux = {
      arch = "x86_64";
      sha256 = "a9f4557a71b31d804125197492a7bf7c884b9b7b59ec417e95fae371815fdb71";
    };
    aarch64-linux = {
      arch = "arm64";
      sha256 = "65a860b824bb02278528987952500bbce7a1e9ede0b2391d117f3affbe7ef4f6";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "tern: unsupported platform ${stdenv.hostPlatform.system}");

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
in
stdenv.mkDerivation {
  pname = "tern";
  inherit version;

  src = fetchurl {
    url = "https://dl.stencil.so/builds/tern/${buildId}/Tern-${version}-linux-${source.arch}.tar.gz";
    inherit (source) sha256;
  };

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

  meta = {
    description = "Multiplexing terminal on a native Rust UI stack, by Stencil Labs";
    homepage = "https://stencil.so/tern";
    changelog = "https://github.com/stencil-hq/tern/blob/main/app/tern/CHANGELOG.md";
    license = lib.licenses.mit;
    # 上流の配布物はビルド済みバイナリ。ソースは MIT だが nightly Rust と
    # 外部アセットを要するため、ここでは配布 tarball を使う。
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = builtins.attrNames sources;
    mainProgram = "tern";
  };
}
