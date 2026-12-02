{
  lib,
  buildGo127Module,
  buildNpmPackage,
  fetchFromGitHub,
  fetchPnpmDeps,

  # nativeBuildInputs
  pnpm_12,
  pnpmConfigHook,

  # nativeInstallCheckInputs
  versionCheckHook,
}:
let
  pnpm = pnpm_12;
in
buildGo127Module (finalAttrs: {
  pname = "tokenrouter";
  version = "0.8.3";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "TokenFlux";
    repo = "TokenRouter";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Nu1jbx/HGU2u266RVQeark2QXQ70+IB2ce4Q3lEgfuI=";
  };

  sourceRoot = "${finalAttrs.src.name}/backend";

  patches = [ ./redis-unix-socket.patch ];

  preBuild = ''
    cp -r ${finalAttrs.passthru.ui} internal/web/dist
  '';

  overrideModAttrs = _: {
    preBuild = null;
  };

  vendorHash = "sha256-AzDBCtcyeTTTmE1NjNgbasZ3rQImKtccj8nm1p2W+0U=";

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-X main.Version=${finalAttrs.version}"
  ];

  tags = [ "embed" ];

  subPackages = [ "cmd/server" ];

  # no tests
  doCheck = false;

  postInstall = ''
    mv $out/bin/{server,tokenrouter}
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru = {
    ui = buildNpmPackage (finalAttrs': {
      pname = finalAttrs.pname + "-ui";
      inherit (finalAttrs) version src;

      __structuredAttrs = true;

      sourceRoot = "${finalAttrs'.src.name}/frontend";

      npmDeps = null;
      pnpmDeps = fetchPnpmDeps {
        inherit (finalAttrs')
          pname
          version
          src
          sourceRoot
          ;
        inherit pnpm;
        fetcherVersion = 5;
        hash = "sha256-S7TmJ/3aYvveOToSqbKHBLKH8baeCxQKyKTt152/NVM=";
      };

      patches = [ ./redis-unix-socket-ui.patch ];

      postPatch = ''
        substituteInPlace vite.config.ts \
          --replace-fail \
            "outDir: '../backend/internal/web/dist'" \
            "outDir: 'dist'"
      '';

      nativeBuildInputs = [ pnpm ];
      npmConfigHook = pnpmConfigHook;

      npmBuildScript = "build:assets";

      installPhase = ''
        runHook preInstall

        mkdir -p $out
        cp -r dist/. $out

        runHook postInstall
      '';
    });
  };

  meta = {
    description = "LLM gateway";
    homepage = "https://github.com/TokenFlux/TokenRouter";
    downloadPage = "https://github.com/TokenFlux/TokenRouter/releases";
    changelog = "https://github.com/TokenFlux/TokenRouter/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      lgpl3Plus
      mit
    ];
    maintainers = with lib.maintainers; [ prince213 ];
    mainProgram = "tokenrouter";
  };
})
