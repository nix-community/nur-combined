{
  lib,
  stdenv,
  fetchFromGitHub,
  buildDotnetModule,
  capstone_4,
  dotnetCorePackages,
  nix-update-script,
  versionCheckHook,
  xmlstarlet,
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

  postPatch = ''
    # Reduce the amount of frameworks we have to pull in
    xmlstarlet edit --inplace --rename '//TargetFrameworks' --value 'TargetFramework' **/*.csproj
    xmlstarlet edit --inplace --update '//TargetFramework' --value 'net${lib.versions.majorMinor finalAttrs.dotnet-runtime.version}' **/*.csproj
  '';

  nativeBuildInputs = [
    xmlstarlet
  ];

  postInstall = ''
    # Remove the prebuilt capstone binary, we provide our own
    rm "$out/lib/cpp2il/libcapstone${stdenv.hostPlatform.extensions.sharedLibrary}"
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  dotnet-sdk = dotnetCorePackages.sdk_10_0;

  executables = [ "Cpp2IL" ];

  nugetDeps = ./deps.json;

  projectFile = "Cpp2IL/Cpp2IL.csproj";

  runtimeDeps = [
    capstone_4
  ];

  versionCheckProgram = "${placeholder "out"}/bin/Cpp2IL";

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Work-in-progress tool to reverse unity's IL2CPP toolchain";
    homepage = "https://github.com/SamboyCoding/Cpp2IL";
    changelog = "https://github.com/SamboyCoding/Cpp2IL/commits/development";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
      binaryNativeCode
    ];
    maintainers = with lib.maintainers; [
      RoGreat
      js6pak
    ];
    mainProgram = "Cpp2IL";
  };
})
