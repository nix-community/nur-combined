# MeshChatX desktop shell: Wails v3 application for Linux and Darwin.
#
# The source, version and backend come from the `meshchatx` package, so the
# desktop shell and the headless web application stay in lockstep.
{
  lib,
  stdenv,
  buildGoModule,
  wails3,
  meshchatx,
}:

let
  inherit (meshchatx) version;
  src = meshchatx.src;
in
buildGoModule {
  pname = "meshchatx-desktop";
  inherit version src;
  sourceRoot = "${src.name}/desktop";

  vendorHash = "sha256-LtuB+14Ua3vmcg+2LkKWZSJmCjWALTD2zE15ygpcy4A=";

  nativeBuildInputs = [ wails3 ];

  subPackages = [ "." ];
  tags = [ "production" ];
  ldflags = [
    "-s"
    "-w"
  ];

  env.CGO_ENABLED = "1";

  # Upstream's Linux build task runs `go build`; the Go tests bind loopback
  # listeners and spawn processes, which the Nix sandbox blocks.
  doCheck = false;

  postInstall = ''
    mv $out/bin/desktop $out/bin/meshchatx-desktop
  ''
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    mkdir -p $out/lib/reticulum-meshchatx/backend
    ln -s ${meshchatx}/bin/meshchatx $out/lib/reticulum-meshchatx/backend/ReticulumMeshChatX
    install -Dm644 build/linux/meshchatx-desktop.desktop $out/share/applications/meshchatx-desktop.desktop
    install -Dm644 build/appicon.png $out/share/icons/hicolor/128x128/apps/meshchatx.png
  ''
  + lib.optionalString stdenv.hostPlatform.isDarwin ''
    app=$out/Applications/MeshChatX.app
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/backend"
    cp build/darwin/Info.plist "$app/Contents/Info.plist"
    cp build/darwin/icons.icns "$app/Contents/Resources/icons.icns"
    mv $out/bin/meshchatx-desktop "$app/Contents/MacOS/meshchatx-desktop"
    ln -s ${meshchatx}/bin/meshchatx "$app/Contents/Resources/backend/ReticulumMeshChatX"
    ln -s "$app/Contents/MacOS/meshchatx-desktop" $out/bin/meshchatx-desktop
  '';

  passthru.updateScript = meshchatx.passthru.updateScript;

  meta = {
    description = "Wails v3 desktop shell for MeshChatX";
    longDescription = ''
      Desktop application for MeshChatX. It bundles the Wails v3 shell and
      uses the headless web application from the `meshchatx` package as its
      backend. The Android app is not included.
    '';
    homepage = "https://meshchatx.com/";
    changelog = "https://github.com/Quad4-Software/MeshChatX/blob/v${version}/CHANGELOG.md";
    license = [
      lib.licenses.bsd0
      lib.licenses.mit
    ];
    mainProgram = "meshchatx-desktop";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
