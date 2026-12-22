{
  addDriverRunpath,
  apple-sdk_14,
  fetchFromGitHub,
  lib,
  libglvnd,
  libx11,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  nix-update-script,
  pkg-config,
  rustPlatform,
  stdenv,
  vulkan-loader,
  wayland,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "kanso-companionapp";
  version = "0.2.33";

  # The companion workspace embeds files from the repository root
  # (registry/packages.json, assets/fonts, assets/cover_catalog.json), so the
  # whole tree is the source and the build happens in companion/.
  src = fetchFromGitHub {
    owner = "v0lumehi";
    repo = "kanso";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Yqck1GDy4FaOTAVf8KuUKKZRnZJR0788ZNpbkAeFyp0=";
  };

  cargoRoot = "companion";
  buildAndTestSubdir = finalAttrs.cargoRoot;

  cargoHash = "sha256-bUhvnXU2MUq+EJUEoDjwfRC1ljC6m96hMr4TpIpAz74=";

  cargoBuildFlags = [
    "--package"
    "kanso-companion"
  ];
  cargoTestFlags = finalAttrs.cargoBuildFlags;

  nativeBuildInputs = [
    pkg-config
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ addDriverRunpath ];

  buildInputs =
    lib.optional stdenv.hostPlatform.isDarwin apple-sdk_14
    ++ lib.optional stdenv.hostPlatform.isLinux libxkbcommon;

  postPatch = ''
    # rune-text embeds fonts from a sibling Rune crate using the upstream
    # workspace layout. Cargo vendors the crates into versioned directories.
    mkdir "$cargoDepsCopy/source-git-0/rune"
    ln -sr "$cargoDepsCopy"/source-git-0/rune-[0-9]*/assets "$cargoDepsCopy/source-git-0/rune/assets"
  '';

  # Winit and wgpu load these libraries at runtime.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --add-rpath "${
      lib.makeLibraryPath [
        libglvnd
        libx11
        libxcursor
        libxi
        libxrandr
        vulkan-loader
        wayland
      ]
    }" "$out/bin/kanso-companion"
    addDriverRunpath "$out/bin/kanso-companion"
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Desktop installer and SD/USB transfer tool for the Kanso Switch 2 launcher";
    homepage = "https://github.com/v0lumehi/kanso";
    downloadPage = "https://github.com/v0lumehi/kanso/releases";
    license = licenses.mit;
    mainProgram = "kanso-companion";
    platforms = platforms.linux ++ platforms.darwin;
  };
})
