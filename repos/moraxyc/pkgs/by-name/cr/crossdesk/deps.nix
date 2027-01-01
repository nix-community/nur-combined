{
  lib,
  stdenv,
  fetchCrate,
  fetchFromGitHub,
  fetchFromGitLab,
  fetchgit,

  cpuinfo,
  gupnp-igd,
  kvazaar,
  libdatachannel,
  libnice,
  openssl,
  slint-cpp,
  srtp,
  svt-av1,
  websocketpp,

  # Attributes of the CrossDesk package; its source carries the dependency patches
  finalAttrs,
}:

{
  gupnp-igd' = gupnp-igd.overrideAttrs (prevAttrs: {
    patches = prevAttrs.patches or [ ] ++ [
      "${finalAttrs.src}/deps/submodules/minirtc/thirdparty/gupnp/patches/gupnp_igd_action_lifetime_1.6.0.patch"
    ];
  });

  kvazaar' = kvazaar.overrideAttrs (prevAttrs: {
    patches = prevAttrs.patches or [ ] ++ [
      "${finalAttrs.src}/deps/submodules/minirtc/thirdparty/kvazaar/kvazaar_dispatch_once.patch"
    ];
  });

  libnice' =
    (libnice.override {
      gupnp-igd = finalAttrs.passthru."gupnp-igd'";
      # gtk-doc check fails on the API added by the patches
      enableDocumentation = false;
    }).overrideAttrs
      (prevAttrs: {
        patches =
          prevAttrs.patches
          ++
            map
              (name: "${finalAttrs.src}/deps/submodules/minirtc/thirdparty/libnice/patches/${name}_0.1.24.patch")
              (
                [
                  "relay_upgrade"
                  "turn_close_receive"
                  "multi_stun"
                  "udp_punch"
                  "direct_peer"
                  "relay_ready"
                  "relay_diagnostics"
                  "turn_udp_route"
                  "relay_protocol"
                  "turn_channel_bind"
                  "proxy_turn"
                  "direct_recheck"
                  "reconnect_path"
                  "ice_startup"
                  "relay_retry"
                  "desktop_wired_preference"
                ]
                ++ lib.optionals stdenv.hostPlatform.isDarwin [
                  "macos_stun_dns"
                ]
              );
        # proxy_turn_0.1.24.patch adds socket/turn-tls.c, which needs OpenSSL as upstream builds it
        buildInputs = lib.filter (input: lib.getName input != "gnutls") prevAttrs.buildInputs ++ [
          openssl
        ];
        mesonFlags = prevAttrs.mesonFlags ++ [ (lib.mesonOption "crypto-library" "openssl") ];
        # relay_protocol_0.1.24.patch omits nice/libnice.sym, which static upstream builds do not hit
        postPatch = prevAttrs.postPatch or "" + ''
          echo nice_candidate_relay_type >> nice/libnice.sym
        '';
      });

  srtp' = srtp.overrideAttrs (prevAttrs: {
    patches = prevAttrs.patches or [ ] ++ [
      "${finalAttrs.src}/deps/submodules/minirtc/thirdparty/libsrtp/patches/shared_init_2.7.0.patch"
    ];
  });

  slint-cpp =
    (slint-cpp.override {
      source = {
        inherit (finalAttrs.passthru.pins.slint) version;
        src = fetchFromGitHub {
          owner = "slint-ui";
          repo = "slint";
          tag = "v${finalAttrs.passthru.pins.slint.version}";
          inherit (finalAttrs.passthru.pins.slint) hash;
        };
        cargoHash = finalAttrs.passthru.slintCargoHash;
      };
    }).overrideAttrs
      (prevAttrs: {
        cargoPatches = [
          "${finalAttrs.src}/deps/thirdparty/slint/patches/${prevAttrs.version}-local-winit.patch"
        ];
        patches =
          prevAttrs.patches or [ ]
          ++ [
            # activate_expired snapshot may outlive its owner: skip timers dropped
            # by an earlier callback in the same batch instead of calling into freed memory
            ./slint-timers-removed-skip.patch
          ]
          ++
            map (name: "${finalAttrs.src}/deps/thirdparty/slint/patches/${prevAttrs.version}-${name}.patch")
              (
                [
                  "mouse-button-grab"
                  "relative-mouse"
                  "relative-mouse-handoff"
                  "native-file-drop"
                ]
                ++ lib.optionals stdenv.hostPlatform.isDarwin [
                  "macos-precise-scroll"
                  "macos-first-frame-alpha"
                ]
                ++ lib.optionals stdenv.hostPlatform.isLinux [
                  "video-redraw"
                  "winit-caps-lock"
                  "winit-right-alt"
                  "per-window-xdg-app-id"
                ]
              );
        postPatch =
          prevAttrs.postPatch or ""
          + ''
            mkdir crossdesk-winit
            tar -xf ${
              fetchCrate {
                pname = "winit";
                inherit (finalAttrs.passthru.pins.winit) version hash;
                unpack = false;
              }
            } --strip-components=1 -C crossdesk-winit
          ''
          + lib.optionalString stdenv.hostPlatform.isLinux ''
            patch -d crossdesk-winit -p1 < ${finalAttrs.src}/deps/thirdparty/slint/patches/${finalAttrs.passthru.pins.winit.version}-wayland-keyboard-observer.patch
          '';
      });

  # 0.24.7 already moves stream removal onto the libnice main loop
  libdatachannel' = libdatachannel.override {
    libnice = finalAttrs.passthru."libnice'";
    srtp = finalAttrs.passthru."srtp'";
  };

  # minirtc targets the SVT-AV1 3.x API and rate control behaviour
  svt-av1' = svt-av1.overrideAttrs (prevAttrs: {
    inherit (finalAttrs.passthru.pins.svt-av1) version;
    src = fetchFromGitLab {
      owner = "AOMediaCodec";
      repo = "SVT-AV1";
      tag = "v${finalAttrs.passthru.pins.svt-av1.version}";
      inherit (finalAttrs.passthru.pins.svt-av1) hash;
    };
    buildInputs = prevAttrs.buildInputs or [ ] ++ [ cpuinfo ];
    cmakeFlags = prevAttrs.cmakeFlags ++ [ (lib.cmakeFeature "USE_CPUINFO" "SYSTEM") ];
  });

  # minirtc uses the pre-1.33 asio API, so drop the newer asio compatibility patch
  websocketpp' = websocketpp.overrideAttrs (prevAttrs: {
    patches =
      lib.filter (patch: !lib.hasSuffix "boost-1.87-compat.patch" (toString patch)) prevAttrs.patches
      ++
        map
          (
            name: "${finalAttrs.src}/deps/submodules/minirtc/thirdparty/websocketpp/patches/${name}_0.8.2.patch"
          )
          [
            "cpp20_constructors"
            "tls_diagnostics"
            "proxy_handshake"
            "resolved_connect"
          ];
  });

  concurrentqueue = fetchFromGitHub {
    owner = "cameron314";
    repo = "concurrentqueue";
    tag = "v${finalAttrs.passthru.pins.concurrentqueue.version}";
    inherit (finalAttrs.passthru.pins.concurrentqueue) hash;
  };

  # Header-only, newer releases changed the TLS error API
  httplib =
    if finalAttrs.passthru.pins ? httplib then
      fetchFromGitHub {
        owner = "yhirose";
        repo = "cpp-httplib";
        tag = "v${finalAttrs.passthru.pins.httplib.version}";
        inherit (finalAttrs.passthru.pins.httplib) hash;
      }
    else
      null;

  tinyfiledialogs = fetchgit {
    url = "https://git.code.sf.net/p/tinyfiledialogs/code";
    inherit (finalAttrs.passthru.pins.tinyfiledialogs) rev hash;
  };
}
