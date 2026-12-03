{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchgit,
  cmake,
  ninja,
  pkg-config,
  python3,
  python3Packages,
  git,
  fetchurlAria2,
  extract-xiso,
  gnutar,
  patch,
  p7zip,
  isoFile ? null,
}:

let
  version = "0.8.1";
  capstone = python3Packages.capstone;
  gameArchive = fetchurlAria2 {
    name = "doaxvb-us.7z";
    url = "https://archive.org/download/dead-or-alive-xtreme-beach-volley-ball/Dead%20or%20Alive%20XtremeBeachVolleyBall.7z";
    hash = "sha256-eG+lT0Ez8ewnUKOA6M94XrpaQhOuYkQGY4i9lO6Oe1E=";
  };
  sdl3Archive = fetchurlAria2 {
    name = "SDL3-3.4.12.tar.gz";
    url = "https://github.com/libsdl-org/SDL/releases/download/release-3.4.12/SDL3-3.4.12.tar.gz";
    hash = "sha256-8HuViprFAg+3pEytuVf2WLIUnDyKu09jFF+skwMknbc=";
  };
  imguiArchive = fetchurlAria2 {
    name = "imgui-1.91.9.tar.gz";
    url = "https://github.com/ocornut/imgui/archive/refs/tags/v1.91.9.tar.gz";
    hash = "sha256-OHKl+Q33j87QI8GUX0RmtlT9dFczcLd7F3QhSXY6enw=";
  };
  miniaudioHeader = fetchurlAria2 {
    name = "miniaudio-0.11.22.h";
    url = "https://raw.githubusercontent.com/mackron/miniaudio/0.11.22/miniaudio.h";
    hash = "sha256-kBl0MofkQ8VeVzenKX845eNYVhcB1tstkFr7EUOQxBA=";
  };
  miniupnpcArchive = fetchurlAria2 {
    name = "miniupnpc-2.3.3.tar.gz";
    url = "https://github.com/miniupnp/miniupnp/archive/refs/tags/miniupnpc_2_3_3.tar.gz";
    hash = "sha256-jPLIM7Pnb8SJP/KcKjduM5SWJEnllw43PAqRQhck0iI=";
  };
  lifterSrc = fetchgit {
    url = "https://github.com/NoRain211/xboxrecomp.git";
    rev = "4500b88f25275cfcbc6c413842d9f84e102333e4";
    hash = "sha256-0DxWjRP7FT2as+Cdh4SMKWKptpd0AYZyaANVdr2J/FY=";
    leaveDotGit = true;
  };
  gameBuildPhase =
    if isoFile == null then
      ''
        extracted="$TMPDIR/archive"
        imported="private/archive-import"
        mkdir -p "$extracted" "$imported/disc"
        7z x -y "-o$extracted" ${gameArchive} \
          'Dead or Alive XtremeBeachVolleyBall/*'
        cp -R "$extracted/Dead or Alive XtremeBeachVolleyBall/." "$imported/disc/"
        mv -f "$imported/disc/default.xbe_orig" "$imported/disc/default.xbe"
        python3 ${./make-imported-receipt.py} ${gameArchive} "$imported"
        python3 tools/build_game.py --imported "$imported"
      ''
    else
      ''
        python3 tools/build_game.py \
          --iso ${lib.escapeShellArg (toString isoFile)} \
          --extractor ${extract-xiso}/bin/extract-xiso
      '';
in
stdenv.mkDerivation {
  pname = "doaxvb-re";
  inherit version;

  src = fetchFromGitHub {
    owner = "NoRain211";
    repo = "doaxvb-re";
    tag = "v${version}";
    hash = "sha256-1RuqoviKy+ss0usJSQxUAP4RpO37IyFLD19EG6F2BvA=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
    git
    gnutar
    patch
    p7zip
  ]
  ++ lib.optional (isoFile != null) extract-xiso;

  buildInputs = [ capstone ];

  dontConfigure = true;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild

    # The upstream build writes extraction and generated code under private/.
    # Work on a writable copy because Nix source inputs are immutable.
    cp -R "$src" source
    chmod -R u+w source
    mkdir -p source/tools/xboxrecomp
    cp -R ${lifterSrc}/. source/tools/xboxrecomp/
    chmod -R u+w source/tools/xboxrecomp
    git -C source/tools/xboxrecomp read-tree HEAD
    cd source
    patch -p1 < ${./build-deps.patch}

    mkdir -p "$TMPDIR/sdl3" "$TMPDIR/imgui" "$TMPDIR/miniupnp"
    tar -xzf ${sdl3Archive} --strip-components=1 -C "$TMPDIR/sdl3"
    tar -xzf ${imguiArchive} --strip-components=1 -C "$TMPDIR/imgui"
    tar -xzf ${miniupnpcArchive} --strip-components=1 -C "$TMPDIR/miniupnp"
    export DOAXVB_SDL3_SOURCE="$TMPDIR/sdl3"
    export DOAXVB_IMGUI_SOURCE="$TMPDIR/imgui"
    export DOAXVB_MINIAUDIO_HEADER=${miniaudioHeader}
    export DOAXVB_MINIUPNPC_SOURCE="$TMPDIR/miniupnp"
    export DOAXVB_NETPLAY_VERSION=${version}

    export PYTHONPATH=${capstone}/${python3.sitePackages}
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    export CC=${stdenv.cc}/bin/cc
    export CXX=${stdenv.cc}/bin/c++

    ${gameBuildPhase}

    install -Dm755 private/setup-*/build/recomp_program_runner "$out/libexec/doaxvb-re/recomp_program_runner"
    receipt=$(find private/setup-* -name build-receipt.json -print -quit)
    game_disc=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["disc"])' "$receipt")
    test -d "$game_disc"
    cp -R "$game_disc" "$out/libexec/doaxvb-re/disc"
    chmod -R a-w "$out/libexec/doaxvb-re/disc"
    sdl3_library=$(find private/setup-*/build -type f \
      \( -name 'libSDL3.so.0' -o -name 'libSDL3.0.dylib' \) -print -quit)
    test -n "$sdl3_library"
    if [ "$(uname)" = Darwin ]; then
      install -Dm755 "$sdl3_library" "$out/libexec/doaxvb-re/libSDL3.0.dylib"
    else
      install -Dm755 "$sdl3_library" "$out/libexec/doaxvb-re/libSDL3.so.0"
    fi

    mkdir -p "$out/bin"
    cat > "$out/bin/doaxvb-re" <<EOF
    #!/bin/sh
    set -eu
    app="$out/libexec/doaxvb-re"
    EOF
    cat >> "$out/bin/doaxvb-re" <<'LAUNCHER'
    if [ "$(uname -s)" = Darwin ]; then
      data="''${XDG_DATA_HOME:-$HOME/Library/Application Support}/doaxvb-re"
    else
      data="''${XDG_DATA_HOME:-$HOME/.local/share}/doaxvb-re"
    fi
    mkdir -p "$data"
    if [ "$(readlink "$data/default.xbe" 2>/dev/null || true)" != "$app/disc/default.xbe" ]; then
      find "$app/disc" -type d -print | while IFS= read -r dir; do
        [ "$dir" = "$app/disc" ] && continue
        relative=$(printf "%s" "$dir" | sed "s#^$app/disc/##")
        mkdir -p "$data/$relative"
      done
      find "$app/disc" -type f -print | while IFS= read -r file; do
        relative=$(printf "%s" "$file" | sed "s#^$app/disc/##")
        ln -sfn "$file" "$data/$relative"
      done
    fi
    : "''${RECOMP_AUDIO_GAIN:=1}"
    export RECOMP_AUDIO_GAIN
    cd "$data"
    exec "$app/recomp_program_runner" --xbe "$data/default.xbe" --vsync "$@"
    LAUNCHER
    chmod +x "$out/bin/doaxvb-re"

    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
        app="$out/Applications/DOAXVB.app"
        mkdir -p "$app/Contents/MacOS"
        cp "$out/bin/doaxvb-re" "$app/Contents/MacOS/DOAXVB"
        cat > "$app/Contents/Info.plist" <<EOF
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0"><dict>
        <key>CFBundleExecutable</key><string>DOAXVB</string>
        <key>CFBundleIdentifier</key><string>org.nurpkgs.doaxvb-re</string>
        <key>CFBundleName</key><string>DOAXVB</string>
        <key>CFBundlePackageType</key><string>APPL</string>
        <key>CFBundleVersion</key><string>${version}</string>
        <key>CFBundleShortVersionString</key><string>${version}</string>
      </dict></plist>
      EOF
    ''}
    runHook postBuild
  '';

  installPhase = "true";

  meta = {
    description = "Native DOAXVB recompilation built from the verified USA game files";
    longDescription = ''
      Recompiles Dead or Alive Xtreme Beach Volleyball during the Nix build.
      By default it uses the verified USA game files from a pinned Internet
      Archive 7z; supply another ISO with the `isoFile` package argument if desired.
      SDL3 and Dear ImGui sources are also pinned for offline sandboxed builds.
      The resulting derivation contains the compiled game runner and game files.
      The launcher stores writable game data in the user's data directory and
      links the packaged files there without copying their contents.
    '';
    homepage = "https://github.com/NoRain211/doaxvb-re";
    changelog = "https://github.com/NoRain211/doaxvb-re/releases/tag/v${version}";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    mainProgram = "doaxvb-re";
  };
}
