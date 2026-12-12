{
  lib,
  stdenvNoCC,
  buildGoModule,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpm_10,
  pnpmConfigHook,
  pnpmBuildHook,
  nodejs,
  makeWrapper,
  nix-update-script,
}:

let
  version = "2.3.0";

  src = fetchFromGitHub {
    owner = "vxcontrol";
    repo = "pentagi";
    tag = "v${version}";
    hash = "sha256-ZS8mLzBeStgOWNGNL3gqYWG+AcuDm4brCRh1Ud0TZqQ=";
  };

  # pnpm needs the lockfile at the root of the source it is given, and the Vite
  # build imports the GraphQL schema from the sibling backend tree.
  frontendSrc = stdenvNoCC.mkDerivation {
    pname = "pentagi-frontend-src";
    inherit version;
    src = src;
    dontBuild = true;
    installPhase = ''
      mkdir -p $out
      cp -r frontend/. $out/
      cp backend/pkg/graph/schema.graphqls $out/schema.graphqls
    '';
  };

  frontend = stdenvNoCC.mkDerivation {
    pname = "pentagi-frontend";
    inherit version;
    src = frontendSrc;

    pnpmDeps = fetchPnpmDeps {
      pname = "pentagi-frontend";
      inherit version;
      src = frontendSrc;
      pnpm = pnpm_10;
      fetcherVersion = 5;
      hash = "sha256-uHtF8M4d+epl91+wmv8wytJwQZ7Xbkt62xBvCgxBJQo=";
    };

    nativeBuildInputs = [
      nodejs
      pnpm_10
      pnpmConfigHook
      pnpmBuildHook
    ];

    # The build reads the schema through a relative path next to the frontend.
    preBuild = ''
      mkdir -p ../backend/pkg/graph
      cp schema.graphqls ../backend/pkg/graph/schema.graphqls
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r dist/. $out/
      runHook postInstall
    '';
  };
in
buildGoModule {
  pname = "pentagi";
  inherit version src;

  modRoot = "backend";
  vendorHash = "sha256-hDFUS8fEpIwApv78GUJkLGPCvs5skqlrXCBQRo5vdKs=";

  subPackages = [ "cmd/pentagi" ];

  env.CGO_ENABLED = "0";

  ldflags = [
    "-s"
    "-w"
    "-X pentagi/pkg/version.PackageName=pentagi"
    "-X pentagi/pkg/version.PackageVer=${version}"
    "-X pentagi/pkg/version.Edition=ce"
  ];

  # Tests need PostgreSQL and the Docker sandbox.
  doCheck = false;

  nativeBuildInputs = [ makeWrapper ];

  # The binary serves the SPA from STATIC_DIR (default ./fe).
  postInstall = ''
    mkdir -p $out/share/pentagi
    cp -r ${frontend} $out/share/pentagi/fe
    wrapProgram $out/bin/pentagi \
      --set-default STATIC_DIR $out/share/pentagi/fe
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Self-hosted multi-agent system for autonomous penetration testing";
    longDescription = ''
      PentAGI plans and runs a penetration test with a team of LLM agents, using
      professional tools inside Docker sandboxes and storing its graph in
      PostgreSQL with pgvector. The React UI is installed in share/pentagi/fe and
      the binary is wrapped to serve it. Configuration is read from the
      environment (see the upstream .env.example).

      Only use it against systems you are authorized to test.
    '';
    homepage = "https://pentagi.com";
    changelog = "https://github.com/vxcontrol/pentagi/releases/tag/v${version}";
    license = lib.licenses.mit;
    mainProgram = "pentagi";
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
  };
}
