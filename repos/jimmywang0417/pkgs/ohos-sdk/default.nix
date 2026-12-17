{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  libarchive,
  jq,
  autoPatchelfHook,
  makeWrapper,
  patchelf,
  bash,
  coreutils,
  glibc,
  python312,
  perl,
  curl,
  fontconfig,
  freetype,
  libGL,
  libx11,
  libxcb,
  zlib,
}:
let
  hostTools = import ./host-tools.nix { inherit lib python312; };
in
stdenvNoCC.mkDerivation {
  pname = "ohos-sdk";
  version = "26.0.0.38";

  src = fetchurl {
    name = "source";
    url = "https://mirrors.huaweicloud.com/openharmony/os/7.0-Release/ohos-sdk-windows_linux-public_20260829.tar.gz";
    hash = "sha256-a/auHv6N4Oi9Fd29f6xYvLVNliAmKlQbmyGUOTF6TEI=";
  };

  nativeBuildInputs = [ libarchive jq autoPatchelfHook makeWrapper patchelf ];
  buildInputs = [
    stdenv.cc.cc.lib
    bash
    python312
    perl
    curl
    fontconfig
    freetype
    libGL
    libx11
    libxcb
    zlib
  ];

  # Linux and OHOS both ship x86-64 ELF files. Never scan the sysroots
  # or Clang's target runtimes with the host fixup hooks.
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall
    bsdtar -xf "$src" manifest_tag.xml 'ohos-sdk/linux/*.zip'
    mkdir sdk
    for component in native toolchains ets js previewer; do
      bsdtar -xf "ohos-sdk/linux/$component-linux-x64-$version-Release.zip" -C sdk
    done
    api=$(jq -er '.apiVersion | tostring | select(test("^[0-9]+$"))' sdk/native/oh-uni-package.json)
    root="$out/share/ohos-sdk"
    sdk="$root/$api"
    mkdir -p "$root" "$out/bin" "$out/libexec/ohos-sdk"
    mv manifest_tag.xml sdk/
    mv sdk "$sdk"
    chmod -R u+rwX,go+rX "$sdk"
    for component in native toolchains ets js previewer; do
      jq -e --arg version "$version" --arg api "$api" --arg component "$component" '
        .version == $version and (.apiVersion | tostring) == $api and
        .path == $component and .releaseType == "Release"
      ' "$sdk/$component/oh-uni-package.json"
      test -s "$sdk/$component/NOTICE.txt"
    done

    ${hostTools.install}

    # toolchains contains a different "diff". Only selected SDK commands
    # belong on the child PATH, even when running a whole build this way.
    for tool in hdc restool idl ark_disasm syscap_tool hnpcli; do
      ln -s "$tools/$tool" "$out/libexec/ohos-sdk/$tool"
    done
    # The cross-compiler scripts call readlink and restool calls locale.
    cat > "$out/bin/ohos-sdk" <<EOF
    #!${lib.getExe bash}
    if [[ \$# == 0 || \$1 == --help ]]; then
      echo 'Usage: ohos-sdk COMMAND [ARG ...]'
      exit 0
    fi
    export OHOS_SDK_HOME="$root"
    export OHOS_NDK_HOME="$sdk/native"
    export PATH="$out/libexec/ohos-sdk:$llvm/bin\''${PATH:+:\$PATH}:${lib.makeBinPath [ coreutils glibc ]}"
    exec "\$@"
    EOF
    chmod +x "$out/bin/ohos-sdk"
    runHook postInstall
  '';

  inherit (hostTools) postFixup;

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    test "$(ls -A "$out/bin")" = ohos-sdk
    run="$out/bin/ohos-sdk"
    test "$("$run" ${lib.getExe bash} -c 'command -v diff')" = "$(command -v diff)"
    "$run" hdc -v
    "$run" restool -v
    "$run" clang --version
    echo 'console.log("OHOS");' > hello.js
    "$sdk/ets/build-tools/ets-loader/bin/ark/build/bin/es2abc" --output hello.abc hello.js
    test -s hello.abc
    printf '#include <stdio.h>\nint main(void) { return puts("OHOS"); }\n' > hello.c
    "$run" aarch64-unknown-linux-ohos-clang hello.c -o hello
    "$run" llvm-readelf -h hello | grep -E 'Machine: +AArch64'
    "$run" llvm-readelf -l hello | grep -F 'ld-musl-aarch64.so.1'
    runHook postInstallCheck
  '';

  meta = {
    description = "OpenHarmony public SDK with the native cross compiler and device tools";
    homepage = "https://gitcode.com/openharmony/manifest";
    platforms = [ "x86_64-linux" ];
    mainProgram = "ohos-sdk";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    # The individual components carry additional terms in their NOTICE files.
    license = with lib.licenses; [ asl20 free ];
  };
}
