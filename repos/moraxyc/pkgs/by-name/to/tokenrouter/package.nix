{
  lib,
  buildGoLatestModule,
  callPackage,
  go_latest,
  versionCheckHook,

  sources,
  source ? sources.tokenrouter,
}:

buildGoLatestModule (finalAttrs: {
  inherit (source)
    pname
    version
    src
    vendorHash
    ;

  modRoot = "backend";

  patches = [
    ./redis-unix-socket.patch
    ./unix-socket.patch
  ];

  subPackages = [ "cmd/server" ];

  tags = [ "embed" ];

  ldflags = [
    "-s"
    "-X main.Version=${finalAttrs.version}"
    "-X main.BuildType=release"
  ];

  postPatch = ''
    sed -i -E "s/^go [0-9.]+$/go ${go_latest.version}/" backend/go.mod plugin-sdk/go/go.mod
  '';

  postConfigure = ''
    rm -rf internal/web/dist
    cp -r ${finalAttrs.passthru.frontend} internal/web/dist
  '';

  postInstall = ''
    mv $out/bin/{server,tokenrouter}
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "-version";

  passthru = {
    frontend = callPackage ./frontend.nix {
      inherit source;
      meta = lib.removeAttrs finalAttrs.meta [ "mainProgram" ];
    };
  };

  meta = {
    description = "Open source unified LLM gateway";
    homepage = "https://github.com/TokenFlux/TokenRouter";
    changelog = "https://github.com/TokenFlux/TokenRouter/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.lgpl3Plus;
    maintainers = with lib.maintainers; [ moraxyc ];
    mainProgram = "tokenrouter";
  };
})
