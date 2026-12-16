{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  jq,
  wrapGAppsHook3,
  cairo,
  glib,
  glib-networking,
  gtk3,
  libx11,
  libxcb,
  libxkbcommon,
  openssl,
  sqlite,
  webkitgtk_4_1,
  vulkan-loader,
  wayland,
  curl,
  maintainers,
}:

let
  # Upstream ships prebuilt Linux archives (building from source needs Rust,
  # Bun, Zig and a full VS Code checkout), so package the release tarball like
  # the upstream flake. Hashes come from the release notes /
  # https://github.com/rokartur/rscode/blob/main/nix/release.json.
  #
  # nix-update bumps `version` and the hash of the system it runs on (x86_64 on
  # CI). The other hash must be refreshed by hand, e.g.:
  #   nix store prefetch-file --json --hash-type sha256 \
  #     https://github.com/rokartur/rscode/releases/download/v<version>/RSCode-<version>-linux-arm64.tar.gz
  sources = {
    x86_64-linux = {
      arch = "x64";
      hash = "sha256-UYFvtfjMixVCPEYmQtpZF7VyZ5U7B8/PvP65tK2vavE=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-jIQoHhcgObCWpY64cRUonWKiP/pgJeMfoBaIUTqnjDY=";
    };
  };
  source = sources.${stdenv.hostPlatform.system} or (
    throw "rscode: unsupported system ${stdenv.hostPlatform.system}"
  );
in
stdenv.mkDerivation (finalAttrs: {
  pname = "rscode";
  version = "1.151.0.1";

  src = fetchurl {
    url = "https://github.com/rokartur/rscode/releases/download/v${finalAttrs.version}/RSCode-${finalAttrs.version}-linux-${source.arch}.tar.gz";
    hash = source.hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    jq
    wrapGAppsHook3
  ];

  buildInputs = [
    cairo
    glib
    glib-networking
    gtk3
    libx11
    libxcb
    libxkbcommon
    openssl
    sqlite
    stdenv.cc.cc.lib
    webkitgtk_4_1
  ];

  runtimeDependencies = [
    vulkan-loader
    wayland
  ];

  # Nix owns the package; the bundled build must not self-update.
  postPatch = ''
    jq 'del(.updateUrl)' resources/app/product.json > product.json.new
    mv product.json.new resources/app/product.json
  '';

  dontStrip = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
    mkdir --parents $out/bin $out/lib
    cp --recursive . $out/lib/rscode
    ln --symbolic $out/lib/rscode/bin/rscode $out/bin/rscode
    install -D --mode=644 com.rokartur.rscode.desktop --target-directory=$out/share/applications
    install -D --mode=644 rscode.png --target-directory=$out/share/icons/hicolor/512x512/apps
    runHook postInstall
  '';

  # The real binary lives outside $out/bin: the CLI script in lib/rscode/bin
  # reaches it through $VSCODE_PATH, hence the manual wrapGApp.
  postFixup = ''
    wrapGApp $out/lib/rscode/rscode --suffix PATH : ${lib.makeBinPath [ curl ]}
  '';

  meta = with lib; {
    description = "Visual Studio Code, rebuilt in Rust";
    homepage = "https://github.com/rokartur/rscode";
    changelog = "https://github.com/rokartur/rscode/releases/tag/v${finalAttrs.version}";
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    license = licenses.asl20;
    platforms = builtins.attrNames sources;
    mainProgram = "rscode";
    maintainers = with maintainers; [ greep ];
  };
})
