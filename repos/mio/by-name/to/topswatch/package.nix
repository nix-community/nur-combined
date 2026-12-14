{
  lib,
  buildGoModule,
  fetchFromGitHub,
  writeShellApplication,
  nix-update,
}:

buildGoModule {
  pname = "topswatch";
  version = "0-unstable-2026-10-21";

  src = fetchFromGitHub {
    owner = "scottmbaker";
    repo = "topswatch";
    rev = "bfd355cd581df7877a306fa9a6356406e7859a6a";
    hash = "sha256-T/jw/lFmUfGGI36s1MrraVwCJWmG3rht0ubsqdvi1a0=";
  };

  vendorHash = "sha256-kEt6jSNv4tU+LTziY3WrPQDtTrLkRmTU8NwmsPeGcaI=";

  # Upstream has two binaries. Only the daemon is built here: the desktop
  # viewer (cmd/topswatch-gui) needs the `gui` build tag plus Fyne's cgo and
  # OpenGL/X11/Wayland dependencies. Without the tag that directory is a stub.
  subPackages = [ "cmd/topswatch" ];

  ldflags = [
    "-s"
    "-w"
  ];

  passthru.updateScript = writeShellApplication {
    name = "update-topswatch";
    runtimeInputs = [ nix-update ];
    text = ''
      # Upstream has no release tags: track master and keep the
      # 0-unstable-<date> version form.
      exec nix-update --flake --version=branch=master topswatch "$@"
    '';
  };

  meta = {
    description = "Web dashboard and Prometheus exporter for watching Intel NPU and GPU metrics";
    longDescription = ''
      Hardware telemetry monitor for Edge AI devices. Reads CPU, GPU and NPU
      metrics from sysfs, hwmon, Intel PMT, RAPL and perf_event_open, and
      serves a web dashboard, a Prometheus endpoint, a terminal dashboard
      (--tui) and one-shot text output. Linux only.
    '';
    homepage = "https://github.com/scottmbaker/topswatch";
    mainProgram = "topswatch";
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    # Upstream ships no LICENSE file and declares no license in the README.
    license = lib.licenses.unfree;
    platforms = lib.platforms.linux;
    maintainers = [ ];
  };
}
