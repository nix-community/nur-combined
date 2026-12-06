{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  runCommand,
  rustPlatform,
  writeShellApplication,
  git,
  python3,
  nix,
  nix-update,
  nix-prefetch-git,
  nixfmt-rfc-style,
  sqlite,
  cacert,
  telegramApiId ? null,
  telegramApiHash ? null,
}:

assert lib.assertMsg (
  (telegramApiId == null) == (telegramApiHash == null)
) "Set both telegramApiId and telegramApiHash, or neither.";

let
  version = "0.9.3-unstable-2026-12-05";
  rev = "c2eeb3d413eca82e016737cdd2048bf3dc569277";
  src = fetchFromGitHub {
    owner = "FinchGram";
    repo = "FinchGram";
    inherit rev;
    hash = "sha256-KjUDqRJfB4ZWiK/ukzjELBWIbojV7xcB9W5DuIERfEo=";
  };

  # FinchGram's release assets are the outputs of its own source builds in
  # vendor/{tdlib,mpv,skia}/build.sh. They are fixed-output build inputs here; the
  # application itself is always compiled from source.
  tdlib = fetchurl {
    name = "finchgram-tdlib-1.8.67-macos-arm64.tar.gz";
    url = "https://github.com/FinchGram/FinchGram/releases/download/tdlib-1.8.67-1/finchgram-tdlib-1.8.67-macos-arm64.tar.gz";
    hash = "sha256-nPdOJG2rySTyl0SFj5WSajniwirkD4abZJ6AYTRtC9I=";
  };
  mpv = fetchurl {
    name = "libmpv-0.41.0-macos-arm64.tar.gz";
    url = "https://github.com/FinchGram/FinchGram/releases/download/mpv-0.41.0-2/libmpv-0.41.0-macos-arm64.tar.gz";
    hash = "sha256-yl9F+REEqbG39fq3B2nbReH6xZr53lCxhlPzAOiAWsQ=";
  };
  skia = fetchurl {
    name = "skia-0.157.0-macos-arm64.tar.gz";
    url = "https://github.com/FinchGram/FinchGram/releases/download/skia-0.157.0-1/skia-0.157.0-macos-arm64.tar.gz";
    hash = "sha256-9TCA/Sf+awupOWR+vUbYsSwnt3tjmNiHurKi0q2j45I=";
  };

  # The UI fonts compiled into the executable, pinned to the same google/fonts
  # revision as scripts/fetch-fonts.sh upstream.
  # BEGIN font-sources
  fontCommit = "23e54b51ddffbc7713c583748e3bd86f62b1fa4a";
  fontSources = {
    "IBMPlexSans-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/ibmplexsans/IBMPlexSans%5Bwdth,wght%5D.ttf";
      hash = "sha256-OwMapCFhdCBb2EcfiKSbkfCTFp6eh71SYiQrxZZ/4uM=";
    };
    "IBMPlexMono-Regular.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/ibmplexmono/IBMPlexMono-Regular.ttf";
      hash = "sha256-ajQS8FjH2N/ZFwxB6FreSOUVbsuJNWEQylegonc0r0Y=";
    };
    "IBMPlexMono-Medium.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/ibmplexmono/IBMPlexMono-Medium.ttf";
      hash = "sha256-qbTEm7KZ4FtfbEgef7XniUPSeTJJoMiHSrV0otHqZ1U=";
    };
    "IBMPlexMono-SemiBold.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/ibmplexmono/IBMPlexMono-SemiBold.ttf";
      hash = "sha256-08OOVcePWw8oAJ/dukg07FAyeJNqWYYDJCTJvS0jqkY=";
    };
    "SourceSans3-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/sourcesans3/SourceSans3%5Bwght%5D.ttf";
      hash = "sha256-BC/izAuTPjKEENesvQqmoYc9ylrvgYdfS8IUsIglx7k=";
    };
    "SourceSans3-Italic-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/sourcesans3/SourceSans3-Italic%5Bwght%5D.ttf";
      hash = "sha256-OeOrBczXy5SQfDEAW7W+wdVDLwsJait4KXbiF6VA62w=";
    };
    "JetBrainsMono-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/jetbrainsmono/JetBrainsMono%5Bwght%5D.ttf";
      hash = "sha256-SHFaQuwkLCHp8CaSiR4UfQIimaUuSNXkE+GpQhk//to=";
    };
    "NotoSansSC-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosanssc/NotoSansSC%5Bwght%5D.ttf";
      hash = "sha256-owQYEaeMNhsd5Q+VPIBeAkSVHCHFvUEvcjLvDYma8No=";
    };
    "NotoSansJP-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosansjp/NotoSansJP%5Bwght%5D.ttf";
      hash = "sha256-wvO01GNQCi3c04Sc3tH87rn9bRwy5svs1WhFO6UPxo8=";
    };
    "NotoSansKR-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosanskr/NotoSansKR%5Bwght%5D.ttf";
      hash = "sha256-GUAY5rKyk6eWTwN7JcAknOFBi8mrPJcQYKA6pXhh4lI=";
    };
    "NotoSansArabic-Variable.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosansarabic/NotoSansArabic%5Bwdth,wght%5D.ttf";
      hash = "sha256-YxEbWy4HTdSMxnaS4KJybYbulMHDf+hZgle3tOh+hp4=";
    };
    "NotoSansMath-Regular.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosansmath/NotoSansMath-Regular.ttf";
      hash = "sha256-P0lf6TPAZ4bk1fbYa47nC2dTpo7judh1KHJt4PbixH0=";
    };
    "NotoSansSymbols2-Regular.ttf" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosanssymbols2/NotoSansSymbols2-Regular.ttf";
      hash = "sha256-fV+3O3ymemeYEBdB9dKAo9AWpWoZevzUGZ27V7S4KiE=";
    };
    "IBMPlex-OFL.txt" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/ibmplexsans/OFL.txt";
      hash = "sha256-fmsoGO29j2oBroBkHMjxalEIDQj7TlMr46C290rbB9o=";
    };
    "SourceSans3-OFL.txt" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/sourcesans3/OFL.txt";
      hash = "sha256-CXRnhyh6KJMjsOw8/00aSoATMbgrcgfB4Yb10mYZo5I=";
    };
    "JetBrainsMono-OFL.txt" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/jetbrainsmono/OFL.txt";
      hash = "sha256-sv5eiYdZTp/9HSylKi9dc+uDNSQ4k8XWJUta1pJpWR0=";
    };
    "NotoSans-OFL.txt" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosanssc/OFL.txt";
      hash = "sha256-HAXGjDT5cIQVqtpR8X4bAJLSzqcJv0qUzTgRT55z19k=";
    };
    "NotoSansArabic-OFL.txt" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosansarabic/OFL.txt";
      hash = "sha256-B/xwv+uYXMGoeoWH0KDIC6sRyGydw/2VtvDLMy+YPpY=";
    };
    "NotoSansMath-OFL.txt" = fetchurl {
      url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/ofl/notosansmath/OFL.txt";
      hash = "sha256-QDqVJ1tGkGG31DccMo4K2jvH1jMoq+Loiq1c0kOy/iE=";
    };
  };
  # END font-sources
  fonts = runCommand "finchgram-fonts-${fontCommit}" { } ''
    mkdir -p "$out"
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: source: ''install -m644 ${source} "$out/${name}"'') fontSources
    )}
  '';
in
rustPlatform.buildRustPackage {
  pname = "finchgram";
  inherit src version;

  cargoDeps = rustPlatform.fetchCargoVendor {
    name = "finchgram-${version}-cargo-deps";
    inherit src version;
    hash = "sha256-Lbm8bHgjDp5TOizBwLeu9Q+SG+s7xArKyW+86Sz7DNk=";
  };

  # scripts/bundle.sh invokes the host's iconutil and codesign. Those are
  # macOS tools rather than Nix-store programs, so the Darwin build needs the
  # host filesystem visible.
  __noChroot = stdenv.hostPlatform.isDarwin;
  dontFixup = true;

  # rusqlite links sqlite3 by name on Darwin; Nix's SDK does not provide that
  # linker path automatically.
  buildInputs = [ sqlite ];

  preBuild = ''
    mkdir -p vendor/tdlib/bin vendor/mpv/bin vendor/skia/bin vendor/fonts
    tar -xzf ${tdlib} -C vendor/tdlib/bin
    tar -xzf ${mpv} -C vendor/mpv/bin
    tar -xzf ${skia} -C vendor/skia/bin
    cp -R ${fonts}/. vendor/fonts/

    export SKIA_BINARIES_URL="file://$PWD/vendor/skia/bin/skia-binaries-{key}.tar.gz"
    # The upstream release profile emits a dSYM for crash reports. Nix does not
    # ship that companion artifact, and its temporary DWARF output dominates
    # the space needed by the final LTO link.
    export CARGO_PROFILE_RELEASE_DEBUG=0
    export CARGO_PROFILE_RELEASE_SPLIT_DEBUGINFO=none
    # Upstream's release ThinLTO link needs several gigabytes of scratch space.
    # Normal Nix builds also run alongside unrelated derivations, so use the
    # standard non-LTO release codegen rather than making the package fragile.
    export CARGO_PROFILE_RELEASE_LTO=off
    ${lib.optionalString (telegramApiId != null) ''
      export FINCHGRAM_API_ID=${lib.escapeShellArg (toString telegramApiId)}
      export FINCHGRAM_API_HASH=${lib.escapeShellArg telegramApiHash}
    ''}
  '';

  # Keep upstream's own release build path, including its bundle metadata and
  # ad-hoc signature, instead of duplicating the packaging logic here.
  buildPhase = ''
    runHook preBuild
    # bundle.sh uses macOS's stat, iconutil, and codesign. Put the host tools
    # ahead of Nix's coreutils when it runs, while keeping cargo and the linker
    # from the build environment available after them.
    export PATH="/usr/bin:/bin:$PATH"
    ./scripts/bundle.sh
    runHook postBuild
  '';

  # Keep upstream's workspace tests, but skip this live-stream timing test. Its
  # frame-drop assertion is disabled upstream on virtual CI Macs; Nix builders
  # are virtualized too and may run several unrelated derivations concurrently.
  cargoTestFlags = [ "--workspace" ];
  checkFlags = [
    "--skip"
    "player::pipe::tests::mpv_plays_a_live_stream_as_it_arrives"
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/bin"
    cp -R dist/FinchGram.app "$out/Applications/"
    ln -s "$out/Applications/FinchGram.app/Contents/MacOS/finchgram" "$out/bin/finchgram"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    app="$out/Applications/FinchGram.app"
    test -x "$app/Contents/MacOS/finchgram"
    test -x "$app/Contents/MacOS/finchgram-tdlib"
    test -f "$app/Contents/Frameworks/libmpv.2.dylib"
    /usr/bin/plutil -lint "$app/Contents/Info.plist"
    /usr/bin/codesign --verify --deep --strict "$app"
    runHook postInstallCheck
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-finchgram";
    runtimeInputs = [
      git
      python3
      nix
      nix-update
      nix-prefetch-git
      nixfmt-rfc-style
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="finchgram"
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      exec python3 ${./update.py} "$@"
    '';
  };

  meta = {
    description = "Unofficial Telegram desktop client built with Rust, Slint and TDLib";
    homepage = "https://github.com/FinchGram/FinchGram";
    license = lib.licenses.gpl3Only;
    mainProgram = "finchgram";
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode
    ];
  };
}
