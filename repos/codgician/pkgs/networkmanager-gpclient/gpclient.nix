# gpclient and gpauth from the GlobalProtect-openconnect submodule the plugin
# pins. The service drives gpclient's command line and parses its log records,
# so both come from the same plugin revision, as upstream's packages do.
{
  lib,
  rustPlatform,
  autoconf,
  automake,
  libtool,
  makeBinaryWrapper,
  perl,
  pkg-config,
  wrapGAppsHook3,
  atk,
  cairo,
  glib,
  glib-networking,
  gmp,
  gnutls,
  gtk3,
  libxml2,
  lz4,
  nettle,
  openssl,
  p11-kit,
  pango,
  webkitgtk_4_1,
  zlib,
  coreutils,
  gawk,
  gnugrep,
  gnused,
  iproute2,
  net-tools,
  openresolv,
  pciutils,
  systemd,
  unixtools,
  src,
}:
let
  runtimePath = lib.makeBinPath [
    coreutils
    gawk
    unixtools.ps
    iproute2
    pciutils # lspci
    systemd # resolvectl, systemctl, systemd-detect-virt
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "gpclient";
  # The workspace version of the submodule; postPatch fails when it moves.
  version = "3.2.0";

  inherit src;
  sourceRoot = "${src.name}/external/GlobalProtect-openconnect";

  cargoHash = "sha256-CqcGbfsIMSnCYUwvgC+jXDINJr9zaLHgc8VsOmHT1go=";

  cargoBuildFlags = [
    "--package=gpclient"
    "--package=gpauth"
  ];
  cargoTestFlags = finalAttrs.cargoBuildFlags;

  nativeBuildInputs = [
    makeBinaryWrapper
    perl
    pkg-config
    wrapGAppsHook3

    # used to build vendored openconnect
    autoconf
    automake
    libtool
  ];

  buildInputs = [
    atk
    cairo
    glib
    glib-networking
    gmp
    gnutls
    gtk3
    pango
    webkitgtk_4_1

    # used for vendored openconnect
    libxml2
    lz4
    nettle
    openssl
    p11-kit
    zlib
  ];

  # The test runs the collector with PATH=…:/usr/bin:/bin, so it needs an FHS
  # system; installed, gpclient's wrapper provides the collector's tools.
  checkFlags = [
    "--skip=embedded_collector_reports_missing_helpers_without_recursing_or_exposing_private_environment"
  ];

  # gpclient finds gpauth next to itself and vpnc-script in ../libexec/gpclient,
  # so the binaries need no path patches.
  postPatch = ''
    grep -qx 'version = "${finalAttrs.version}"' Cargo.toml || {
      echo "gpclient: the submodule is not version ${finalAttrs.version}" >&2
      exit 1
    }

    # Cargo puts the test executable under build/.../out and its nix rlib in
    # a separate build directory. Keep the panic-abort test and fix its lookup.
    fix_test_lookup='let executable_directory = std::env::current_exe().unwrap().parent().unwrap().to_path_buf();
      let target_directory = executable_directory
        .ancestors()
        .find(|ancestor| ancestor.file_name().is_some_and(|name| name == "target"))
        .expect("Cargo target directory");
      let mut directories = vec![target_directory.to_path_buf()];
      let mut nix_rlib = None;
      let mut libraries = Vec::new();
      while let Some(directory) = directories.pop() {
        let Ok(entries) = std::fs::read_dir(&directory) else {
          continue;
        };
        for entry in entries.flatten() {
          let path = entry.path();
          if path.is_dir() {
            directories.push(path);
          } else if path.extension().is_some_and(|ext| ext == "rlib") {
            if path.file_name().unwrap().to_string_lossy().starts_with("libnix-")
              && nix_rlib.is_none()
            {
              nix_rlib = Some(path.clone());
            }
            libraries.push(path);
          }
        }
      }
      let nix_rlib = nix_rlib.expect("compiled nix rlib");
      let profile_directory = nix_rlib
        .ancestors()
        .find(|ancestor| {
          ancestor
            .file_name()
            .is_some_and(|name| name == "release" || name == "release-tmp")
        })
        .expect("Cargo profile directory");
      let dependencies = profile_directory.join("fixture-deps");
      std::fs::create_dir_all(&dependencies).unwrap();
      for library in libraries {
        let name = library.file_name().unwrap();
        if name.to_string_lossy().starts_with("libnix-") {
          continue;
        }
        let dependency = dependencies.join(name);
        if !dependency.exists() {
          std::os::unix::fs::symlink(library, dependency).unwrap();
        }
      }
      let nix = dependencies.join(nix_rlib.file_name().unwrap());
      std::os::unix::fs::symlink(&nix_rlib, &nix).unwrap();'
    substituteInPlace apps/gpclient/src/dashboard/tests.rs \
      --replace-fail 'let dependencies = std::env::current_exe().unwrap().parent().unwrap().to_path_buf();' "$fix_test_lookup"
  '';

  postInstall = ''
    install -Dm755 packaging/files/usr/libexec/gpclient/vpnc-script \
      $out/libexec/gpclient/vpnc-script
    substituteInPlace $out/libexec/gpclient/vpnc-script \
      --replace-fail /sbin/resolvconf ${openresolv}/bin/resolvconf \
      --replace-fail /usr/bin/resolvectl ${systemd}/bin/resolvectl \
      --replace-fail /usr/bin/busctl ${systemd}/bin/busctl
    wrapProgram $out/libexec/gpclient/vpnc-script \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils
          gawk
          gnugrep
          gnused
          iproute2
          net-tools
          openresolv
          unixtools.ps
        ]
      }
  '';

  # gpauth shows the SAML page in WebKitGTK; gpclient runs as root.
  dontWrapGApps = true;

  postFixup = ''
    wrapProgram $out/bin/gpauth "''${gappsWrapperArgs[@]}"
    # Collectors use GP_COMMAND_PATH instead of PATH.
    wrapProgram $out/bin/gpclient \
      --prefix PATH : ${runtimePath} \
      --prefix GP_COMMAND_PATH : ${runtimePath} \
      --prefix GIO_EXTRA_MODULES : ${glib-networking}/lib/gio/modules

    # The globalprotectcallback handler gpauth registers for external browsers.
    # Installed this late because wrapGAppsHook3 adds an existing $out/share to
    # gpauth's XDG_DATA_DIRS, which the browser it starts inherits. An entry
    # there, without a mimeinfo.cache, hides the system's entry of the same name
    # from GIO, and the browser cannot hand the login back.
    install -Dm644 packaging/files/usr/share/applications/gpgui.desktop \
      $out/share/applications/gpgui.desktop
    substituteInPlace $out/share/applications/gpgui.desktop \
      --replace-fail /usr/bin/gpclient $out/bin/gpclient
  '';

  meta = {
    description = "GlobalProtect VPN client (gpclient and gpauth) bundled with networkmanager-gpclient";
    homepage = "https://github.com/yuezk/GlobalProtect-openconnect";
    license = lib.licenses.gpl3Only;
    mainProgram = "gpclient";
    platforms = lib.platforms.linux;
  };
})
