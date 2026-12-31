{
  callPackage,
  symlinkJoin,
  replaceVarsWith,
  runCommand,
  procps,
  uci,
  busybox,
  address,
  upstream,
}:

let
  ubus = callPackage ./ubus.nix { };
  supervisor = callPackage ./supervisor.nix { };
  network = callPackage ./network.nix { inherit busybox address upstream; };

  wrapper =
    name: source: program:
    replaceVarsWith {
      inherit name;
      src = source;
      dir = "bin";
      isExecutable = true;
      replacements.${name} = program;
      # Resolve /bin/sh against the service's BusyBox mount.
      dontPatchShebangs = true;
    };

  tools = {
    applets = callPackage ./applets.nix { inherit busybox; };
    iptables = callPackage ./iptables.nix { };
    ps = wrapper "ps" ./ps.sh "${procps}/bin/ps";
    uci = wrapper "uci" ./uci.sh "${uci}/bin/uci";
  };

  # tmpfiles copies this tree to /run. Preserve real files and relative
  # applet links so the service's private /bin stays off the 9p store.
  acceleratedTools =
    runCommand "leigod-accelerated-tools"
      {
        passthru = tools;
        paths = builtins.attrValues tools;
      }
      ''
        mkdir -p "$out/bin"
        for tool in $paths; do
          cp -r "$tool/bin/." "$out/bin/"
        done
      '';
in
symlinkJoin {
  name = "leigod-guest";
  paths = [
    supervisor
    network
  ];
  passthru = {
    inherit
      supervisor
      network
      ubus
      acceleratedTools
      ;
  };
}
