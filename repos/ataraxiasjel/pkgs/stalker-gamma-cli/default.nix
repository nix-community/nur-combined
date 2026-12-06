{
  lib,
  stdenv,
  buildDotnetModule,
  fetchFromGitHub,
  autoPatchelfHook,
  dotnetCorePackages,
  _7zz-rar,
  cacert,
  curl-impersonate-bin,
  icu,
  openssl,
  zlib,
  makeDesktopItem,
  copyDesktopItems,
  nix-update-script,
  _experimental-update-script-combinators,
  writeShellScript,
}:
let
  version = "1.50.0";

  src = fetchFromGitHub {
    owner = "FaithBeam";
    repo = "stalker-gamma-cli";
    rev = version;
    sha256 = "sha256-U5GcHZNvR6nDflobM1AyPL78a1w2KfriFDRtu2IDmPI=";
  };
in
{
  cli = buildDotnetModule {
    pname = "stalker-gamma-cli";
    inherit version src;

    projectFile = "stalker-gamma-cli/stalker-gamma-cli.csproj";
    nugetDeps = ./deps.json;

    dotnet-sdk = dotnetCorePackages.sdk_10_0;
    dotnet-runtime = dotnetCorePackages.runtime_10_0;

    dotnetInstallFlags = [ "-p:AssemblyVersion=1.0.0" ];
    executables = [ "stalker-gamma" ];

    # nixpkgs' curl-impersonate is too old for the targets the CLI asks for.
    runtimeDeps = [ curl-impersonate-bin ];

    nativeBuildInputs = [ copyDesktopItems ];

    makeWrapperArgs = [
      # Upstream prefers the bundled resources/7z.so and otherwise looks in
      # /usr/lib/7zip/7z.so and friends, which don't exist in a Nix closure.
      # --set-default keeps the documented user override working.
      "--set-default"
      "STALKER_GAMMA_7Z_PATH"
      "${_7zz-rar.lib}/lib/7z.so"
      # LibCurlImpersonate resolves cacert.pem next to the executable and falls
      # back to /etc/ssl/...; point the .NET runtime at the Nix bundle too.
      "--set-default"
      "SSL_CERT_FILE"
      "${cacert}/etc/ssl/certs/ca-bundle.crt"
    ];

    postPatch = ''
      # Upstream sets PublishAot=true globally in Directory.Build.props; the
      # CLI is not AOT-compatible, so drop it.
      sed -i -e '/<PublishAot>true<\/PublishAot>/d' Directory.Build.props
    '';

    postInstall = ''
      # CaBundle.Resolve() checks for cacert.pem next to the executable before
      # falling back to the system's CA bundle paths.
      ln -sf ${cacert}/etc/ssl/certs/ca-bundle.crt $out/lib/stalker-gamma-cli/cacert.pem
      mkdir -p $out/share/icons/hicolor/256x256/apps
      cp $src/build/linux/stalker-gamma.AppDir/stalker-gamma.png $out/share/icons/hicolor/256x256/apps/stalker-gamma.png
    '';

    desktopItems = [
      (makeDesktopItem {
        name = "stalker-gamma";
        desktopName = "Stalker GAMMA";
        genericName = "Stalker GAMMA";
        exec = "stalker-gamma";
        icon = "stalker-gamma";
        categories = [ "Utility" ];
        type = "Application";
        terminal = true;
      })
    ];

    passthru.updateScript = _experimental-update-script-combinators.sequence [
      (nix-update-script {
        extraArgs = [
          "--flake"
          "stalker-gamma-cli"
        ];
      })
      # nix-update only regenerates the deps file of the attr it runs on; the
      # explicit path is needed on a clean tree (baked default -> store copy).
      (writeShellScript "stalker-gamma-server-update-nuget-deps" ''
        script="$(nix build .#stalker-gamma-server.fetch-deps --no-link --print-out-paths)"
        exec "$script" "$PWD/pkgs/stalker-gamma-cli/server-deps.json"
      '')
    ];

    meta = {
      description = "A CLI to install Stalker GAMMA";
      homepage = "https://github.com/FaithBeam/stalker-gamma-cli";
      license = lib.licenses.gpl3Plus;
      maintainers = [ lib.maintainers.ataraxiasjel ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      mainProgram = "stalker-gamma";
    };
  };

  server = buildDotnetModule {
    pname = "stalker-gamma-server";
    inherit version src;

    projectFile = "stalker-gamma-cli-server/stalker-gamma-cli-server.csproj";
    nugetDeps = ./server-deps.json;

    dotnet-sdk = dotnetCorePackages.sdk_10_0;
    dotnet-runtime = dotnetCorePackages.aspnetcore_10_0;

    # Upstream publishes a self-contained single-file binary; build a
    # framework-dependent one instead so the dotnet
    # runtime comes from the wrapper's closure.
    postPatch = ''
      substituteInPlace stalker-gamma-cli-server/stalker-gamma-cli-server.csproj \
        --replace-fail '<PublishSingleFile>true</PublishSingleFile>' '<PublishSingleFile>false</PublishSingleFile>' \
        --replace-fail '<SelfContained>true</SelfContained>' '<SelfContained>false</SelfContained>'
    '';

    executables = [ "stalker-gamma-server" ];

    # The Microsoft.Playwright nuget ships a prebuilt node binary
    # (.playwright/node/<rid>/node) that the driver spawns at runtime;
    # autoPatchelfHook points it at the nix store.
    nativeBuildInputs = [ autoPatchelfHook ];

    buildInputs = [
      stdenv.cc.cc.lib
      icu
      openssl
      zlib
    ];

    passthru.updateScript = _experimental-update-script-combinators.sequence [
      (nix-update-script {
        extraArgs = [
          "--flake"
          "stalker-gamma-server"
        ];
      })
      (writeShellScript "stalker-gamma-cli-update-nuget-deps" ''
        script="$(nix build .#stalker-gamma-cli.fetch-deps --no-link --print-out-paths)"
        exec "$script" "$PWD/pkgs/stalker-gamma-cli/deps.json"
      '')
    ];

    meta = {
      description = "Local server solving ModDB Cloudflare challenges for stalker-gamma-cli via a Camoufox browser container";
      longDescription = ''
        Companion server for stalker-gamma-cli (--stalker-gamma-server-url).
        Requires a running Docker daemon: on first start it pulls the
        faithbeam/stalker-gamma-camoufox-server image (~850 MB) and runs the
        Camoufox browser in a container. Listens on http://localhost:5000
        (/livez, /readyz, /navigate).
      '';
      homepage = "https://github.com/FaithBeam/stalker-gamma-cli";
      license = lib.licenses.gpl3Plus;
      maintainers = [ lib.maintainers.ataraxiasjel ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      mainProgram = "stalker-gamma-server";
    };
  };
}
