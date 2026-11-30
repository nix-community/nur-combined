{
  lib,
  nurLib,
  fetchFromGitHub,
  nix-update-script,
}:
nurLib.mkAgentPlugins (finalAttrs: {
  pname = finalAttrs.finalPackage.marketplace.name or "dotnet-skills";
  version = "unstable-2026-11-25";

  src = fetchFromGitHub {
    owner = "dotnet";
    repo = "skills";
    rev = "a273ceb823340c260b796ef49113b399430472a9";
    sha256 = "sha256-0AUA2USsSLDlpC8siZ9y19PvNzsrxfG3oKmzYPO79NY=";
  };

  marketplace = ./marketplace.json;

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch=main"
      "--version-regex"
      "^0-(.*)$"
    ];
  };

  meta = {
    description = ".NET Agent Skills";
    homepage = "https://github.com/dotnet/skills";
    license = lib.licenses.mit;
  };
})
