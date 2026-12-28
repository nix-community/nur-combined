{
  lib,
  stdenv,
  buildDotnetModule,
  fetchFromGitHub,
  nix-update-script,
  dotnetCorePackages,
  copyDesktopItems,
  makeDesktopItem,
  autoPatchelfHook,
  versionCheckHook,
  clang,
  lld,
  iconConvTools,
  fontconfig,
  glew,
  libGL,
  libice,
  libsm,
  libx11,
  libxcursor,
  libxext,
  libxi,
  libxrandr,
  zlib,
}:

buildDotnetModule (finalAttrs: {
  pname = "nattypetester";
  version = "11.0.0";

  src = fetchFromGitHub {
    owner = "HMBSbige";
    repo = "NatTypeTester";
    tag = finalAttrs.version;
    hash = "sha256-w5d40Fz+u97hHRILBt0MmZFc338lcJolEd1o6f8uARE=";
  };

  projectFile = [
    "src/NatTypeTester.Desktop/NatTypeTester.Desktop.csproj"
    "src/NatTypeTester.Console/NatTypeTester.Console.csproj"
  ];

  nugetDeps = ./deps.json;

  # Both apps target .NET 11, while src/Stun.props still targets .NET 10.
  dotnet-sdk =
    with dotnetCorePackages;
    combinePackages [
      sdk_11_0
      sdk_10_0
    ];

  dotnetFlags = [
    "-p:MinVerVersionOverride=${finalAttrs.version}"
    # PublishSingleFile installs apphosts that expect missing DLLs instead of the NativeAOT binaries.
    "-p:PublishSingleFile=false"
  ];

  selfContainedBuild = true;
  dotnet-runtime = null;

  executables = [
    "NatTypeTester"
    "NatTypeTester.Console"
  ];

  nativeBuildInputs = [
    autoPatchelfHook
    clang
    lld
    copyDesktopItems
    iconConvTools
  ];

  buildInputs = [
    (lib.getLib stdenv.cc.cc)
    fontconfig
    zlib
  ]
  # NativeAOT can link against a newer libunwind ABI than nixpkgs defaults to.
  ++ lib.filter (
    dep:
    builtins.elem (lib.getName dep) [
      "libunwind"
      "zstd"
    ]
  ) dotnetCorePackages.dotnet_11.vmr.buildInputs;

  runtimeDeps = [
    fontconfig
    glew
    libGL
    libice
    libsm
    libx11
    libxcursor
    libxext
    libxi
    libxrandr
    zlib
  ];

  postInstall = ''
    icoFileToHiColorTheme src/NatTypeTester.Views/Assets/icon.ico nattypetester "$out"
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "nattypetester";
      desktopName = "NatTypeTester";
      genericName = "NAT type tester";
      comment = finalAttrs.meta.description;
      exec = "NatTypeTester";
      icon = "nattypetester";
      categories = [ "Network" ];
      terminal = false;
    })
  ];

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgram = "${placeholder "out"}/bin/NatTypeTester.Console";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "测试当前网络的 NAT 类型（STUN）";
    homepage = "https://github.com/HMBSbige/NatTypeTester";
    changelog = "https://github.com/HMBSbige/NatTypeTester/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ hhr2020 ];
    mainProgram = "NatTypeTester";
    platforms = lib.platforms.linux;
  };
})
