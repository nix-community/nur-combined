{
  name = "mxc-bwrap";
  meta.timeout = 1800;

  imports = [ ./mxc-internet.nix ];

  nodes.machine =
    { mxc, pkgs, ... }:
    {
      virtualisation.memorySize = 2048;
      networking.firewall.enable = false;
      # The inbound default-deny test installs conntrack rules.
      boot.kernelModules = [ "nf_conntrack" ];

      # run_bwrap_filesystem_test.sh chowns to "$USER:$USER".
      users.users.alice = {
        isNormalUser = true;
        group = "alice";
        extraGroups = [ "wheel" ];
      };
      users.groups.alice = { };
      # Root-launched sandboxes map into a reserved range of root's, which must
      # not overlap any other allocation (alice's is auto-assigned).
      users.users.root = {
        subUidRanges = [
          {
            startUid = 10000000;
            count = 65536;
          }
        ];
        subGidRanges = [
          {
            startGid = 10000000;
            count = 65536;
          }
        ];
      };
      security.sudo.wheelNeedsPassword = false;

      environment.systemPackages = with pkgs; [
        mxc
        bubblewrap
        slirp4netns
        util-linux
        iptables
        iproute2
        python3
        procps
        wget
      ];
      # The package's patches only cover src/, so apply the test-script fixes
      # the scripts need here.
      environment.etc."mxc-src".source = pkgs.applyPatches {
        name = "mxc-src";
        inherit (mxc) src;
        patches = [
          # run_bwrap_dns_test.sh pins nsswitch.conf in its namespace, but
          # NixOS's glibc asks nscd first, which answers from the host.
          (pkgs.fetchpatch {
            url = "https://github.com/Skyb0rg007/mxc/commit/8b0a582f955261b3270dc20e7c9ac993ff1ea14b.patch";
            hash = "sha256-z2mw1L0umXCeLtSRt+sjH+WNSca2GsyVGDu7w0I9XUg=";
          })
          # The grant-alias test still expects grants spelled with ".." to
          # work, which lxc-exec has rejected since microsoft/mxc#1675.
          (pkgs.fetchpatch {
            url = "https://github.com/Skyb0rg007/mxc/commit/d7dc39f159e80a30e9d6b126926d0f26453eb05a.patch";
            hash = "sha256-IqZ96p6jVYBVRv8+E2wRpfj/y0/oPlmsxcOvomxynxw=";
          })
        ];
        postPatch = ''
          # The baseline-alias test needs /bin and /lib to be merged-usr
          # symlinks into /usr, which NixOS does not have, so it always skips.
          substituteInPlace tests/scripts/run_bwrap_all_tests.sh \
            --replace-fail '"Bubblewrap Root Lifetime") return 0 ;;' '"Bubblewrap Root Lifetime" | "Bubblewrap Baseline Aliases") return 0 ;;' \
            --replace-fail '["Bubblewrap Baseline Aliases"]="Bubblewrap baseline-alias test complete."' ""

          # The grant-alias test runs bwrap inside an outer bwrap that binds
          # only the FHS directories, where nothing on NixOS can execute.
          substituteInPlace tests/scripts/run_bwrap_grant_alias_test.sh \
            --replace-fail 'OUTER=(bwrap --unshare-pid' 'OUTER=(bwrap --ro-bind /nix/store /nix/store --unshare-pid'

          # lxc-exec starts bwrap with an empty environment, where nixpkgs'
          # bash finds no commands, so the orphan-reaping test's stub bwrap
          # needs sleep by store path.
          substituteInPlace tests/scripts/run_bwrap_network_proxy_test.sh \
            --replace-fail 'exec sleep 300' 'exec ${pkgs.coreutils}/bin/sleep 300'

          # The resolver-isolation test mounts over /run, which holds the system
          # profile: forget the commands bash already found there, and give the
          # workload python3 by store path, since the sandbox's default PATH
          # looks for it in the system profile too.
          substituteInPlace tests/scripts/run_bwrap_resolver_isolation_test.sh \
            --replace-fail 'RUN_MOUNTED=1' 'RUN_MOUNTED=1; hash -r' \
            --replace-fail '"commandLine": "python3 -c "' '"commandLine": shutil.which("python3") + " -c "'

          # The version-gate test mirrors lxc-exec's fallback directories, which
          # the package extends with NixOS's.
          substituteInPlace tests/scripts/run_bwrap_version_gate_test.sh \
            --replace-fail 'FALLBACK_DIRECTORIES=(' 'FALLBACK_DIRECTORIES=(/run/wrappers/bin /run/current-system/sw/bin '
        '';
      };
      # The unwrapped executable: run_bwrap_version_gate_test.sh controls which
      # bwrap is on PATH, which the wrapper's PATH prefix would override.
      environment.etc."mxc-libexec".source = "${mxc}/libexec/mxc";
      # run_bwrap_environment_test.sh hardcodes upstream's DEFAULT_PATH, which
      # the package replaces with one that works on NixOS.
      environment.etc."mxc-default-path".text = mxc.defaultSandboxPath;

      # Several configs run /bin/bash and /bin/sleep by absolute path, and the
      # firewall, DNS, root-lifetime and capability configs set an FHS-only PATH
      # for their probes.
      systemd.tmpfiles.rules = [
        "L+ /bin/bash - - - - ${pkgs.bash}/bin/bash"
        "L+ /bin/sleep - - - - ${pkgs.coreutils}/bin/sleep"
      ]
      ++ map (exe: "L+ /usr/bin/${baseNameOf exe} - - - - ${exe}") [
        "${pkgs.coreutils}/bin/cat"
        "${pkgs.coreutils}/bin/cut"
        "${pkgs.coreutils}/bin/id"
        "${pkgs.coreutils}/bin/readlink"
        "${pkgs.coreutils}/bin/timeout"
        "${pkgs.getent}/bin/getent"
        "${pkgs.python3}/bin/python3"
        "${pkgs.gnugrep}/bin/grep"
        "${pkgs.iptables}/bin/iptables"
      ];
    };

  testScript = ''
    start_all()
    internet.wait_for_unit("anchors.service")
    machine.wait_for_unit("multi-user.target")

    # The scripts expect a checkout with the binaries under src/target/release.
    # Link them by store path: the resolver-isolation test mounts over /etc and
    # /run.
    machine.succeed(
      "cp -rH --no-preserve=mode /etc/mxc-src /home/alice/mxc",
      "mkdir -p /home/alice/mxc/src/target/release",
      "ln -s $(readlink -f /etc/mxc-libexec/lxc-exec) $(readlink -f $(command -v unix-test-proxy)) /home/alice/mxc/src/target/release/",
      "sed -i \"s|^DEFAULT_PATH=.*|DEFAULT_PATH='$(cat /etc/mxc-default-path)'|\" /home/alice/mxc/tests/scripts/run_bwrap_environment_test.sh",
      "chown -R alice:alice /home/alice/mxc",
    )
    machine.succeed("timeout 5 bash -c 'exec 3<>/dev/tcp/1.1.1.1/443'")

    with subtest("inbound default-deny (root)"):
      # 77 means a prerequisite was missing; that must not pass.
      machine.succeed("bash /home/alice/mxc/tests/scripts/run_bwrap_inbound_deny_test.sh >&2")

    with subtest("identity rejection (root)"):
      machine.succeed("bash /home/alice/mxc/tests/scripts/run_bwrap_identity_rejection_test.sh >&2")

    with subtest("root lifetime (root)"):
      machine.succeed("bash /home/alice/mxc/tests/scripts/run_bwrap_root_lifetime_test.sh >&2")

    with subtest("unprivileged suite"):
      # Strict mode fails on a skipped prerequisite instead of passing. The
      # resolver-isolation test mounts over /run and the grant-alias test's
      # outer sandbox sees only /nix/store, both of which hide the system
      # profile on PATH; its store path, appended last, stays reachable in both.
      machine.succeed(
        "su -l alice -c 'PATH=$PATH:$(readlink -f /run/current-system/sw/bin) MXC_BWRAP_TESTS_REQUIRE_EXECUTION=1 bash mxc/tests/scripts/run_bwrap_all_tests.sh' >&2"
      )
  '';
}
