{
  lib,
  nurLib,
  fetchFromGitHub,
  nix-update-script,
}:
nurLib.mkAgentPlugins (finalAttrs: {
  pname = finalAttrs.finalPackage.marketplace.name or "dotnet-skills";
  version = "unstable-2026-12-04";

  src = fetchFromGitHub {
    owner = "dotnet";
    repo = "skills";
    rev = "1f140e794226d096eef7096b87bb28b4269da9a1";
    sha256 = "sha256-yOdOtdpUDSPxtrbYuDvxiVPNjsLh/bODxK3/8KyNyJA=";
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
