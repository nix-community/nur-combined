{
  lib,
  buildDotnetModule,
  dotnetCorePackages,
  fetchzip,
  patch,
  src,
  version,
}:
# The shader translator (tools/setup_acnh.py's tools stage builds it on the
# player's machine with `dotnet build`): built here instead, with Ryujinx's
# translator from the pinned Ryubing checkout beside it, and installed in the
# layout the setup expects (private/build/spirv_harness/bin/Release/net10.0).
buildDotnetModule {
  pname = "projectdodo-shaders";
  inherit src version;

  projectFile = "tools/maxwell/spirv_harness/SpirvHarness.csproj";
  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  # The Ryubing revision the translator is built from (tools/setup_acnh.py's
  # RYUBING); the same revision recompia's shader tool uses, and so the same
  # NuGet dependency set.
  nugetDeps = ../../re/recompia/nuget-deps.json;

  nativeBuildInputs = [ patch ];

  postPatch = ''
    mkdir -p private/third_party
    # Copied, not linked: NuGet restores into each referenced project's obj/.
    cp -r ${
      fetchzip {
        url = "https://git.ryujinx.app/projects/Ryubing/archive/a82350bb774f70fcbd41c9987bf67a3775409963.tar.gz";
        hash = "sha256-PrfT+5BKYIe4+3xRkQtIBloF4r20jXdepBJlyNqJS9I=";
      }
    } private/third_party/ryubing
    chmod -R u+w private/third_party/ryubing
  '';

  # Directory.Build.props sends both projects' output to
  # private/build/spirv_harness (bin/ and obj/), as the setup script expects.
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r private/build/spirv_harness/bin $out/bin
    # The harness's own folder is under a runtime identifier's (osx-arm64,
    # linux-x64, ...); the setup and the preparation look for it in
    # bin/Release/net10.0 itself.
    for d in $out/bin/Release/net10.0/*/; do
      if [ -f "$d/spirv_harness.dll" ]; then
        cp -r "$d". $out/bin/Release/net10.0/
        rm -rf "$d"
      fi
    done
    runHook postInstall
  '';

  meta = {
    description = "Maxwell to SPIR-V shader translator for Project Dodo";
    homepage = "https://github.com/Nycolazs/ProjectDodo";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
