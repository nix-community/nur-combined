{
  lib,
  fetchFromGitHub,
  buildDotnetModule,
  dotnetCorePackages,
}:

buildDotnetModule (finalAttrs: {
  pname = "cpp2il";
  version = "2022.1.0-pre-release.21-unstable-2026-12-24";

  src = fetchFromGitHub {
    owner = "SamboyCoding";
    repo = "Cpp2IL";
    rev = "5dceb929917288f7a956618968da4a9a95e9978f";
    hash = "sha256-9aZl4BCYA9hX4LVUrhHVy0w7SydBLSoV8JeruR9neHg=";
  };

  dotnet-sdk =
    with dotnetCorePackages;
    sdk_10_0
    // {
      inherit
        (combinePackages [
          sdk_9_0
          sdk_8_0
        ])
        packages
        targetPackages
        ;
    };

  dotnetInstallFlags = [ "--framework=net10.0" ];

  executables = [ "Cpp2IL" ];

  nugetDeps = ./deps.json;

  projectFile = "Cpp2IL/Cpp2IL.csproj";

  meta = {
    description = "Work-in-progress tool to reverse unity's IL2CPP toolchain";
    homepage = "https://github.com/SamboyCoding/Cpp2IL";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ RoGreat ];
    mainProgram = "Cpp2IL";
  };
})
