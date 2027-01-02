{
  lib,
  stdenv,
  ambrosia,
  apple-sdk_27,
  cctools-port,
  fetchpatch,
  llvmPackages_23,
  perl,
  python3,
  rcodesign,
  reims-vgpu,
  runCommandLocal,
  writers,
  writeShellScript,
}:

let
  clang = llvmPackages_23.clang-unwrapped;

  # Xcode's tools, by the names that the Makefiles run them by.
  appleClang =
    name:
    writeShellScript name ''
      exec ${clang}/bin/${name} --start-no-unused-arguments --target=arm64-apple-macosx \
        --ld-path=${lib.getExe cctools-port} -mlinker-version=957.1 \
        --end-no-unused-arguments "$@"
    '';
  xcrun = writeShellScript "xcrun" ''
    if [ "$1" = --sdk ]; then shift 2; fi
    if [ "$1" = --show-sdk-path ]; then echo "$SDK"; else exec "$@"; fi
  '';
  codesign = writeShellScript "codesign" ''
    bundle=''${!#}
    case $1 in
      --force) ${lib.getExe rcodesign} sign "$bundle" ;;
      --arch)
        slice=$(mktemp)
        lipo -thin "$2" "$bundle/Contents/MacOS/reims-graphics" -output "$slice"
        ${lib.getExe rcodesign} extract code-directory-raw "$slice" | sha256sum |
          sed -E 's/^(.{40}).*/CDHash=\1/'
        ;;
    esac
  '';
  xcodeTools = runCommandLocal "xcode-tools" { } ''
    mkdir -p $out/bin
    cd $out/bin
    ln -s ${appleClang "clang"} clang
    ln -s ${appleClang "clang++"} clang++
    ln -s ${codesign} codesign
    ln -s ${writeShellScript "ditto" ''exec cp -r "$@"''} ditto
    ln -s ${writeShellScript "plutil" ":"} plutil
    ln -s ${xcrun} xcrun
    for tool in ld lipo nm; do
      ln -s ${cctools-port}/bin/arm64-apple-darwin-$tool $tool
    done
  '';

  # What Apple's clang does for a kernel extension without being asked.
  kernelFlags = lib.concatStringsSep " " [
    "-Xclang -fptrauth-function-pointer-type-discrimination"
    "-mllvm -disable-atexit-based-global-dtor-lowering"
    "-fno-asynchronous-unwind-tables"
  ];
in
# What an arm64 macOS guest loads at boot to use the GPU of reims-vgpu: kernel
# extensions, one of which carries the Metal driver, and a module and the
# configuration for its firmware.
stdenv.mkDerivation (finalAttrs: {
  pname = "reims-vgpu-guest";
  inherit (reims-vgpu) version src;

  # A commit of upstream's after this version, which lets an Apple Account sign
  # in. The rest of it is documentation, a test and built files.
  patches = [
    (fetchpatch {
      url = "https://github.com/steelbrain/reims-vgpu/commit/d47dc0f01867977b258a2186f8a26cfce5eb75f5.diff";
      includes = [ "guest/rgfxgate/src/*" ];
      hash = "sha256-dweJcAMJmmicB3idtqNVnDVvpn/lHzuIZyeMTDcEuNk=";
    })
  ];

  # The warnings that are errors are those of Xcode's clang.
  postPatch = ''
    sed -i -e 's/ -Werror//' -e 's/-mkernel/& ${kernelFlags}/' \
      guest/{bundle,graft,kext,rgfxgate,wlan}/Makefile
    substituteInPlace guest/graft/sdk/consumer.mk \
      --replace-fail 'xcrun clang++' 'c++ -include algorithm'
    substituteInPlace guest/graft/sdk/tool/cli.cpp \
      --replace-fail 'command.push_back("-lcc_kext");' ""
  '';

  strictDeps = true;

  nativeBuildInputs = [
    perl # shasum
    python3
  ];

  # Apple's SDK, less an option of __ptrauth and an architecture that LLVM and
  # ld64 do not know. Programs for arm64 link against the same libraries, which
  # their stubs do not say.
  configurePhase = ''
    runHook preConfigure
    export SDK=$PWD/sdk
    cp -r --no-preserve=mode ${apple-sdk_27.src} "$SDK"
    substituteInPlace "$SDK/System/Library/Frameworks/Kernel.framework/Headers/os/base.h" \
      --replace-fail ', "authenticates-null-values")' ')'
    find "$SDK" -name '*.tbd' -type f -exec sed -i 's/arm64e\.x1-/arm64-/g' {} +
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    (
      export PATH=${xcodeTools}/bin:$PATH
      cd guest
      make -C graft -j$NIX_BUILD_CORES graft-arm64e
      rm -r graft/Graft-arm64e.kext
      mv graft/build/Graft-arm64e.kext graft/
      make -j$NIX_BUILD_CORES set-arm64e
    )
    make -C firmware/ambrosia CC=${clang}/bin/clang LD=${lib.getExe' llvmPackages_23.lld "ld.lld"}
    runHook postBuild
  '';

  # As Ambrosia's bundle holds them. kvm.plist adds what a guest needs under KVM.
  installPhase = ''
    runHook preInstall
    cd firmware/ambrosia
    python3 -I -B tools/stage-config.py --patches kvm.plist \
      "$out" config.plist build/ReimsGraphics.elf \
      ../../guest/build/set-arm64e/{Graft-arm64e,ReimsGraphics,RgfxGate}.kext
    runHook postInstall
  '';

  # None of it is for Linux, and the driver is signed.
  dontFixup = true;
  allowedReferences = [ ];

  # Writes the bundle that Ambrosia boots an arm64 guest with: this package's
  # kexts and driver, with the settings of each CONFIG, a config.plist or a
  # bundle that holds one. Arrays are added to those before them.
  passthru.makeAmbrosiaBundle =
    writers.writePython3Bin "make-ambrosia-bundle" { flakeIgnore = [ "E501" ]; }
      ''
        # usage: make-ambrosia-bundle OUTPUT CONFIG...
        import pathlib
        import plistlib
        import subprocess
        import sys
        import tempfile

        GUEST = pathlib.Path("${finalAttrs.finalPackage}")


        def settings(path):
            data = pathlib.Path(path).read_bytes()
            if data.startswith(b"070701"):  # a bundle, whose first file is config.plist
                size, name = (int(data[at:at + 8], 16) for at in (54, 94))
                start = (110 + name + 3) // 4 * 4
                data = data[start:start + size]
            return plistlib.loads(data)


        def merge(a, b):
            if isinstance(a, dict) and isinstance(b, dict):
                return a | {k: merge(a[k], v) if k in a else v for k, v in b.items()}
            return a + b if isinstance(a, list) and isinstance(b, list) else b


        output, *configs = sys.argv[1:]
        config = settings(GUEST / "config.plist")
        for path in configs:
            config = merge(config, settings(path))
        with tempfile.NamedTemporaryFile(suffix=".plist") as file:
            plistlib.dump(config, file, sort_keys=False)
            file.flush()
            command = ["${lib.getExe' ambrosia "ambrosia-bundle"}", "create", "--config", file.name, "--output", output]
            command += ["--driver", GUEST / "Drivers/ReimsGraphics.elf"]
            for kext in sorted((GUEST / "Kexts").iterdir()):
                command += ["--kext", kext]
            subprocess.run(command, check=True)
      '';

  # No updateScript on purpose: see reims-vgpu.
  meta = {
    description = "Drivers of arm64 macOS guests for the reims-vgpu GPU";
    homepage = "https://github.com/steelbrain/reims-vgpu";
    license = with lib.licenses; [
      gpl2Plus
      lgpl3Plus
    ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [ "aarch64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
  };
})
