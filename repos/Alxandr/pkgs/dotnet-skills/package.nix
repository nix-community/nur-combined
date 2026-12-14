{
  lib,
  nurLib,
  fetchFromGitHub,
  nix-update-script,
}:
nurLib.mkAgentPlugins (finalAttrs: {
  pname = finalAttrs.finalPackage.marketplace.name or "dotnet-skills";
  version = "unstable-2026-12-14";

  src = fetchFromGitHub {
    owner = "dotnet";
    repo = "skills";
    rev = "37a179da5f5bde4db2f24956afc9f58e933a095d";
    sha256 = "sha256-VTfV01hS+5dhGIHjzsPyekl99ykrmsNd6QpVJtbYupk=";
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
