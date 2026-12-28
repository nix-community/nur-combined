{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  makeWrapper,
  nix,
  nix-update,
  git,
  cacert,
  writeShellApplication,
  python3,
  perl,
}:

let
  sparkleVersion = "2.10.1";
  xcodeSandbox = import ../../../shared/xcode-sandbox.nix;
  swiftTermVersion = "1.20.0";

  # The app's Package.swift pins these dependencies. Vendoring them keeps the
  # build offline; Sparkle only publishes a binary SwiftPM artifact.
  sparkle = fetchzip {
    pname = "sparkle-spm";
    version = sparkleVersion;
    url = "https://github.com/sparkle-project/Sparkle/releases/download/${sparkleVersion}/Sparkle-for-Swift-Package-Manager.zip";
    hash = "sha256-yMw24NHBebnIuCaQ2iRESWqwFnG2nYBO4RpKWxqmXpQ=";
    stripRoot = false;
  };

  swiftTerm = fetchzip {
    pname = "swiftterm";
    version = swiftTermVersion;
    url = "https://github.com/migueldeicaza/SwiftTerm/archive/refs/tags/v${swiftTermVersion}.tar.gz";
    hash = "sha256-Tb2MQkBTAepzSr54p1fQadvHgtokmFBgmux/z36xHwA=";
  };

  # Sparkle's release archive is an xcframework, not a Swift package. A local
  # manifest lets SwiftPM use it as a path dependency without its own package
  # manifest and its tools-only dependencies.
  sparklePackageSwift = builtins.toFile "Package.swift" ''
    // swift-tools-version:5.5
    import PackageDescription

    let package = Package(
        name: "Sparkle",
        platforms: [.macOS(.v12)],
        products: [
            .library(name: "Sparkle", targets: ["Sparkle"])
        ],
        targets: [
            .binaryTarget(name: "Sparkle", path: "Sparkle.xcframework")
        ]
    )
  '';

  pythonEnv = python3.withPackages (ps: [
    ps.annotated-doc
    ps.anyio
    ps.attrs
    ps.certifi
    ps.cffi
    ps.click
    ps.cryptography
    ps.filelock
    ps.fsspec
    ps.hf-xet
    ps.h11
    ps.httpcore
    ps.httpx
    ps.huggingface-hub
    ps.idna
    ps.jinja2
    ps.jsonschema
    ps.jsonschema-specifications
    ps.llguidance
    ps.markdown-it-py
    ps.markupsafe
    ps.mdurl
    ps.numpy
    ps.packaging
    ps.pillow
    ps.pip
    ps.pygments
    ps.pycparser
    ps.pypdfium2
    ps.pyyaml
    ps.referencing
    ps.regex
    ps.rich
    ps.rpds-py
    ps.safetensors
    ps.shellingham
    ps.tokenizers
    ps.tqdm
    ps.transformers
    ps.typer
    ps.typing-extensions
  ]);
in
stdenv.mkDerivation (finalAttrs: {
  pname = "splash";
  version = "1.9.3";

  # The engine is compiled here with the upstream Makefile, which drives
  # Xcode's clang++, metal and metallib through `xcrun -sdk macosx`. The
  # kernels use Metal 4 (`-std=metal4.0`) and every binary records upstream's
  # tested minimum OS, macOS 26.4.
  src = fetchFromGitHub {
    owner = "incoai";
    repo = "splash";
    tag = finalAttrs.version;
    hash = "sha256-eIfN65YGCg17mdET4sFLlI3UURR9QG2n2mMewQYkSxs=";
  };

  nativeBuildInputs = [
    makeWrapper
    python3
    # The Makefile digests build inputs with shasum.
    perl
  ];

  # The Metal compiler is mounted through the host Xcode cryptex.
  sandboxProfile = xcodeSandbox.withMetalToolchain;

  # The sandbox hides the developer directory, so xcrun cannot find Xcode's
  # Metal toolchain. Only darwin loses its sandbox.
  __noChroot = stdenv.hostPlatform.isDarwin;

  dontConfigure = true;

  # The engine is linked by Xcode's linker, which already ad-hoc signs it on
  # arm64; stripping would invalidate that signature.
  dontStrip = true;

  # The app's runtime is signed in buildPhase; rewriting a shebang in the
  # bundle would break its seal. makeWrapper already writes the launcher with
  # an absolute shell.
  dontPatchShebangs = true;

  postPatch = ''
    mkdir -p app/Vendor/Sparkle app/Vendor/SwiftTerm
    cp -a ${sparkle}/. app/Vendor/Sparkle/
    cp -a ${swiftTerm}/. app/Vendor/SwiftTerm/
    chmod -R u+w app/Vendor
    cp ${sparklePackageSwift} app/Vendor/Sparkle/Package.swift

    # SwiftTerm's manifest adds demo dependencies that this app never builds.
    # Its Metal renderer can compile the packaged shader source at runtime, so
    # copy that source instead of asking Xcode's default toolchain to compile it.
    patch -p1 < ${./swiftterm-package.patch}

    substituteInPlace app/Package.swift \
      --replace-fail \
        '.package(url: "https://github.com/sparkle-project/Sparkle", exact: "${sparkleVersion}")' \
        '.package(path: "Vendor/Sparkle")' \
      --replace-fail \
        '.package(url: "https://github.com/migueldeicaza/SwiftTerm", exact: "${swiftTermVersion}")' \
        '.package(path: "Vendor/SwiftTerm")'

    # Vendor sources are pinned here; the lockfiles only name the old remote
    # dependencies and would make SwiftPM resolve them over the network.
    find app -name Package.resolved -delete
  '';

  buildPhase = ''
    runHook preBuild

    # stdenv exports nixpkgs' own Apple SDK (14.4) through SDKROOT and
    # DEVELOPER_DIR, and its stub xcrun is first in PATH. The Metal 4 kernels
    # need the host Xcode's macOS 26 SDK, so drive Xcode directly.
    unset SDKROOT DEVELOPER_DIR
    xcrun=/usr/bin/xcrun

    # Resolve the separately downloaded Metal toolchain once, then invoke its
    # executables directly. xcrun can find the cryptex toolchain here, but its
    # launchers cannot start it from the Nix build environment. The toolchain
    # may also live in a host-wide location shared with the Nix build users.
    metal_toolchain=
    for candidate in \
      "$(find /var/run/com.apple.security.cryptexd/mnt -path '*/Metal.xctoolchain' -type d -print -quit 2>/dev/null)" \
      /Library/Developer/Toolchains/Metal.xctoolchain \
      /Users/Shared/Metal.xctoolchain \
      "$HOME/Library/Developer/Toolchains/Metal.xctoolchain"; do
      if [ -n "$candidate" ] && [ -x "$candidate/usr/bin/metal" ] && [ -x "$candidate/usr/bin/metallib" ]; then
        metal_toolchain="$candidate"
        break
      fi
    done
    if [ -z "$metal_toolchain" ]; then
      echo "error: Xcode Metal toolchain is unavailable" >&2
      exit 1
    fi
    metal="$metal_toolchain/usr/bin/metal"
    metallib="$metal_toolchain/usr/bin/metallib"

    # Xcode 27's clang warns about the designated initializers upstream
    # leaves at their defaults, and upstream builds with -Werror. The omitted
    # fields are zero-initialized by the language, so keep that diagnostic a
    # warning.
    make \
      XCRUN="$xcrun" \
      CXX="$xcrun -sdk macosx clang++ -Wno-error=missing-designated-field-initializers" \
      METAL="$metal" \
      METALLIB="$metallib" \
      -j$NIX_BUILD_CORES all

    # The SwiftUI app uses the host Swift toolchain and vendored dependencies.
    # App packaging below uses Xcode's default toolchain (actool).
    run_swift() {
      PATH=/usr/bin:$PATH /usr/bin/swift "$@"
    }
    export HOME="$PWD/build/home"
    mkdir -p "$HOME"
    run_swift build \
      -c release \
      --arch arm64 \
      --package-path app \
      --product Splash \
      --scratch-path "$PWD/build/swift" \
      --disable-sandbox
    products=$(run_swift build \
      -c release \
      --arch arm64 \
      --package-path app \
      --product Splash \
      --scratch-path "$PWD/build/swift" \
      --disable-sandbox \
      --show-bin-path)

    # Stage the runtime the app and the CLI share, then assemble the app
    # around it. The app's Python is the same wrapper the CLI uses.
    runtime=$PWD/build/runtime
    mkdir -p "$runtime/python/bin" "$runtime/engine"
    cp -R install server LICENSE THIRD_PARTY_NOTICES "$runtime/"
    install -m755 build/splash "$runtime/engine/splash"
    install -m644 build/splash.metallib "$runtime/engine/splash.metallib"
    if [ -f build/host-step.metallib ]; then
      install -m644 build/host-step.metallib "$runtime/engine/host-step.metallib"
    fi
    printf '{\n  "version": "%s"\n}\n' "${finalAttrs.version}" > "$runtime/release.json"
    cat > "$runtime/python/bin/python3" <<EOF
    #!${stdenv.shell}
    exec ${pythonEnv}/bin/python3 "\$@"
    EOF
    chmod 755 "$runtime/python/bin/python3"

    PATH=/usr/bin:$PATH ${python3}/bin/python3 ${./build-app.py} \
      --source . \
      --products "$products" \
      --runtime "$runtime" \
      --output build/Splash.app \
      --version "${finalAttrs.version}" \
      --macos-min 26.4

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share" "$out/Applications"
    cp -R build/runtime "$out/share/splash"
    /usr/bin/ditto build/Splash.app "$out/Applications/Splash.app"

    # The launcher and server spawn ROOT/python/bin/python3 for the serving
    # process; the Nix environment supplies the pinned dependency set.
    makeWrapper ${pythonEnv}/bin/python3 $out/bin/splash \
      --add-flags "$out/share/splash/install/launcher.py" \
      --set PYTHONDONTWRITEBYTECODE 1

    runHook postInstall
  '';

  doCheck = false;

  passthru = {
    inherit sparkleVersion swiftTermVersion;
    updateScript = writeShellApplication {
      name = "update-splash";
      runtimeInputs = [
        python3
        nix
        nix-update
        git
        cacert
      ];
      text = ''
        export UPDATE_NIX_ATTR_PATH="splash"
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description = "Local inference engine and desktop app for Apple silicon";
    homepage = "https://github.com/incoai/splash";
    downloadPage = "https://github.com/incoai/splash/releases";
    changelog = "https://github.com/incoai/splash/releases/tag/${finalAttrs.version}";
    license = lib.licenses.asl20;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # vendored Sparkle.framework
    ];
    platforms = [ "aarch64-darwin" ];
    mainProgram = "splash";
    # The build drives the host Xcode and its Metal toolchain, which no Nix
    # builder provides.
    hydraPlatforms = [ ];
  };
})
