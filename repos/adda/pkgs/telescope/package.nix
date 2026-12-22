{
  alsa-lib,
  android-tools,
  aws-lc,
  copyDesktopItems,
  fetchFromGitHub,
  ffmpeg_8,
  fontconfig,
  freetype,
  lib,
  libGL,
  libgphoto2,
  libX11,
  libXcursor,
  libXi,
  libXrandr,
  libxkbcommon,
  makeDesktopItem,
  makeWrapper,
  pipewire,
  pkg-config,
  pulseaudio,
  rnnoise,
  rustPlatform,
  vulkan-loader,
  wayland,
}:

let
  # Opened with dlopen by winit, femtovg and wgpu, and by the app for DSLRs (libgphoto2; it falls back to the gphoto2
  # command) and Spout (PipeWire), so the linker never records them.
  dlopenLibs = [
    libGL
    libX11
    libXcursor
    libXi
    libXrandr
    libgphoto2
    libxkbcommon
    pipewire
    vulkan-loader
    wayland
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "telescope";
  version = "5.4.0";

  src = fetchFromGitHub {
    owner = "LunarKittyy";
    repo = "Telescope";
    tag = "v${finalAttrs.version}";
    hash = "sha256-4QjcvTPCXUHakbs7CIilbM8+oNltrpFANBmTj2XXn7o=";
  };

  cargoRoot = "rust";
  buildAndTestSubdir = finalAttrs.cargoRoot;

  cargoHash = "sha256-Inerzrn9Y0E0jAZ2l1aab4rkcGG+8HVZ8t6jX5pg2uA=";

  # Menu and sign-in entries the app writes into ~/.local and ~/.config name its own executable, a store path that
  # garbage collection removes; point them at the wrapper on PATH instead.
  postPatch = ''
    substituteInPlace rust/crates/system/src/autostart.rs \
      --replace-fail 'let program = if !cfg!(windows) && start_sh.exists() {' \
                     'let program = if cfg!(target_os = "linux") { PathBuf::from("telescope") } else if !cfg!(windows) && start_sh.exists() {'
  '';

  # A release stamp: the "dev" default keeps settings in a throwaway profile. Build number from the release's manifest.json.
  env = {
    TELESCOPE_BUILD = "5436";
    TELESCOPE_CHANNEL = "stable";
    TELESCOPE_COMMIT = "358d0cf2ae001958dbd52e8fb014563e8ccd6a1a";
  };

  nativeBuildInputs = [
    copyDesktopItems
    makeWrapper
    pkg-config
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    aws-lc
    alsa-lib
    ffmpeg_8
    fontconfig
    freetype
  ]
  ++ dlopenLibs;

  cargoBuildFlags = [
    "--package"
    "telescope-app"
  ];

  # The suite opens real windows and wants node and a v4l2loopback device.
  doCheck = false;

  # The app looks for ui-kit/ and librnnoise.so beside its executable.
  postInstall = ''
    app=$out/lib/telescope
    mkdir --parents $app
    mv $out/bin/telescope-rs $app/
    cp --recursive rust/crates/ui-kit/ui $app/ui-kit
    ln --symbolic ${rnnoise}/lib/librnnoise.so $app/librnnoise.so

    makeWrapper $app/telescope-rs $out/bin/telescope \
      --prefix PATH : ${
        lib.makeBinPath [
          android-tools
          pulseaudio
        ]
      }

    mkdir --parents $out/share/icons/hicolor/256x256/apps
    $app/telescope-rs app-icon $out/share/icons/hicolor/256x256/apps/telescope.png

    # Android over USB without USB debugging needs this rule. The app offers to write it into /etc/udev/rules.d, which NixOS
    # manages, so ship it for services.udev.packages instead. Built from the source's constants; fail if their shape changed.
    accessory=rust/crates/core/src/accessory.rs
    grep --quiet --fixed-strings 'pub const RULE: &str = concat!(r#"SUBSYSTEM=="usb", ATTR{idVendor}==""#, vendor!(), r#"", ATTR{idProduct}==""#, products!(), r#"", TAG+="uaccess""#);' $accessory
    vendor=$(sed --quiet '/^macro_rules! vendor/,/^}/s/^ *"\([^"]*\)"$/\1/p' $accessory)
    products=$(sed --quiet '/^macro_rules! products/,/^}/s/^ *"\([^"]*\)"$/\1/p' $accessory)
    [[ -n $vendor && -n $products ]]
    mkdir --parents $out/lib/udev/rules.d
    printf 'SUBSYSTEM=="usb", ATTR{idVendor}=="%s", ATTR{idProduct}=="%s", TAG+="uaccess"\n' "$vendor" "$products" \
      > $out/lib/udev/rules.d/70-telescope-aoa.rules
  '';

  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath dlopenLibs} $out/lib/telescope/telescope-rs
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "telescope";
      desktopName = "Telescope";
      genericName = "Phone webcam";
      comment = "Phone camera as a webcam";
      exec = "telescope";
      icon = "telescope";
      startupWMClass = "telescope";
      categories = [
        "AudioVideo"
        "Video"
      ];
      keywords = [
        "webcam"
        "camera"
        "phone"
        "android"
      ];
    })
  ];

  meta = {
    description = "Use an Android phone's cameras as a webcam";
    homepage = "https://github.com/LunarKittyy/Telescope";
    license = lib.licenses.agpl3Only;
    mainProgram = "telescope";
    platforms = lib.platforms.linux;
  };
})
