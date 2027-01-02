{
  buildGoModule,
  cni-plugins,
  fetchFromGitHub,
  iptables,
  lib,
  makeWrapper,
  nix-update-script,
  systemd,
  versionCheckHook,
}:
buildGoModule (finalAttrs: {
  pname = "faasd";
  version = "0.20.0";

  src = fetchFromGitHub {
    owner = "openfaas";
    repo = "faasd";
    tag = finalAttrs.version;
    hash = "sha256-SWAJUhQeQyq38Z2ahWoXA2KUmTRLtGEDE9+bZp9uqP4=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = null;

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-X github.com/openfaas/faasd/pkg.Version=${finalAttrs.version}"
    "-X github.com/openfaas/faasd/pkg.GitCommit=ref/tags/${finalAttrs.version}"
  ];

  nativeBuildInputs = [ makeWrapper ];

  postPatch = ''
    substituteInPlace pkg/provider/handlers/deploy.go pkg/supervisor.go \
      --replace-fail '"/usr/local/bin/faasd"' '"${placeholder "out"}/bin/faasd"'

    substituteInPlace pkg/cninetwork/cni_network.go \
      --replace-fail 'CNIBinDir = "/opt/cni/bin"' 'CNIBinDir = "${lib.getBin cni-plugins}/bin"' \
      --replace-fail 'CNIConfDir = "/etc/cni/net.d"' 'CNIConfDir = "/var/lib/faasd/cni/net.d"'

    substituteInPlace cmd/install.go \
      --replace-fail 'binExists("/usr/local/bin/", "faasd")' 'binExists("${placeholder "out"}/bin/", "faasd")'

    substituteInPlace hack/faasd.service hack/faasd-provider.service \
      --replace-fail 'ExecStart=/usr/local/bin/faasd' 'ExecStart=${placeholder "out"}/bin/faasd'
  '';

  postInstall = ''
    install -Dm644 -t $out/share/faasd docker-compose.yaml prometheus.yml resolv.conf
    install -Dm644 -t $out/share/faasd/hack hack/faasd.service hack/faasd-provider.service

    wrapProgram $out/bin/faasd --prefix PATH : ${
      lib.makeBinPath [
        iptables
        systemd
      ]
    }
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "version";
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    changelog = "https://github.com/openfaas/faasd/releases/tag/${finalAttrs.version}";
    description = "Lightweight serverless engine for OpenFaaS functions";
    homepage = "https://github.com/openfaas/faasd";
    license = lib.licenses.unfree;
    maintainers = with lib.maintainers; [ xddxdd ];
    mainProgram = "faasd";
    platforms = lib.platforms.linux;
  };
})
