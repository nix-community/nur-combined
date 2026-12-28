{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  perl,
  makeWrapper,
  nix-update-script,
  writeShellApplication,
  openssl,
  sqlcipher,
  dejavu_fonts,
  icnsify,
  rcodesign,
}:

rustPlatform.buildRustPackage rec {
  pname = "zapfast";
  version = "0.23.0";

  src = fetchFromGitHub {
    owner = "crmne";
    repo = "zapfast";
    tag = "v${version}";
    hash = "sha256-oUB3L4yrrJ993sN0a3VMqZ0oYh3xzbSAb6cisDtLH00=";
  };

  # The tree carries several git dependencies (wacore, a patched egui/winit),
  # which cargoLock cannot vendor in pure evaluation; cargoHash covers them.
  cargoHash = "sha256-gHyB9t8kIpOZhspygapiU6zXVmTkeXEEpaZHrc2EFCg=";

  buildInputs = [
    openssl
    sqlcipher
  ];

  nativeBuildInputs = [
    pkg-config
    cmake
    perl
    makeWrapper
    # Sandboxed stand-ins for iconutil and codesign in packaging/macos/bundle.sh.
    icnsify
    rcodesign
  ];

  ZAPFAST_TEST_RTL_FONT = "${dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf";

  # The integration targets drive AppKit menus and the macOS packaging
  # scripts, which need a GUI session; run the library suite instead. Some of
  # its tests bind loopback sockets, which the build sandbox forbids (EPERM).
  cargoTestFlags = [ "--lib" ];

  checkFlags = [
    "--skip"
    "backend::worker::link_preview::tests::a_head_as_long_as_youtubes_is_read_whole"
    "--skip"
    "backend::worker::link_preview::tests::a_head_cut_short_by_a_failed_read_is_still_read"
    "--skip"
    "backend::worker::link_preview::tests::a_head_cut_short_by_the_deadline_is_still_read"
    "--skip"
    "backend::worker::link_preview::tests::a_page_that_ends_keeps_all_but_an_unfinished_tag"
    "--skip"
    "backend::worker::link_preview::tests::a_stalled_page_still_gives_a_preview"
    "--skip"
    "backend::worker::link_preview::tests::the_cap_keeps_only_whole_tags"
    "--skip"
    "proxy::tests::http_tunnel_keeps_data_after_the_reply"
    "--skip"
    "proxy::tests::http_tunnel_reports_rejected_credentials"
    "--skip"
    "proxy::tests::socks5_tunnel_sends_the_host_name_and_credentials"
    "--skip"
    "single_instance::tests::another_users_copy_on_the_fixed_port_is_not_ours"
    "--skip"
    "single_instance::tests::older_copies_may_only_ask_for_the_window"
    "--skip"
    "single_instance::tests::a_reserved_legacy_port_does_not_stop_a_hidden_start"
    "--skip"
    "transport::tests::dials_the_next_address_when_the_first_refuses"
    "--skip"
    "backend::worker::receipt_tests::a_stalled_avatar_download_ends"
    "--skip"
    "backend::worker::tests::the_client_built_without_a_proxy_trusts_the_certificate_bundle"
    "--skip"
    "downloaded::tests::a_marked_picture_carries_the_mark_and_still_opens"
    "--skip"
    "proxy::tests::a_refused_proxy_fails_before_the_network"
    "--skip"
    "proxy::tests::without_a_proxy_a_download_goes_direct"
    "--skip"
    "tls::tests::the_librarys_own_requests_trust_the_bundle_and_nothing_else"
  ];

  passthru.updateScript = writeShellApplication {
    name = "update-zapfast";
    text = ''
      export UPDATE_NIX_ATTR_PATH="zapfast"
      exec ${
        lib.escapeShellArgs (nix-update-script {
          extraArgs = [
            "--version-regex"
            "v(.*)"
          ];
        })
      } "$@"
    '';
  };

  postFixup = ''
    rcodesign sign \
      --entitlements-xml-file packaging/macos/entitlements.plist \
      $out/Applications/ZapFast.app
  '';

  # Mirrors packaging/macos/bundle.sh: ZapFast.app around the built binary,
  # with the version stripped of any prerelease suffix.
  postInstall = ''
    app=$out/Applications/ZapFast.app
    mkdir -p $app/Contents/MacOS $app/Contents/Resources
    mv $out/bin/zapfast $app/Contents/MacOS/zapfast
    chmod 755 $app/Contents/MacOS/zapfast
    # The command runs the bundled executable, so macOS applies the bundle's
    # Info.plist and entitlements, and start at login records the bundled path.
    makeWrapper $app/Contents/MacOS/zapfast $out/bin/zapfast
    sed "s/__VERSION__/''${version%%-*}/g" packaging/macos/Info.plist \
      > $app/Contents/Info.plist
    icnsify packaging/macos/icon-1024.png \
      --output $app/Contents/Resources/zapfast.icns
  '';

  meta = {
    description = "Fast native WhatsApp client";
    homepage = "https://zapfast.rocks";
    license = with lib.licenses; [
      mit
      gpl2Only
    ];
    mainProgram = "zapfast";
    platforms = [ "aarch64-darwin" ];
  };
}
