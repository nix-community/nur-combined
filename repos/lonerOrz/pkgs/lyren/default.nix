{
  lib,
  stdenv,
  stdenvNoCC,
  fetchFromGitHub,
  callPackage,
  cmake,
  ninja,
  pkg-config,
  wayland-scanner,
  wayland-protocols,
  shaderc,
  vulkan-headers,
  doctest,
  curl,
  flac,
  fontconfig,
  freetype,
  giflib,
  harfbuzz,
  fdk_aac,
  libjpeg_turbo,
  libogg,
  pipewire,
  libpng,
  libvorbis,
  libwebp,
  libxkbcommon,
  mpg123,
  openssl,
  opus,
  qrencode,
  sqlite,
  systemd,
  taglib,
  vulkan-loader,
  wayland,
  zlib,
}:

let
  current = lib.trivial.importJSON ./version.json;

  dep =
    {
      owner,
      repo,
      rev,
      hash,
    }:
    fetchFromGitHub {
      name = "${repo}-src";
      inherit
        owner
        repo
        rev
        hash
        ;
    };

  deps = {
    glaze = dep {
      owner = "stephenberry";
      repo = "glaze";
      rev = current.glaze-rev;
      hash = current.glaze-hash;
    };
    nanosvg = dep {
      owner = "memononen";
      repo = "nanosvg";
      rev = current.nanosvg-rev;
      hash = current.nanosvg-hash;
    };
    nexus = dep {
      owner = "huxint";
      repo = "nexus";
      rev = current.nexus-rev;
      hash = current.nexus-hash;
    };
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "lyren";
  version = current.version;

  src = fetchFromGitHub {
    owner = "huxint";
    repo = "lyren";
    tag = "v${finalAttrs.version}";
    hash = current.hash;
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    wayland-scanner
    wayland-protocols
    shaderc
    vulkan-headers
    doctest
  ];

  buildInputs = [
    curl
    flac
    fontconfig
    freetype
    giflib
    harfbuzz
    fdk_aac
    libjpeg_turbo
    libogg
    pipewire
    libpng
    libvorbis
    libwebp
    libxkbcommon
    mpg123
    openssl
    opus
    qrencode
    sqlite
    systemd
    taglib
    vulkan-loader
    wayland
    zlib
  ];

  cmakeFlags = [
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_GLAZE" "${deps.glaze}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_NANOSVG" "${deps.nanosvg}")
    (lib.cmakeFeature "FETCHCONTENT_SOURCE_DIR_NEXUS" "${deps.nexus}")
    (lib.cmakeBool "LYREN_LTO" false)
    (lib.cmakeBool "LYREN_NATIVE" false)
  ];

  # Some tray bars only use the menu published by the app; upstream publishes a placeholder
  # instead of a real menu, so they show no items.
  postPatch = ''
    substituteInPlace src/app/app.cpp \
      --replace-fail "std::move(icon), !display_.layer_shell);" "std::move(icon), true);"
  '';

  # Tests need a local HTTP server, fonts and dbus-run-session, which are
  # unavailable in the Nix sandbox.
  doCheck = false;

  passthru.updateScript = callPackage ../../utils/update.nix {
    pname = "lyren";
    versionFile = "pkgs/lyren/version.json";
    updateMethod = "auto";
    fetchMetaCommand = "${lib.getExe (
      callPackage ../../utils/json.nix {
        preScript = ''
          set -euo pipefail
          export PATH="${lib.makeBinPath [ curl ]}:$PATH"

          AUTH_HEADER=()
          [ -n "''${GITHUB_TOKEN:-}" ] && AUTH_HEADER=(-H "Authorization: Bearer $GITHUB_TOKEN")

          VERSION=$(
            curl -fsSL "''${AUTH_HEADER[@]}" \
              https://api.github.com/repos/huxint/lyren/releases/latest |
              jq -er '.tag_name | ltrimstr("v")'
          )

          DEPS_CMAKE=$(
            curl -fsSL "''${AUTH_HEADER[@]}" \
              "https://raw.githubusercontent.com/huxint/lyren/v''${VERSION}/cmake/Deps.cmake"
          )


          DEPS_JSON=$(
            printf '%s\n' "$DEPS_CMAKE" | gawk '
              /FetchContent_Declare\(/ { in_block = 1; name = ""; url = ""; next }
              in_block && /^[[:space:]]*[a-z]+[[:space:]]*$/ && name == "" {
                name = $1; next
              }
              in_block && /^[[:space:]]*URL[[:space:]]+https:/ {
                url = $2
                sub(/^https:\/\/github\.com\/[^/]+\/[^/]+\/(archive\/refs\/tags\/|archive\/)/, "", url)
                sub(/\.tar\.gz$/, "", url)
                printf "%s-rev=%s\n", name, url
                in_block = 0
              }
            ' | jq -Rs '
              split("\n") | map(select(length > 0)) | map(split("=") | {key: .[0], value: .[1]}) | from_entries
            '
          )

          for name in glaze nanosvg nexus; do
            jq -e --arg n "$name" '.[$n + "-rev"]' <<<"$DEPS_JSON" >/dev/null || {
              echo "Failed to parse $name from cmake/Deps.cmake" >&2
              exit 1
            }
          done
        '';
        commands = {
          version = "printf '%s\n' \"$VERSION\"";
          "glaze-rev" = "jq -er '.[\"glaze-rev\"]' <<<\"$DEPS_JSON\"";
          "nanosvg-rev" = "jq -er '.[\"nanosvg-rev\"]' <<<\"$DEPS_JSON\"";
          "nexus-rev" = "jq -er '.[\"nexus-rev\"]' <<<\"$DEPS_JSON\"";
        };
      }
    )}";
  };

  meta = {
    description = "Lightweight Wayland music player built with C++26, Vulkan and PipeWire";
    homepage = "https://github.com/huxint/lyren";
    changelog = "https://github.com/huxint/lyren/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "lyren";
    maintainers = with lib.maintainers; [ lonerOrz ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };
})
