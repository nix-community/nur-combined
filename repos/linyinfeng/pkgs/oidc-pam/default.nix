{
  lib,
  buildGoModule,
  go_latest,
  fetchFromGitHub,
  pkg-config,
  binutils,
  linux-pam,
  json_c,
  nix-update-script,
}:

(buildGoModule.override { go = go_latest; }) rec {
  pname = "oidc-pam";
  version = "0.5.3";

  src = fetchFromGitHub {
    owner = "scttfrdmn";
    repo = "oidc-pam";
    rev = "v${version}";
    hash = "sha256-eDuSXOVz8ZkybQDI3qr9STM1dRHMTr2FxHc7aaSjiL0=";
  };

  vendorHash = "sha256-WKYS2LY+fisfzkFM/BMjLN+yXuOi2rUoYVai/XFtOtg=";

  postPatch = ''
    patchShebangs scripts/
  '';

  subPackages = [
    "cmd/broker"
    "cmd/oidc-admin"
    "cmd/pam-helper"
  ];

  nativeBuildInputs = [
    pkg-config
    binutils
  ];

  buildInputs = [
    linux-pam
    json_c
  ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=v${version}"
    "-X main.gitCommit=${src.rev}"
  ];

  postBuild = ''
    ./scripts/build-pam-module.sh bin/pam_oidc.so
  '';

  checkPhase = ''
    runHook preCheck
    go test ./pkg/... ./internal/...
    runHook postCheck
  '';

  postInstall = ''
    mv "$out/bin/broker" "$out/bin/oidc-auth-broker"
    mv "$out/bin/pam-helper" "$out/bin/oidc-pam-helper"
    install -Dm755 bin/pam_oidc.so "$out/lib/security/pam_oidc.so"
  '';

  passthru = {
    updateScriptEnabled = true;
    updateScript = nix-update-script { attrPath = pname; };
  };

  meta = {
    description = "OpenID Connect (OIDC) authentication solution for Linux systems using PAM";
    homepage = "https://github.com/scttfrdmn/oidc-pam";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ yinfeng ];
    mainProgram = "oidc-auth-broker";
    platforms = lib.platforms.linux;
    broken = !(lib.versionAtLeast go_latest.version "1.27.3");
  };
}
