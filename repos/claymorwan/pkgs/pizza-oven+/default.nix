{
  lib,
  buildDotnetModule,
  fetchFromGitHub,
  xdelta,
  dotnetCorePackages,
  nix-update-script,
}:

buildDotnetModule (finalAttrs: {
  pname = "pizza-oven";
  version = "1.2.1";

  src = fetchFromGitHub {
    owner = "Cristiandis";
    repo = "PizzaOven-Avalonia";
    tag = "v${finalAttrs.version}";
    hash = "sha256-feVOeUuhCqD6taUcV/MEmRodg3PF27KTu58vNkmAix8=";
    # fetchSubmodules = true;
  };

  projectFile = "PizzaOven/PizzaOven.csproj";
  nugetDeps = ./deps.json;
  dotnet-sdk = dotnetCorePackages.sdk_8_0;
  dotnet-runtime = dotnetCorePackages.runtime_8_0;
  packNupkg = true;
  executables = [
    "PizzaOven"
  ];

  runtimeDeps = [
    xdelta
  ];

  patches = [
    ./xdelta.patch
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Cross-Platform port of the pizza oven utility";
    homepage = "https://github.com/Cristiandis/PizzaOven-Avalonia";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ claymorwan ];
    mainProgram = "PizzaOven";
  };
})
