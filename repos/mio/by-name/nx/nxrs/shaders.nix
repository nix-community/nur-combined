{
  lib,
  src,
  version,
  fetchFromGitHub,
  buildDotnetModule,
  dotnetCorePackages,
  git,
  llvmPackages,
  zlib,
}:
let
  rev = "7ebb76eda8ec1c532a4fc52170f2c5e13b18e80f";
  nxnative = fetchFromGitHub {
    owner = "seedds";
    repo = "nxnative";
    inherit rev;
    hash = "sha256-w8pWX82QIXaJc3U3JfhrPYJGHGUMmas05xfBti4ia4k=";
  };
in
buildDotnetModule {
  pname = "nxrs-shaders";
  inherit src version;

  projectFile = "dmsh-source/dmsh_xlate/dmsh_xlate.csproj";
  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  runtimeId = "linux-x64";
  selfContainedBuild = true;
  dotnetFlags = [ "-p:RyuSrc=../ryujinx" ];
  nugetDeps = ./nuget-deps.json;
  executables = [ "dmsh_xlate" ];
  nativeBuildInputs = [
    git
    llvmPackages.clang
  ];
  buildInputs = [ zlib ];

  postPatch = ''
    # The fixed-output source already pins the checkout. Let the .NET hooks
    # restore and publish the project prepared by upstream's script.
    script=src/shaders/tools/build_dmsh_xlate.sh
    sed -i '/^if \[ ! -e "\$nxnative\/.git" \]; then$/,/^mkdir -p "\$out"$/c\actual_commit="${rev}"\nmkdir -p "$out"' "$script"
    sed -i '/^(cd "\$src\/dmsh_xlate"/,$d' "$script"

    mkdir nxnative
    cp -r ${nxnative}/dm nxnative/
    chmod -R u+w nxnative
    # Upstream uses a CRLF checkout to match the release shader cache key.
    sed -i 's/\r\?$/\r/' nxnative/dm/gfx/tools/dmsh_xlate/{Program.cs,dmsh_xlate.csproj}
    bash "$script" "$PWD/nxnative" "$PWD/dmsh-stage" "$PWD/dmsh-source"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test "$("$out/bin/dmsh_xlate" --source-sha)" = e11dc43d4ddc5b58
    runHook postInstallCheck
  '';
}
