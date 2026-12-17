{
  lib,
  stdenv,
  fetchFromGitHub,
  writeShellApplication,
  nix-update,
  git,
  gnupatch,
  gnumake,
  ninja,
  pkg-config,
  python3,
  llvmPackages,
  dotnetCorePackages,
  file,
  zstd,
  sdl3,
  libopus,
  libvpx,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  gcc,
  sp3,
  gameDump ? sp3,
  # Kalamar 0.4.0 targets Splatoon 3 12.0.1 (content-meta 2883584). The stock
  # `sp3` torrent currently has v2818048 (12.0.0) — override updateGame (or
  # refresh the torrent) with the 12.0.1 update NSP before building.
  baseGame ? "${gameDump}/Splatoon 3 [0100C2500FC20000][v0].nsp",
  updateGame ? "${gameDump}/Splatoon 3 [0100C2500FC20800][v2818048].nsp",
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
}:

let
  pname = "kalamar";
  version = "0.4.0";
  rev = "3ce1453358a1364269b976d6f68d4cc114129b89";
  target = "splatoon3-v1201";
  # recomp/targets.py for splatoon3-v1201 (content-meta 2883584).
  expectedMainSha256 = "f2edc4d27fa4c9e3cec058451b52b191a33554c87b0d045447421c8cb79da2dc";

  src = fetchFromGitHub {
    owner = "CyriacFR";
    repo = "Kalamar";
    inherit rev;
    hash = "sha256-gabnFFiTWxcdwSIlI05Nb0jjf2pewGa/wWAfTE2jEMA=";
  };

  hactoolSrc = fetchFromGitHub {
    owner = "SciresM";
    repo = "hactool";
    rev = "1d64a83450e025622f3468c28fc4164dad2c5ef6";
    hash = "sha256-PzZ1QAbgyXAjWQ0OEM1cbcojSUdfCLpEggxjWBe6vlY=";
  };

  pythonEnv = python3.withPackages (ps: [
    ps.capstone
    ps.cryptography
    ps.lz4
    ps.numpy
    ps.pycryptodome
  ]);

  clangStdenv = llvmPackages.stdenv;

  runtimeLibraries = [
    sdl3
    libopus
    libvpx
    vulkan-loader
    zstd
  ]
  ++ lib.optionals (!stdenv.hostPlatform.isDarwin) [ gcc.cc.lib ];
  runtimeLibPath = lib.makeLibraryPath (map lib.getLib runtimeLibraries);

  hactool = clangStdenv.mkDerivation {
    pname = "${pname}-hactool";
    inherit version;

    src = hactoolSrc;

    nativeBuildInputs = [
      gnumake
      git
      gnupatch
    ];

    # Upstream tools/build_hactool.py applies these with `git apply`.
    postPatch = ''
      git init -q
      git add -A
      git -c user.email=nix@localhost -c user.name=nix commit -q -m init
      for p in portable unicode mbedtls-asm-clobbers range; do
        git apply --whitespace=nowarn ${src}/engine/tools/hactool/$p.patch
      done
      cat > config.mk <<EOF
      CC = $CC
      EXEEXT =
      CFLAGS = -O2 -Wall -Wextra -pedantic -std=gnu11
      LDFLAGS = -lmbedtls -lmbedx509 -lmbedcrypto
      EOF
    '';

    buildPhase = ''
      runHook preBuild
      make -j"$NIX_BUILD_CORES"
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 hactool $out/bin/hactool
      install -Dm644 LICENSE $out/share/licenses/hactool/LICENSE
      runHook postInstall
    '';
  };

  gameData = clangStdenv.mkDerivation {
    pname = "${pname}-game-data";
    inherit version;

    nativeBuildInputs = [
      pythonEnv
      hactool
    ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME" "$PWD/exefs" "$PWD/logs"
      # s3_merge.py refuses an existing output directory; it renames its temp result into place.

      keys_dir=${keys}
      if [ -f "$keys_dir/prod.keys" ]; then
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir/prod.keys" > "$TMPDIR/prod.keys"
      else
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir" > "$TMPDIR/prod.keys"
      fi
      test -s "$TMPDIR/prod.keys"

      vendor=${src}/engine/tools/vendor/macnativegames
      ${pythonEnv}/bin/python ${src}/launcher/kit-tools/s3_extract.py \
        "${updateGame}" "$TMPDIR/prod.keys" "$PWD/exefs" "$vendor"

      got=$(${pythonEnv}/bin/python -c "import hashlib,pathlib; print(hashlib.sha256(pathlib.Path('exefs/main').read_bytes()).hexdigest())")
      if [ "$got" != "${expectedMainSha256}" ]; then
        echo "kalamar: update NSP is not Splatoon 3 12.0.1 (expected main sha256 ${expectedMainSha256}, got $got)." >&2
        echo "kalamar: the stock sp3 dump is 12.0.0 (v2818048); Kalamar ${version} needs content-meta 2883584." >&2
        echo "kalamar: put the 12.0.1 update NSP on disk and override updateGame, or refresh the sp3 torrent." >&2
        exit 1
      fi

      ${pythonEnv}/bin/python ${src}/launcher/kit-tools/s3_merge.py \
        "${baseGame}" "${updateGame}" "$TMPDIR/prod.keys" \
        ${hactool}/bin/hactool "$PWD/romfs" "$vendor" --in-place

      test -f romfs/romfs.bin
      test -f romfs/index.json
      test -f exefs/main.npdm

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a --reflink=auto exefs "$out/exefs"
      cp -a --reflink=auto romfs "$out/romfs"
      runHook postInstall
    '';

    # ~10 GiB RomFS; keep the build dir from exploding the sandbox tmpfs needlessly.
    # Prefer disk-backed TMPDIR from the builder.
  };

  generated = clangStdenv.mkDerivation {
    pname = "${pname}-generated";
    inherit version;

    nativeBuildInputs = [ pythonEnv ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild
      cp -a --reflink=auto ${src}/engine "$PWD/engine"
      chmod -R u+w engine
      ${lib.optionalString stdenv.hostPlatform.isDarwin "patch -p1 < ${./darwin-support.patch}"}
      cd engine
      ${pythonEnv}/bin/python recomp/gen.py --target ${target} \
        --exefs ${gameData}/exefs --out "$PWD/lift" --jobs "$NIX_BUILD_CORES"
      test -f lift/layout.json
      test -f lift/target.json
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a --reflink=auto lift "$out/lift"
      runHook postInstall
    '';
  };

  xlate = clangStdenv.mkDerivation {
    pname = "${pname}-xlate";
    inherit version;

    __noChroot = stdenv.hostPlatform.isDarwin;
    dontPatchShebangs = true;
    dontFixup = true;

    nativeBuildInputs = [
      pythonEnv
      dotnetCorePackages.sdk_10_0
      git
      llvmPackages.clang
      llvmPackages.lld
    ];

    dontConfigure = true;
    dontUnpack = true;

    # NativeAOT links with the host clang.
    buildPhase = ''
      runHook preBuild
      export HOME="$TMPDIR/home"
      export DOTNET_CLI_TELEMETRY_OPTOUT=1
      export DOTNET_NOLOGO=1
      mkdir -p "$HOME"
      cp -a --reflink=auto ${src}/engine "$PWD/engine"
      chmod -R u+w engine
      ${lib.optionalString stdenv.hostPlatform.isDarwin "patch -p1 < ${./darwin-support.patch}"}
      cd engine
      ${lib.optionalString stdenv.hostPlatform.isDarwin "export PATH=\"/usr/bin:$PATH\""}
      ${lib.optionalString stdenv.hostPlatform.isDarwin "export LIBRARY_PATH=\"/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/lib:/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/lib/swift:/usr/lib\${LIBRARY_PATH:+:$LIBRARY_PATH}\""}
      cat > nuget.config <<'NUGET'
      <?xml version="1.0" encoding="utf-8"?>
      <configuration>
        <packageSources>
          <clear />
          <add key="nuget.org" value="https://api.nuget.org/v3/index.json" />
        </packageSources>
      </configuration>
      NUGET
      ${pythonEnv}/bin/python tools/build_xlate.py --out "$PWD/xlate-out" ${lib.optionalString stdenv.hostPlatform.isDarwin "--llvm /usr"}
      test -x xlate-out/totk_xlate
      test -f xlate-out/totk_xlate.id
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      xl=$(find . -path '*/xlate-out/totk_xlate' -type f | head -1)
      xi=$(find . -path '*/xlate-out/totk_xlate.id' -type f | head -1)
      install -Dm755 "$xl" "$out/totk_xlate"
      install -Dm644 "$xi" "$out/totk_xlate.id"
      runHook postInstall
    '';
  };

  nativeCompiled = clangStdenv.mkDerivation {
    pname = "${pname}-native";
    inherit version;

    nativeBuildInputs = [
      pythonEnv
      ninja
      pkg-config
      llvmPackages.lld
      file
    ];

    buildInputs = [
      sdl3
      libopus
      libvpx
      zstd
      vulkan-headers
      vulkan-memory-allocator
    ];

    dontConfigure = true;
    dontUnpack = true;
    enableParallelBuilding = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"

      cp -a --reflink=auto ${src}/engine "$PWD/engine"
      chmod -R u+w engine
      ${lib.optionalString stdenv.hostPlatform.isDarwin "patch -p1 < ${./darwin-support.patch}"}
      cd engine
      rm -f VERSION

      # Avoid the sandbox network fetch of VMA: seed the fallback path build_game.py uses.
      mkdir -p toolchain/vma
      cp ${vulkan-memory-allocator}/include/vk_mem_alloc.h toolchain/vma/vk_mem_alloc.h

      cp -a --reflink=auto ${generated}/lift "$PWD/lift"

      # Profile dir is only a default baked into modules.c; writable state goes under XDG at runtime.
      mkdir -p "$PWD/profile-placeholder"

      ${pythonEnv}/bin/python tools/build_game.py --version ${target} \
        --gen "$PWD/lift" --out "$PWD/build" \
        --exefs ${gameData}/exefs --romfs ${gameData}/romfs \
        --profile "$PWD/profile-placeholder" \
        --jobs "$NIX_BUILD_CORES"

      test -x build/splat3
      ${
        if stdenv.hostPlatform.isDarwin then
          "${file}/bin/file build/splat3 | grep -q 'Mach-O 64-bit'"
        else
          "${file}/bin/file build/splat3 | grep -q 'ELF 64-bit'"
      }

      runHook postBuild
    '';

    doCheck = true;
    checkPhase = ''
      runHook preCheck
      # No display in the sandbox: selftest covers layout/dispatch without presenting.
      ./build/splat3 --selftest
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"
      install -Dm755 build/splat3 "$out/bin/splat3"
      # Optional sidecar next to the exe (romfs index baked into the link already).
      runHook postInstall
    '';
  };

  updateScript = writeShellApplication {
    name = "update-kalamar";
    runtimeInputs = [
      nix-update
      python3
    ];
    text = ''
      nix-update --flake --version=branch=main kalamar "$@"
      # Keep the Windows companion on the same rev/hash/version.
      python3 - <<'PY'
      import pathlib, re
      main = pathlib.Path("by-name/ka/kalamar/package.nix").read_text()
      ver = re.search(r'(?m)^  version = "([^"]+)";$', main).group(1)
      rev = re.search(r'(?m)^  rev = "([^"]+)";$', main).group(1)
      h = re.search(r'(?m)^    hash = "(sha256-[^"]+)";$', main).group(1)
      win = pathlib.Path("by-name/ka/kalamar-windows/package.nix")
      text = win.read_text()
      text2 = re.sub(r'(?m)^  version = "[^"]+";$', f'  version = "{ver}";', text, count=1)
      text2 = re.sub(r'(?m)^  rev = "[^"]+";$', f'  rev = "{rev}";', text2, count=1)
      text2 = re.sub(r'(?m)^    hash = "sha256-[^"]+";$', f'    hash = "{h}";', text2, count=1)
      if text2 != text:
          win.write_text(text2)
      PY
    '';
  };
in
stdenv.mkDerivation {
  inherit pname version;

  dontConfigure = true;
  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    app="$out/share/${pname}"
    mkdir -p "$app/game" "$app/bin" "$out/bin" "$out/share/applications"

    cp -a --reflink=auto ${gameData}/exefs "$app/game/exefs"
    cp -a --reflink=auto ${gameData}/romfs "$app/game/romfs"
    install -Dm755 ${nativeCompiled}/bin/splat3 "$app/bin/splat3"
    install -Dm755 ${xlate}/totk_xlate "$app/bin/totk_xlate"
    install -Dm644 ${xlate}/totk_xlate.id "$app/bin/totk_xlate.id"

    cat > "$out/bin/kalamar" <<EOF
    #!${stdenv.shell}
    set -eu
    app='@APP@'
    data="\''${KALAMAR_DATA:-\''${XDG_DATA_HOME:-\$HOME/.local/share}/kalamar}"
    mkdir -p "\$data/profile" "\$data/cache"
    export KLM_XLATE="\''${KLM_XLATE:-\$app/bin/totk_xlate}"
    export KLM_SHADER_CACHE="\''${KLM_SHADER_CACHE:-\$data/cache}"
    export LD_LIBRARY_PATH="${runtimeLibPath}\''${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
    export DYLD_LIBRARY_PATH="${runtimeLibPath}\''${DYLD_LIBRARY_PATH:+:\$DYLD_LIBRARY_PATH}"
    exec "\$app/bin/splat3" \
      --exefs "\''${KLM_EXEFS:-\$app/game/exefs}" \
      --romfs "\''${KLM_ROMFS:-\$app/game/romfs}" \
      --profile "\''${KLM_PROFILE:-\$data/profile}" \
      "\$@"
    EOF
    substituteInPlace "$out/bin/kalamar" --replace-fail '@APP@' "$app"
    chmod +x "$out/bin/kalamar"

    cat > "$out/share/applications/kalamar.desktop" <<EOF
    [Desktop Entry]
    Type=Application
    Name=Kalamar
    Comment=Native PC recompilation of Splatoon 3 (12.0.1)
    Exec=kalamar
    Categories=Game;
    Terminal=false
    EOF

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test -x "$out/bin/kalamar"
    test -f "$out/share/${pname}/game/exefs/main"
    test -f "$out/share/${pname}/game/romfs/romfs.bin"
    # Exercise the real wrapper entry point: unknown option must fail through splat3.
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    set +e
    out_txt="$("$out/bin/kalamar" --not-a-real-flag 2>&1)"
    status=$?
    set -e
    test "$status" -ne 0
    echo "$out_txt" | grep -qi usage
    runHook postInstallCheck
  '';

  passthru = {
    inherit
      src
      rev
      target
      gameData
      generated
      xlate
      nativeCompiled
      hactool
      pythonEnv
      baseGame
      updateGame
      keys
      expectedMainSha256
      updateScript
      ;
  };

  meta = {
    description = "Build-time recompilation of Splatoon 3 12.0.1 (Kalamar engine) for native Linux";
    longDescription = ''
      Extracts the player's own Splatoon 3 dump (`sp3` by default), lifts the
      12.0.1 modules with Kalamar's recompiler, and links the Linux SDL3/Vulkan
      runtime during `nix build`. The result launches with store paths for
      ExeFS/RomFS; writable profile and shader cache stay under XDG. The
      Windows PE of the same pipeline is `kalamar-windows` (Wine).
    '';
    homepage = "https://github.com/CyriacFR/Kalamar";
    license = lib.licenses.mit;
    mainProgram = "kalamar";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
