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
  clang,
  lld,
  icoutils,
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

  projectFile = "src/NatTypeTester.Desktop/NatTypeTester.Desktop.csproj";

  nugetDeps = ./deps.json;

  # The desktop app targets .NET 11, while src/Stun.props still targets .NET 10.
  dotnet-sdk =
    with dotnetCorePackages;
    combinePackages [
      sdk_11_0
      sdk_10_0
    ];

  dotnetFlags = [
    "-p:MinVerVersionOverride=${finalAttrs.version}"
  ];

  selfContainedBuild = true;
  dotnet-runtime = null;

  executables = [ "NatTypeTester" ];

  nativeBuildInputs = [
    autoPatchelfHook
    clang
    lld
    copyDesktopItems
    icoutils
  ];

  buildInputs = [
    (lib.getLib stdenv.cc.cc)
    fontconfig
    zlib
  ];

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
    for entry in 16:5 24:10 32:15 48:20 64:25 256:30; do
      size=''${entry%%:*}
      index=''${entry##*:}
      iconDir="$out/share/icons/hicolor/''${size}x''${size}/apps"
      mkdir -p "$iconDir"
      icotool --icon --extract --index "$index" \
        --output "$iconDir/nattypetester.png" \
        src/NatTypeTester.Views/Assets/icon.ico
    done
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
