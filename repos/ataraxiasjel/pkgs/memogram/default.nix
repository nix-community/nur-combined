{
  lib,
  buildGoModule,
  fetchFromGitHub,
  gitMinimal,
  nix-update-script,
}:
# Upstream's go.mod requires Go >= 1.27.4. NUR's own nixpkgs-unstable pin
# provides it; older nixpkgs revisions cannot build this package.
buildGoModule (finalAttrs: {
  pname = "memogram";
  version = "26.11.0";

  src = fetchFromGitHub {
    owner = "usememos";
    repo = "telegram-integration";
    rev = finalAttrs.version;
    hash = "sha256-vgiQta9zcco9XL5bbdchasITLeUpHLbSBx8HP5/+3ek=";
  };

  vendorHash = "sha256-SL8e2hhMyTTn0PmqmCkj8GHv/5Qp47IxiF9r0IPZXB8=";

  subPackages = [ "cmd/memogram" ];

  nativeBuildInputs = [ gitMinimal ];

  env.CGO_ENABLED = "0";

  ldflags = [
    "-s"
    "-w"
    "-X github.com/usememos/memogram/internal/version.Version=${finalAttrs.version}"
  ];

  # Test every package, not only subPackages: most of the bot's tests live
  # outside cmd/memogram. The Memos integration test is skipped unless
  # MEMOS_TEST_URL is set.
  checkPhase = ''
    runHook preCheck
    export GOFLAGS=''${GOFLAGS//-trimpath/}
    go test ./...
    runHook postCheck
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Telegram bot that saves messages and images to Memos";
    homepage = "https://github.com/usememos/telegram-integration";
    changelog = "https://github.com/usememos/telegram-integration/releases/tag/${finalAttrs.version}";
    license = licenses.mit;
    maintainers = with maintainers; [ ataraxiasjel ];
    mainProgram = "memogram";
    platforms = platforms.linux;
  };
})
