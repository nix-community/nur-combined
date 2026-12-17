{
  lib,
  fetchFromGitHub,
  python3Packages,
  dnsmasq,
  android-tools,
  coreutils,
  e2fsprogs,
  gawk,
  getent,
  gnused,
  gobject-introspection,
  fuse2fs,
  fuse-overlayfs,
  fuse3,
  gtk3,
  kmod,
  lxc,
  iproute2,
  iptables,
  nftables,
  util-linux,
  wrapGAppsHook3,
  wl-clipboard,
  runtimeShell,
  nix-update-script,
  callPackage,
  pkgsStatic,
  python3,
  withNftables ? true,
  withNvidia ? false,
}:

# miodroid: a fork of waydroid designed to coexist alongside an upstream
# waydroid installation. All paths, D-Bus names, systemd service names and
# the LXC container name are scoped to "miodroid" / "miodro" so the two
# can run simultaneously without conflicts.
#
# Patch series (`patches` below, all written against upstream waydroid 1.6.3):
#   0004 – Android 13-16 / LineageOS 20-23 vendor detection
#           upstream PR: https://github.com/waydroid/waydroid/pull/2393
#   0005 – multi-instance support (--instance / -I)
#           upstream PR: https://github.com/waydroid/waydroid/pull/1990
#   0006 – rootless container manager
#
#   0007 – experimental rootless mode: per-user fuse mounts, idmap, image growth
#
# The rebrand is not a patch: 0004-0006 stay valid only because they apply to
# pristine upstream code, so the waydroid -> miodroid substitutions happen in
# postPatch *after* they are applied.  0007 edits the rebranded code (miodroid
# paths, the multi-instance helpers) and therefore runs at the very end of
# postPatch instead of in the list above.
#
# postPatch is deliberately merciless: the whitespace-free `grep -q` at the end
# of each rebrand block fails the build when upstream changes the line a rule
# depends on.  Do not "fix" a failure by adding --fuzz back to patchFlags; a
# hunk that does not apply exactly is a hunk that silently disappears.
#
# Community Android 16 images:  miodroid init -c <system> -v <vendor> -r lineage
# See: https://github.com/supechicken/waydroid-builds

let
  rootlessInit = pkgsStatic.stdenv.mkDerivation {
    pname = "miodroid-rootless-init";
    version = "1";
    src = ./rootless-init.c;
    dontUnpack = true;
    buildPhase = "$CC -std=c11 -D_GNU_SOURCE -Os -Wall -Wextra -Werror -static $src -o miodroid-rootless-init";
    installPhase = "install -Dm755 miodroid-rootless-init $out/bin/miodroid-rootless-init";
  };
  nvidiaStack = if withNvidia then callPackage ./nvidia.nix { } else null;
in
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "miodroid";
  version = "1.6.3";
  pyproject = false;

  src = fetchFromGitHub {
    owner = "waydroid";
    repo = "waydroid";
    tag = finalAttrs.version;
    hash = "sha256-1YYNSqIW+0vkCRZ+vemqu0CXhU6aOGvpMzdswvlAc84=";
  };
  patches = [
    ./patches/0004-android16-vendor-detection.patch
    ./patches/0005-multi-instance-support.patch
    ./patches/0006-rootless-container-manager.patch
    ./patches/0007-rootless-mode.patch
  ];
  patchFlags = [ "-p1" ];

  postPatch = ''
          # ── Rebrand waydroid → miodroid (was patches 0001-0003) ───────────────
          #
          # Use sed across the whole tree to avoid per-file failures.
          # Order matters: rename more-specific strings first.

          # Rebrand patch 0005 after applying it, without touching Android props.
          substituteInPlace tools/helpers/instance.py \
            --replace-fail 'from tools.helpers.arguments import arguments' \
              ""
          sed -i '1i import os' tools/helpers/instance.py
          sed -i '/import tools.helpers.dbus/d' tools/helpers/__init__.py
          sed -i '/helpers.dbus.setup_policy(args)/d' tools/actions/initializer.py
          substituteInPlace tools/helpers/instance.py \
            --replace-fail 'INSTANCE_NAME = arguments("").instance' \
              'INSTANCE_NAME = os.environ.get("MIODROID_INSTANCE", "")'
          sed -i 's/id\.waydro/id.miodro/g' \
            tools/helpers/instance.py tools/helpers/ipc.py \
            tools/actions/session_manager.py
          sed -i 's/waydroid/miodroid/g' tools/helpers/instance.py
          substituteInPlace tools/helpers/instance.py \
            --replace-fail \
              'return f"/var/lib/miodroid{get_suffix()}"' \
              'return os.environ.get("MIODROID_WORK", f"/var/lib/miodroid{get_suffix()}")'
          substituteInPlace tools/config/__init__.py \
            --replace-fail \
              'defaults["images_path"] = defaults["work"] + "/images"' \
              'defaults["images_path"] = defaults["work"] + "/images"'
          sed -i 's|/waydroid{instance_suffix}|/miodroid{instance_suffix}|' \
            tools/config/__init__.py

          # cfg["waydroid"] section key in Python  →  cfg["miodroid"]
          find . -name "*.py" -exec sed -i \
            -e 's/cfg\["waydroid"\]/cfg["miodroid"]/g' \
            -e "s/cfg\['waydroid'\]/cfg['miodroid']/g" \
            {} +
          find data/configs -type f -exec sed -i \
            -e 's|/var/lib/waydroid|/var/lib/miodroid|g' \
            -e 's|/lxc/waydroid|/lxc/miodroid|g' \
            -e 's|waydroid\.seccomp|miodroid.seccomp|g' \
            -e 's|waydroid0|miodroid0|g' \
            -e 's|waydroid|miodroid|g' \
            {} +

          # D-Bus name (id.waydro → id.miodro)
          find . \( -name "*.conf" -o -name "*.service" -o -name "*.policy" -o -name "*.py" \) \
            -exec sed -i 's/id\.waydro\.Container/id.miodro.Container/g' {} +

          # systemd / D-Bus exec paths
          find . \( -name "*.service" -o -name "*.conf" \) \
            -exec sed -i \
              -e 's|/usr/bin/waydroid|/usr/bin/miodroid|g' \
              -e 's/waydroid-container\.service/miodroid-container.service/g' \
            {} +

          # Internal work-dir paths and filenames
          find . \( -name "*.py" -o -name "*.sh" -o -name "Makefile" \) \
            -exec sed -i \
              -e 's|/var/lib/waydroid|/var/lib/miodroid|g' \
              -e 's|/etc/waydroid-extra|/etc/miodroid-extra|g' \
              -e 's|/usr/share/waydroid-extra|/usr/share/miodroid-extra|g' \
              -e 's|/lxc/waydroid|/lxc/miodroid|g' \
              -e 's|+ "/waydroid"|+ "/miodroid"|g' \
              -e 's|/waydroid\.cfg|/miodroid.cfg|g' \
              -e 's|/waydroid\.log|/miodroid.log|g' \
              -e 's|waydroid_base\.prop|miodroid_base.prop|g' \
              -e 's|waydroid\.seccomp|miodroid.seccomp|g' \
              -e 's|"lxc-waydroid"|"lxc-miodroid"|g' \
              -e 's|"-n", "waydroid"|"-n", "miodroid"|g' \
              -e 's|waydroid0|miodroid0|g' \
              -e 's|waydroid_|miodroid_|g' \
              -e 's|"waydroid\.cfg"|"miodroid.cfg"|g' \
              -e 's|waydroid-bugreport|miodroid-bugreport|g' \
              -e 's|glob("waydroid\.|glob("miodroid.|g' \
              -e "s|glob('waydroid\\.|glob('miodroid.|g" \
            {} +

          # Desktop category shared by the entries below, the menu that groups
          # them and every per-app entry tools/services/user_manager.py writes.
          find . \( -name "*.py" -o -name "*.menu" -o -name "*.desktop" \) \
            -exec sed -i 's/X-WayDroid-App/X-Miodroid-App/g' {} +

          # CLI/user-facing text in Python
          find . -name "*.py" -exec sed -i \
            -e 's/prog="waydroid"/prog="miodroid"/g' \
            -e 's/run "waydroid/run "miodroid/g' \
            -e 's/Waydroid is not initialized/Miodroid is not initialized/g' \
            -e 's/WayDroid container is/Miodroid container is/g' \
            -e "s/\"Run waydroid/\"Run miodroid/g" \
            -e 's/set_icon_name("waydroid")/set_icon_name("miodroid")/g' \
            -e 's/f"waydroid app /f"miodroid app /g' \
            -e 's/f"waydroid\.{/f"miodroid.{/g' \
            -e 's/f"waydroid\.{appInfo/f"miodroid.{appInfo/g' \
            {} +

          # Version string bump
          sed -i 's/version = "${finalAttrs.version}"/version = "${finalAttrs.version}+miodroid1"/' \
            tools/config/__init__.py

          # Config INI section header  [waydroid] → [miodroid]  (in load.py only)
          sed -i \
            -e 's/"waydroid" not in cfg/"miodroid" not in cfg/g' \
            -e 's/cfg\["waydroid"\] = {}/cfg["miodroid"] = {}/g' \
            tools/config/load.py

          # OTA servers use the upstream waydroid_<arch> path as a protocol
          # identifier; it is not a local name and must remain unchanged.
          substituteInPlace tools/actions/initializer.py \
            --replace-fail '"/miodroid_"' '"/waydroid_"'
          substituteInPlace tools/actions/container_manager.py \
            --replace-fail 'tools.config.defaults["lxc"] + "/waydroid/config"' \
            'tools.config.defaults["lxc"] + "/miodroid/config"'

          # Rename D-Bus files
          mv dbus/id.waydro.Container.conf    dbus/id.miodro.Container.conf
          mv dbus/id.waydro.Container.service dbus/id.miodro.Container.service
          [ -f dbus/id.waydro.Container.policy ] && \
            mv dbus/id.waydro.Container.policy dbus/id.miodro.Container.policy || true

          # Rename and update systemd service
          mv systemd/waydroid-container.service systemd/miodroid-container.service
          sed -i 's/Description=Waydroid Container/Description=Miodroid Container/' \
            systemd/miodroid-container.service

          # Note: do NOT bind-mount /dev/dma_heap itself with default create=file
          # (it is a directory; lxc.py already binds /dev/dma_heap/* and LXC creates
          # the parent directory automatically).

          # The Waydroid images pre-create the container mount points, so upstream
          # mounts tmpfs over them without creating anything.  A stock Android image
          # (our Robotnix LineageOS build included) has no /mnt_extra, /var or /run
          # at all, and LXC refuses to start the container when a mount target does
          # not exist.  Create the mount points instead of depending on the image.
          substituteInPlace tools/helpers/lxc.py \
            --replace-fail '"mnt_extra", "tmpfs", "nodev 0 0"' '"mnt_extra", "tmpfs", "nodev,create=dir 0 0"' \
            --replace-fail '"tmp", "tmpfs", "nodev 0 0"' '"tmp", "tmpfs", "nodev,create=dir 0 0"' \
            --replace-fail '"var", "tmpfs", "nodev 0 0"' '"var", "tmpfs", "nodev,create=dir 0 0"' \
            --replace-fail '"run", "tmpfs", "nodev 0 0"' '"run", "tmpfs", "nodev,create=dir 0 0"'

          # Rename Makefile: lib dir, binary symlink, icon, dbus files, apparmor, service
          sed -i \
            -e 's|lib/waydroid|lib/miodroid|g' \
            -e 's|WAYDROID_DIR|MIODROID_DIR|g' \
            -e 's|\$(INSTALL_BIN_DIR)/waydroid$|\$(INSTALL_BIN_DIR)/miodroid|' \
            -e 's|apps/waydroid\.png|apps/miodroid.png|g' \
            -e 's|id\.waydro\.Container|id.miodro.Container|g' \
            -e 's|waydroid-container\.service|miodroid-container.service|g' \
            -e 's|lxc-waydroid|lxc-miodroid|g' \
            Makefile

          # AppArmor profile rename
          mv data/configs/apparmor_profiles/lxc-waydroid \
             data/configs/apparmor_profiles/lxc-miodroid
          sed -i 's/lxc-waydroid/lxc-miodroid/g' \
            data/configs/apparmor_profiles/lxc-miodroid || true

          # The LXC configuration uses the rebranded seccomp filename.
          mv data/configs/waydroid.seccomp data/configs/miodroid.seccomp
          mv data/configs/waydroid-binder.rc data/configs/miodroid-binder.rc
          # In rootless containers, ueventd crashes due to lack of global permissions and
          # bpfloader fails without initial-namespace CAP_BPF. Both are overridden in
          # miodroid-binder.rc with oneshot stubs so they do not trigger fatal reboots.

          find . \( -name "*.py" -o -name "*.sh" -o -name "Makefile" \) -exec sed -i \
            -e 's|waydroid-binder|miodroid-binder|g' \
            {} +

          # If the host has no /dev/binder (e.g. rootless container with its own private binderfs),
          # skip starting host-side binder services (user_manager, clipboard, notifications) so they
          # don't spin in a busy-loop failing to open /dev/binder.
          python3 -c '
    path = "tools/actions/session_manager.py"
    with open(path) as f:
        c = f.read()
    target = """    services.user_manager.start(args, session, unlocked_cb)
        services.clipboard_manager.start(args)
        services.notification_manager.start(args, session)"""
    repl = """    if os.path.exists("/dev/" + getattr(args, "BINDER_DRIVER", "binder")):
            services.user_manager.start(args, session, unlocked_cb)
            services.clipboard_manager.start(args)
            services.notification_manager.start(args, session)
        else:
            logging.warning("Binder device not present on host; skipping binder-dependent desktop integration")
            if unlocked_cb:
                unlocked_cb()"""
    assert target in c, "target block not found in session_manager.py"
    with open(path, "w") as f:
        f.write(c.replace(target, repl))

    path = "tools/actions/container_manager.py"
    with open(path) as f:
        c = f.read()
    target = "    services.hardware_manager.start(args)"
    repl = """    if os.path.exists("/dev/" + getattr(args, "BINDER_DRIVER", "binder")):
            services.hardware_manager.start(args)"""
    assert target in c, "target block not found in container_manager.py"
    with open(path, "w") as f:
        f.write(c.replace(target, repl))

    path = "tools/services/hardware_manager.py"
    with open(path) as f:
        c = f.read()
    target = """    def service_thread():
            while not stopping:
                IHardware.add_service(
                    args, enableNFC, enableBluetooth, suspend, reboot, upgrade, shutdownRequest)"""
    repl = """    def service_thread():
            while not stopping:
                IHardware.add_service(
                    args, enableNFC, enableBluetooth, suspend, reboot, upgrade, shutdownRequest)
                time.sleep(1)"""
    assert target in c, "target block not found in hardware_manager.py"
    with open(path, "w") as f:
        f.write(c.replace(target, repl))

    path = "tools/actions/session_manager.py"
    with open(path) as f:
        c = f.read()
    wl_target = "    if not os.path.exists(wayland_socket_path):"
    wl_repl = """    if os.path.exists(wayland_socket_path):
            try:
                os.chmod(wayland_socket_path, 0o777)
            except OSError:
                pass
        if not os.path.exists(wayland_socket_path):"""
    assert wl_target in c, "wl_target not found in session_manager.py"
    c = c.replace(wl_target, wl_repl, 1)

    pulse_target = "    miodroid_data = session[\"miodroid_data\"]"
    pulse_repl = """    pulse_socket = os.path.join(session.get("pulse_runtime_path", ""), "native")
        if os.path.exists(pulse_socket):
            try:
                os.chmod(pulse_socket, 0o777)
            except OSError:
                pass
        miodroid_data = session["miodroid_data"]"""
    assert pulse_target in c, "pulse_target not found in session_manager.py"
    c = c.replace(pulse_target, pulse_repl, 1)
    with open(path, "w") as f:
        f.write(c)

    path = "tools/helpers/lxc.py"
    with open(path) as f:
        c = f.read()
    lxc_target = """    # Make sure XDG_RUNTIME_DIR exists
        if not make_entry("tmpfs", tools.config.defaults["container_xdg_runtime_dir"], options="create=dir 0 0"):
            raise OSError("Failed to create XDG_RUNTIME_DIR mount point")

        wayland_host_socket = os.path.realpath(os.path.join(session["xdg_runtime_dir"], session["wayland_display"]))
        wayland_container_socket = os.path.realpath(os.path.join(tools.config.defaults["container_xdg_runtime_dir"], tools.config.defaults["container_wayland_display"]))
        if not make_entry(wayland_host_socket, wayland_container_socket[1:]):
            raise OSError("Failed to bind Wayland socket")

        # Make sure PULSE_RUNTIME_DIR exists
        pulse_host_socket = os.path.join(session["pulse_runtime_path"], "native")
        pulse_container_socket = os.path.join(tools.config.defaults["container_pulse_runtime_path"], "native")
        make_entry(pulse_host_socket, pulse_container_socket[1:])"""
    lxc_repl = """    # Make sure XDG_RUNTIME_DIR exists
        if not make_entry("tmpfs", tools.config.defaults["container_xdg_runtime_dir"].lstrip("/"), "tmpfs", "mode=0777,create=dir 0 0"):
            raise OSError("Failed to create XDG_RUNTIME_DIR mount point")

        wayland_host_socket = os.path.realpath(os.path.join(session["xdg_runtime_dir"], session["wayland_display"]))
        wayland_container_socket = os.path.realpath(os.path.join(tools.config.defaults["container_xdg_runtime_dir"], tools.config.defaults["container_wayland_display"]))
        if not make_entry(wayland_host_socket, wayland_container_socket[1:], options="bind,create=file 0 0"):
            raise OSError("Failed to bind Wayland socket")

        # Make sure PULSE_RUNTIME_DIR exists
        pulse_host_socket = os.path.join(session["pulse_runtime_path"], "native")
        pulse_container_socket = os.path.join(tools.config.defaults["container_pulse_runtime_path"], "native")
        if os.path.exists(pulse_host_socket):
            make_entry("tmpfs", tools.config.defaults["container_pulse_runtime_path"].lstrip("/"), "tmpfs", "mode=0777,create=dir 0 0")
            make_entry(pulse_host_socket, pulse_container_socket[1:], options="bind,create=file,optional 0 0")"""
    assert lxc_target in c, "lxc_target not found in lxc.py"
    c = c.replace(lxc_target, lxc_repl, 1)
    with open(path, "w") as f:
        f.write(c)
    '


          # ── Multi-instance names (patch 0005) ─────────────────────────────────
          #
          # 0005 builds the per-instance interface and runtime directory from
          # "waydroid-", which none of the rules above catch.  The interface name
          # must be exactly what instance.get_inet_name() writes into the LXC
          # config, otherwise waydroid-net.sh takes its "bailing out" path and a
          # named instance never gets a bridge, NAT or DHCP.  The runtime
          # directory is shared with upstream Waydroid otherwise, which defeats
          # the point of the fork.
          sed -i \
            -e 's|iface_name="waydroid-''${WAYDROID_INSTANCE}"|iface_name="miodroid0-''${MIODROID_INSTANCE}"|' \
            -e 's|/run/waydroid-|/run/miodroid-|g' \
            -e 's|waydroid-net|miodroid-net|g' \
            data/scripts/waydroid-net.sh
          mv data/scripts/waydroid-net.sh data/scripts/miodroid-net.sh
          find . \( -name "*.py" -o -name "Makefile" \) -exec sed -i \
            -e 's|/data/scripts/waydroid-net.sh|/data/scripts/miodroid-net.sh|g' \
            -e 's|data/scripts/waydroid-net.sh|data/scripts/miodroid-net.sh|g' \
            {} +
            
          # ── Environment Variables ─────────────────────────────────────────────
          find . -type f -exec sed -i \
            -e 's/WAYDROID_ROOTLESS/MIODROID_ROOTLESS/g' \
            -e 's/WAYDROID_WORK/MIODROID_WORK/g' \
            -e 's/WAYDROID_INSTANCE/MIODROID_INSTANCE/g' \
            -e 's/WAYDROID_NO_IMAGE_GROWTH/MIODROID_NO_IMAGE_GROWTH/g' \
            {} +

          # Fix cgroup permissions for Android 13 (LineageOS 20) by changing cgroup:ro to cgroup:mixed or rw
          sed -i \
            -e 's|cgroup:ro sys:ro proc|cgroup:mixed sys:ro proc|g' \
            -e '/lxc.hook.post-stop = \/dev\/null/d' \
            data/configs/config_base

          # ── Desktop entries, menu and metainfo ────────────────────────────────
          #
          # These keep upstream's file names, Exec= and Icon=, so they collide
          # with an installed upstream Waydroid in every XDG data directory and
          # would start a "waydroid" binary that this package does not provide.
          # The icon itself is already installed as miodroid.png.
          for entry in \
            Waydroid.desktop \
            waydroid.app.install.desktop \
            waydroid.market.desktop \
            waydroid.directory \
            waydroid.menu \
            "id.waydro.waydroid.metainfo.xml"; do
            sed -i \
              -e 's/Waydroid/Miodroid/g' \
              -e 's/^Exec=waydroid/Exec=miodroid/' \
              -e 's/^Icon=waydroid$/Icon=miodroid/' \
              -e 's|waydroid\.|miodroid.|g' \
              -e 's|id\.waydro\.waydroid|id.miodro.miodroid|g' \
              data/"$entry"
          done
          mv data/Waydroid.desktop                  data/Miodroid.desktop
          mv data/waydroid.app.install.desktop      data/miodroid.app.install.desktop
          mv data/waydroid.market.desktop           data/miodroid.market.desktop
          mv data/waydroid.directory                data/miodroid.directory
          mv data/waydroid.menu                     data/miodroid.menu
          mv data/id.waydro.waydroid.metainfo.xml   data/id.miodro.miodroid.metainfo.xml

          # "patch" leaves these behind when it has to apply a hunk with fuzz.
          # They are dead weight in the package and a sign that a patch drifted.
          find . -name "*.orig" -delete

          # Apply runtime fixes against the fully rebranded source tree.
          patch -p1 --fuzz=0 < ${./patches/0008-rootless-runtime.patch}
          patch -p1 --fuzz=0 < ${./patches/0009-package-operation-results.patch}
          find . -name "*.orig" -delete
          ${python3}/bin/python3 ${./patch-runtime-fixes.py}

          # A failed command before initialization must fail to its caller.
          # Otherwise shell scripts report success without running Android.
          sed -i '/Miodroid is not initialized, run "miodroid init"/{n;s/return 0/return 1/;}' tools/__init__.py
          grep -A1 'Miodroid is not initialized, run "miodroid init"' tools/__init__.py | grep -q 'return 1'

          # Both sides of the interface name contract and coexistence invariants.
          grep -q 'miodro-' tools/helpers/instance.py
          grep -q 'iface_name="miodro-' data/scripts/miodroid-net.sh
          grep -q 'NFT_TABLE=' data/scripts/miodroid-net.sh
          ! grep -rq 'id\.waydro\.' dbus/ tools/
          ! grep -q ' -w container start' dbus/id.miodro.Container.service

  '';

  nativeBuildInputs = [
    gobject-introspection
    wrapGAppsHook3
  ];

  buildInputs = [
    gtk3
  ];

  propagatedBuildInputs = with python3Packages; [
    dbus-python
    gbinder-python
    pyclip
    pygobject3
  ];

  dontUseSetuptoolsBuild = true;
  dontUsePipInstall = true;
  dontWrapPythonPrograms = true;
  dontWrapGApps = true;

  installFlags = [
    "PREFIX=${placeholder "out"}"
    "USE_SYSTEMD=0"
    "SYSCONFDIR=${placeholder "out"}/etc"
  ]
  ++ lib.optional withNftables "USE_NFTABLES=1";

  postInstall = ''
          install -m755 ${rootlessInit}/bin/miodroid-rootless-init $out/lib/miodroid/data/scripts/miodroid-rootless-init
          # The Makefile installs bin/miodroid as a symlink to the Python entry
          # point.  Put the instance wrapper in its place:
          # without it `miodroid -I <name>` hands the name to miodroid-net.sh while
          # get_inet_name() and get_work_dir() keep returning the default instance,
          # so the script bails out and the instance silently loses its network.
          rm -f $out/bin/miodroid
          cat << 'EOF2' > $out/bin/miodroid
    #!@runtimeShell@
    INSTANCE=""
    PREV=""
    for arg in "$@"; do
      if [ "$PREV" = "-I" ] || [ "$PREV" = "--instance" ]; then
        INSTANCE="$arg"
        break
      fi
      if [ "$PREV" = "-l" ] || [ "$PREV" = "--log" ]; then
        PREV=""
        continue
      fi
      case "$arg" in
        --) break ;;
        -I|--instance) PREV="$arg"; continue ;;
        -l|--log) PREV="$arg"; continue ;;
        -I*) INSTANCE="''${arg#-I}"; break ;;
        --instance=*) INSTANCE="''${arg#--instance=}"; break ;;
        -*) ;;
        *) break ;;
      esac
      PREV=""
    done
    if [ -n "$INSTANCE" ]; then
      export MIODROID_INSTANCE="$INSTANCE"
    fi
    exec "@entrypoint@" "$@"
    EOF2
          chmod 0755 $out/bin/miodroid
          substituteInPlace $out/bin/miodroid \
            --replace-fail '@runtimeShell@' "${runtimeShell}" \
            --replace-fail '@entrypoint@' "$out/lib/miodroid/waydroid.py"
          substituteInPlace $out/share/dbus-1/system-services/id.miodro.Container.service \
            --replace-fail '/usr/bin/miodroid' "$out/bin/miodroid"

          ${lib.optionalString withNvidia nvidiaStack.installSnippet}
  '';

  preFixup = ''
    makeWrapperArgs+=("''${gappsWrapperArgs[@]}")

    substituteInPlace $out/lib/miodroid/tools/helpers/run.py \
      --replace-fail '"sh"' '"${runtimeShell}"'

    patchShebangs --host $out/lib/miodroid/data/scripts
    wrapProgram $out/lib/miodroid/data/scripts/miodroid-net.sh \
      --prefix PATH ":" ${
        lib.makeBinPath [
          dnsmasq
          getent
          iproute2
          nftables
          iptables
        ]
      }

    wrapPythonProgramsIn $out/lib/miodroid/ "${
      lib.concatStringsSep " " (
        [
          "$out"
        ]
        ++ finalAttrs.propagatedBuildInputs
        ++ [
          coreutils
          gawk
          gnused
          kmod
          lxc
          fuse2fs
          android-tools
          e2fsprogs
          fuse-overlayfs
          fuse3
          util-linux
          wl-clipboard
        ]
        ++ lib.optionals withNvidia nvidiaStack.runtimePackages
      )
    }"

  '';

  postFixup = lib.optionalString withNvidia ''
    cmp $out/lib/miodroid/tools/helpers/nvidia_native.py \
      $out/lib/miodroid-nvidia/native/waydroid/nvidia_native.py
  '';

  passthru = {
    inherit withNftables withNvidia;
    updateScript = if withNvidia then nvidiaStack.updateScript else nix-update-script { };
    tests =
      let
        tests = callPackage ./tests.nix { package = finalAttrs.finalPackage; };
      in
      {
        desktop-sockets = tests.desktop-sockets;
      }
      // lib.optionalAttrs (withNftables && !withNvidia) {
        nixos = tests.rootful;
        nixos-rootless = tests.rootless;
        nixos-rootless-grow = tests.rootless-grow;
      }
      // lib.optionalAttrs withNvidia {
        checks = tests.nvidia-checks;
      };
  }
  // lib.optionalAttrs withNvidia {
    runtimePath = nvidiaStack.runtimePackages;
    inherit nvidiaStack;
  };

  meta = {
    description = "Container-based Android runtime on Linux rebranded for parallel installation alongside Waydroid";
    longDescription = ''
      A container-based approach to boot a full Android system on regular GNU/Linux systems running Wayland-based desktop environments.
      Miodroid isolates all paths, D-Bus interfaces, system services, and LXC containers so it can run alongside an existing Waydroid installation.
    '';
    mainProgram = "miodroid";
    homepage = "https://github.com/waydroid/waydroid";
    license = lib.licenses.gpl3Only;
    platforms = if withNvidia then [ "x86_64-linux" ] else lib.platforms.linux;
    maintainers = [ ];
    # Credits to Valve Lepton project (https://gitlab.steamos.cloud/frame-public/lepton) for rootless architecture
    # and Shiro836/waydroid-nvidia (https://github.com/Shiro836/waydroid-nvidia) for optional NVIDIA GPU acceleration
  };
})
