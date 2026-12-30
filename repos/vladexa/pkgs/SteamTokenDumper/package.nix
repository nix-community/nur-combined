{
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
  lib,
  ...
}:
buildDotnetModule (finalAttrs: {
  pname = "SteamTokenDumper";
  version = "2026.12.02";

  src = fetchFromGitHub {
    owner = "SteamDatabase";
    repo = "SteamTokenDumper";
    rev = finalAttrs.version;
    hash = "sha256-Xs3rA1fDB2qKPWQiwVTavmZUgo1zzqSSfGlGkK1zxio=";
  };

  projectFile = "SteamTokenDumper.csproj";

  nugetDeps = ./deps.json;

  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;

  meta = {
    description = "🔢 Submit users' PICS access tokens to SteamDB";
    homepage = "https://github.com/SteamDatabase/SteamTokenDumper";
    changelog = "https://github.com/SteamDatabase/SteamTokenDumper/releases/${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "SteamTokenDumper";
    maintainers = [
      {
        email = "vgrechannik@gmail.com";
        name = "Vladislav Grechannik";
        github = "VlaDexa";
        githubId = 52157081;
      }
    ];
  };
})
