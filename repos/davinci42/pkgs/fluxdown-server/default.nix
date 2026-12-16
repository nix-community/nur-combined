{
  lib,
  stdenvNoCC,
  fetchGithubRelease,
  writeShellApplication,
  python3,
  nix-update,
  nix,
  gh,
  git,
}:
stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    release = fetchGithubRelease {
      owner = "zerx-lab";
      repo = "FluxDown";
      tag = "v${finalAttrs.version}";
      assets = {
        x86_64-linux = {
          asset = "FluxDown-Server-${finalAttrs.version}-linux-x64.tar.gz";
          hash = "sha256-O6vqqeY3iA/P37vjw0E1FEMVmRSeRwlOhTIJm/1uKG4=";
        };
        aarch64-linux = {
          asset = "FluxDown-Server-${finalAttrs.version}-linux-arm64.tar.gz";
          hash = "sha256-FPnukpk2qRqvaY70VdT/pp1M13RvJVBELvUuLjRyoV4=";
        };
      };
    };
  in
  {
    pname = "fluxdown-server";
    version = "0.6.14";

    inherit (release) src;

    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 fluxdown-agent fluxdownd -t "$out/bin"
      runHook postInstall
    '';

    doInstallCheck = true;
    nativeInstallCheckInputs = [
      (python3.withPackages (packages: [ packages.websocket-client ]))
    ];
    installCheckPhase = ''
      runHook preInstallCheck
      python3 - "$out/bin/fluxdown-agent" ${../../modules/fluxdown-configure.py} ${./settings-schema.json} << 'EOF'
      import os, socket, subprocess, sys, tempfile

      agent, configure, schema = sys.argv[1:4]
      with socket.socket() as sock:
          sock.bind(("127.0.0.1", 0))
          port = sock.getsockname()[1]
      with tempfile.TemporaryDirectory(prefix="fluxdown-check-") as tmp:
          settings = f"{tmp}/settings.json"
          open(settings, "w").write('{"max_concurrent_tasks": 3}')
          env = os.environ | {
              "HOME": tmp,
              "FLUXDOWN_BIND": f"127.0.0.1:{port}",
              "FLUXDOWN_DATA_DIR": f"{tmp}/state",
              "FLUXDOWN_SAVE_DIR": f"{tmp}/state/downloads",
              "FLUXDOWN_ANALYTICS": "false",
              "FLUXDOWN_MDNS": "false",
          }
          proc = subprocess.Popen([agent, "--server"], env=env, stdout=subprocess.DEVNULL)
          try:
              subprocess.run([sys.executable, configure, settings, schema], env=env, check=True)
          finally:
              proc.terminate()
              proc.wait(timeout=10)
      EOF
      runHook postInstallCheck
    '';

    passthru = release.passthru // {
      updateScript = lib.getExe (writeShellApplication {
        name = "update-fluxdown-server";
        runtimeInputs = [
          python3
          nix-update
          nix
          gh
          git
        ];
        text = ''
          exec python3 pkgs/fluxdown-server/update.py "$@"
        '';
      });
    };

    meta = {
      description = "Multi-protocol download server with an embedded Web UI";
      homepage = "https://github.com/zerx-lab/FluxDown";
      license = lib.licenses.agpl3Only;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      inherit (release) platforms;
      mainProgram = "fluxdown-agent";
    };
  }
)
