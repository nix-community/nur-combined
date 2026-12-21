{
  lib,
  nurLib,
  fetchFromGitHub,
  nix-update-script,
}:
nurLib.mkAgentPlugins (finalAttrs: {
  pname = finalAttrs.finalPackage.marketplace.name or "dotnet-skills";
  version = "unstable-2026-12-18";

  src = fetchFromGitHub {
    owner = "dotnet";
    repo = "skills";
    rev = "33c0c744b09ba5c8c0f73b0ec12cbedbc8806412";
    sha256 = "sha256-YNvBJ6vxhvgz1WLF9YwKGulnBVt3ooNXB4rfFDz2ACI=";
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
