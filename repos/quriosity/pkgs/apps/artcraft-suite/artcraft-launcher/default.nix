{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  runCommand,
  autoPatchelfHook,
  pkg-config,
  libxcb,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  wayland,
  libxkbcommon,
  libGL,
  vulkan-loader,
  nix-update-script,
}:

let
  runtimeLibs = [
    stdenv.cc.cc.lib
    wayland
    libxkbcommon
    libxcb
    libx11
    libxcursor
    libxi
    libxrandr
    libGL
    vulkan-loader
  ];

  # crates/core/build.rs embeds a signed launcher catalog and its app icons, and
  # in the build sandbox it cannot download them. The catalog and its detached
  # Ed25519 signature are checked in under ./catalog; the icons are fetched from
  # their content-addressed URLs (the file names carry their SHA-256), so the
  # whole snapshot is reproducible and needs no network access at build time.
  catalogManifest = builtins.fromTOML (builtins.readFile ./catalog/launcher-catalog.toml);
  catalogIcons = map (
    app: {
      src = fetchurl {
        url = app.icon_url;
        sha256 = app.icon_sha256;
      };
      name = baseNameOf app.icon_url;
    }
  ) catalogManifest.apps;
  catalogDir = runCommand "artcraft-launcher-catalog" { } ''
    mkdir -p "$out/launcher-app-icons"
    cp ${./catalog/launcher-catalog.toml} "$out/launcher-catalog.toml"
    cp ${./catalog/launcher-catalog.toml.sig} "$out/launcher-catalog.toml.sig"
    ${lib.concatMapStrings (icon: ''
      cp ${icon.src} "$out/launcher-app-icons/${icon.name}"
    '') catalogIcons}
  '';
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "artcraft-launcher";
  version = "0.21.0";

  src = fetchFromGitHub {
    owner = "storytold";
    repo = "craft-launcher";
    rev = "v${finalAttrs.version}";
    hash = "sha256-IMSaKq1fWrdEoniiZAlwR9r3vqc3tecWe3KndpfUqeU=";
  };

  # The craft-libs git dependencies (craft-ui, craft-quit, craft-fonts-build,
  # craft-i18n, ...) are part of Cargo.lock and are vendored as usual; no
  # Cargo.toml/Cargo.lock rewriting is needed.
  cargoHash = "sha256-tLJvPVxYfX5D/Vo/1vPeNGpq30H9PF6TXpe397W+4Ok=";

  # The build script reads the pre-fetched signed catalog instead of the network.
  ARTCRAFT_CATALOG_DIR = catalogDir;

  prePatch = ''
    # Cargo.toml patches the whole egui family, but egui_demo_lib,
    # egui_inspection and egui_system_font_provider are not in the dependency
    # graph and are therefore missing from the vendored git checkout (the
    # vendor tree only contains crates listed in Cargo.lock). Cargo rejects
    # patches for packages it cannot find there, so drop those entries and
    # the matching [[patch.unused]] records from the lockfile.
    sed -i -E '/^(egui_demo_lib|egui_inspection|egui_system_font_provider) = \{ git = "https:\/\/github\.com\/storytold\/egui\.git"/d' Cargo.toml
    awk '
      BEGIN {
        split("egui_demo_lib egui_inspection egui_system_font_provider", names, " ")
        for (i in names) drop[names[i]] = 1
      }
      /^\[\[patch\.unused\]\]$/ {
        header = $0
        getline nameLine
        name = nameLine
        sub(/^name = "/, "", name)
        sub(/".*$/, "", name)
        if (name in drop) {
          while ((getline line) > 0 && line != "") { }
          next
        }
        print header
        print nameLine
        next
      }
      { print }
    ' Cargo.lock > Cargo.lock.tmp
    mv Cargo.lock.tmp Cargo.lock

    # Disable the automatic update check in craft-ui (it tries to fetch from the internet, which is not allowed in Nix builds).
    sed -i 's/check_every: CheckEvery::Hour,/check_every: CheckEvery::Never,/' crates/ui-egui/src/settings.rs

    # Disable the self-update feature in craft-ui: updates come from the package manager, not from GitHub.
    sed -i 's/self_update: self\.shared\.channel == .*/self_update: false,/' crates/native/src/backend.rs
  '';

  postPatch = ''
    # Keep the vendored lockfile in sync with the patched one above.
    cp Cargo.lock "$cargoDepsCopy/Cargo.lock"
  '';

  cargoBuildFlags = [ "--package" "artcraft-launcher" ];

  # The native crate's tests assume host tools such as gpg, pgrep, /bin/rm,
  # /bin/cp and /bin/chmod, which are unavailable in the Nix build sandbox.
  doCheck = false;

  nativeBuildInputs = [
    autoPatchelfHook
    pkg-config
  ];

  buildInputs = runtimeLibs;

  runtimeDependencies = runtimeLibs;

  postInstall = ''
    mkdir -p $out/share/applications $out/share/icons $out/share/metainfo
    install -Dm644 packaging/linux/ai.storyteller.artcraft-launcher.desktop \
      $out/share/applications/ai.storyteller.artcraft-launcher.desktop
    cp -r assets/app-icon/hicolor $out/share/icons/
    sed -e "s|@VERSION@|${finalAttrs.version}|" \
      -e "s|@DATE@|$(date -u -d @$SOURCE_DATE_EPOCH +%F 2>/dev/null || true)|" \
      packaging/linux/ai.storyteller.artcraft-launcher.metainfo.xml.in \
      > $out/share/metainfo/ai.storyteller.artcraft-launcher.metainfo.xml
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "One place to install, update and open every app in the Craft App Suite, rebuilt in pure Rust";
    homepage = "https://getartcraft.com/";
    license = [ licenses.mit licenses.asl20 ];
    sourceProvenance = with sourceTypes; [ fromSource ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    mainProgram = "artcraft-launcher";
  };
})
