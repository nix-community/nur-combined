{
  lib,
  buildDotnetModule,
  dotnetCorePackages,
  git,
  python3,
  spirv-tools,
  src,
  version,
}:
buildDotnetModule {
  pname = "ring-fit-recomp-xlate";
  inherit src version;

  projectFile = "build/xlate/xlate/ringfit_xlate.csproj";
  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  nugetDeps = ../../re/recompia/nuget-deps.json;
  executables = [ "ringfit_xlate" ];

  dotnetFlags = [
    "-p:RyuSrc=../ryujinx"
    "-p:InvariantGlobalization=true"
  ];

  nativeBuildInputs = [
    git
    python3
  ];

  postPatch = ''
    # Upstream checked in a build-machine nuget.config pointing at /build/nuget.*/source.
    rm -f nuget.config

    mkdir -p build/xlate/xlate
    cp -r tools/vendor/ryujinx build/xlate/ryujinx
    chmod -R u+w build/xlate/ryujinx
    rm -rf build/xlate/ryujinx/src/*/obj build/xlate/ryujinx/src/*/bin

    for patch in tools/xlate/patches/*.patch; do
      git apply --whitespace=nowarn --directory build/xlate/ryujinx "$patch"
    done

    cp tools/xlate/Program.cs tools/xlate/ringfit_xlate.csproj build/xlate/xlate/
  '';

  postInstall = ''
    mkdir -p "$out/bin"
    python3 tools/build_xlate.py --id-only --out "$out/bin"
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [
    python3
    spirv-tools
  ];
  installCheckPhase = ''
    runHook preInstallCheck
    ln -s "$out/bin/ringfit_xlate" build/xlate/ringfit_xlate
    python3 tools/xlate_smoke.py
    runHook postInstallCheck
  '';

  meta = {
    description = "Maxwell to SPIR-V shader translator for Ring Fit Recomp";
    homepage = "https://radicle.network/nodes/iris.radicle.network/rad%3Az4FRkA5XddnK9joFuV57c6Akua4po";
    license = lib.licenses.mit;
    mainProgram = "ringfit_xlate";
    platforms = [ "x86_64-linux" ];
  };
}
