{
  lib,
  buildGoModule,
  fetchFromGitHub,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "quien";
  version = "0.13.0";

  src = fetchFromGitHub {
    owner = "retlehs";
    repo = "quien";
    tag = "v${finalAttrs.version}";
    hash = "sha256-9CRbkO/Dg3nOA/Kd95SlGcRZVaAG2LR4hwMeZL7rljs=";
  };

  vendorHash = "sha256-OaVDmzR606f+KgIxcvg/o07QtxUhE0WOwR+mCm1CddE=";

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${finalAttrs.version}"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Whois and domain intelligence toolkit";
    homepage = "https://github.com/retlehs/quien";
    changelog = "https://github.com/retlehs/quien/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "quien";
    platforms = lib.platforms.all;
  };
})
