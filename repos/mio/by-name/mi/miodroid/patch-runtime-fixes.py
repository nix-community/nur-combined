#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Apply Miodroid runtime hardening fixes (M1-M14) and optional NVIDIA hooks.

Runs at the end of postPatch after 0008-rootless-runtime.patch and
0009-package-operation-results.patch have applied cleanly. Every target snippet
is asserted verbatim so upstream or patch drift fails the build loudly.
"""

from pathlib import Path
import sys


def replace_exact(path_str: str, old: str, new: str) -> None:
    path = Path(path_str)
    text = path.read_text()
    count = text.count(old)
    if count != 1:
        raise RuntimeError(f"{path}: expected 1 match for snippet, found {count}:\n{old[:240]}")
    path.write_text(text.replace(old, new, 1))


def patch_miodroid_net() -> None:
    # M5: Isolate nftables table names per bridge so rootful Miodroid, named
    # instances, lxc-net, and upstream Waydroid never flush/delete each other's
    # rules; also fix upstream's IPv6 rule typo (ip6 saddr/daddr).
    replace_exact(
        "data/scripts/miodroid-net.sh",
        """start_nftables() {
    start_ipv6
    NFT_RULESET=""
    if [ -n "$LXC_IPV6_ARG" ] && [ "$LXC_IPV6_NAT" = "true" ]; then
        NFT_RULESET="${NFT_RULESET}
add table ip6 lxc;
flush table ip6 lxc;
add chain ip6 lxc postrouting { type nat hook postrouting priority 100; };
add rule ip6 lxc postrouting ip saddr ${LXC_IPV6_NETWORK} ip daddr != ${LXC_IPV6_NETWORK} counter masquerade;
"
    fi
    NFT_RULESET="${NFT_RULESET};
add table inet lxc;
flush table inet lxc;
add chain inet lxc input { type filter hook input priority 0; };
add rule inet lxc input iifname ${LXC_BRIDGE} udp dport { 53, 67 } accept;
add rule inet lxc input iifname ${LXC_BRIDGE} tcp dport { 53, 67 } accept;
add chain inet lxc forward { type filter hook forward priority 0; };
add rule inet lxc forward iifname ${LXC_BRIDGE} accept;
add rule inet lxc forward oifname ${LXC_BRIDGE} accept;
add table ip lxc;
flush table ip lxc;
add chain ip lxc postrouting { type nat hook postrouting priority 100; };
add rule ip lxc postrouting ip saddr ${LXC_NETWORK} ip daddr != ${LXC_NETWORK} counter masquerade"
    nft "${NFT_RULESET}"
}""",
        """NFT_TABLE="miodroid_$(printf %s "$LXC_BRIDGE" | tr -c 'a-zA-Z0-9_' '_')"

start_nftables() {
    start_ipv6
    NFT_RULESET=""
    if [ -n "$LXC_IPV6_ARG" ] && [ "$LXC_IPV6_NAT" = "true" ]; then
        NFT_RULESET="${NFT_RULESET}
add table ip6 ${NFT_TABLE};
flush table ip6 ${NFT_TABLE};
add chain ip6 ${NFT_TABLE} postrouting { type nat hook postrouting priority 100; };
add rule ip6 ${NFT_TABLE} postrouting ip6 saddr ${LXC_IPV6_NETWORK} ip6 daddr != ${LXC_IPV6_NETWORK} counter masquerade;
"
    fi
    NFT_RULESET="${NFT_RULESET};
add table inet ${NFT_TABLE};
flush table inet ${NFT_TABLE};
add chain inet ${NFT_TABLE} input { type filter hook input priority 0; };
add rule inet ${NFT_TABLE} input iifname ${LXC_BRIDGE} udp dport { 53, 67 } accept;
add rule inet ${NFT_TABLE} input iifname ${LXC_BRIDGE} tcp dport { 53, 67 } accept;
add chain inet ${NFT_TABLE} forward { type filter hook forward priority 0; };
add rule inet ${NFT_TABLE} forward iifname ${LXC_BRIDGE} accept;
add rule inet ${NFT_TABLE} forward oifname ${LXC_BRIDGE} accept;
add table ip ${NFT_TABLE};
flush table ip ${NFT_TABLE};
add chain ip ${NFT_TABLE} postrouting { type nat hook postrouting priority 100; };
add rule ip ${NFT_TABLE} postrouting ip saddr ${LXC_NETWORK} ip daddr != ${LXC_NETWORK} counter masquerade"
    nft "${NFT_RULESET}"
}""",
    )
    replace_exact(
        "data/scripts/miodroid-net.sh",
        """stop_nftables() {
    # Adding table before removing them is just to avoid
    # delete error for non-existent table
    NFT_RULESET="add table inet lxc;
delete table inet lxc;
add table ip lxc;
delete table ip lxc;
"
    if [ "$LXC_IPV6_NAT" = "true" ]; then
        NFT_RULESET="${NFT_RULESET};
add table ip6 lxc;
delete table ip6 lxc;"
    fi
    nft "${NFT_RULESET}"
}""",
        """stop_nftables() {
    # Adding table before removing them is just to avoid
    # delete error for non-existent table
    NFT_RULESET="add table inet ${NFT_TABLE};
delete table inet ${NFT_TABLE};
add table ip ${NFT_TABLE};
delete table ip ${NFT_TABLE};
"
    if [ "$LXC_IPV6_NAT" = "true" ]; then
        NFT_RULESET="${NFT_RULESET};
add table ip6 ${NFT_TABLE};
delete table ip6 ${NFT_TABLE};"
    fi
    nft "${NFT_RULESET}"
}""",
    )


def patch_dbus_and_polkit() -> None:
    # M7: Permit named rootful instances (id.miodro.Container.i<name>) on both
    # dbus-broker and dbus-daemon, and strip obsolete -w flag.
    Path("dbus/id.miodro.Container.conf").write_text(
        """<!DOCTYPE busconfig PUBLIC
 "-//freedesktop//DTD D-BUS Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
    <policy user="root">
        <allow own="id.miodro.Container"/>
        <allow own_prefix="id.miodro.Container"/>
    </policy>
    <policy context="default">
        <allow send_destination="id.miodro.Container"/>
        <allow send_interface="id.miodro.ContainerManager"/>
        <allow send_interface="id.miodro.Initializer"/>
        <allow receive_sender="id.miodro.Container"/>
        <allow receive_interface="id.miodro.Initializer"/>
    </policy>
</busconfig>
"""
    )
    replace_exact(
        "dbus/id.miodro.Container.service",
        "Exec=/usr/bin/miodroid -w container start",
        "Exec=/usr/bin/miodroid container start",
    )
    # M8: Rebrand Polkit policy action so co-installing upstream waydroid never collides.
    policy_path = Path("dbus/id.miodro.Container.policy")
    if policy_path.is_file():
        replace_exact(
            "dbus/id.miodro.Container.policy",
            """  <vendor>Waydroid</vendor>
  <vendor_url>https://waydro.id</vendor_url>
  <action id="id.waydro.Initializer.Init">
    <description>Waydroid Initialization</description>
    <message>Initialize Waydroid with user-provided OTA channels. Do you trust the source?</message>""",
            """  <vendor>Miodroid</vendor>
  <vendor_url>https://waydro.id</vendor_url>
  <action id="id.miodro.Initializer.Init">
    <description>Miodroid Initialization</description>
    <message>Initialize Miodroid with user-provided OTA channels. Do you trust the source?</message>""",
        )


def patch_instance() -> None:
    # M3: Validate MIODROID_INSTANCE even when provided via environment variable.
    replace_exact(
        "tools/helpers/instance.py",
        'INSTANCE_NAME = os.environ.get("MIODROID_INSTANCE", "")',
        """import re as _re

INSTANCE_NAME = os.environ.get("MIODROID_INSTANCE", "")
if INSTANCE_NAME and not _re.fullmatch(r"[a-zA-Z0-9_]{1,48}", INSTANCE_NAME):
    raise ValueError(
        "Invalid MIODROID_INSTANCE {!r}: must contain 1-48 letters, numbers or underscores".format(INSTANCE_NAME)
    )""",
    )


def patch_socket_proxy() -> None:
    # M2 & N8: Fix wrong-FD close, transient connect() accept-thread death, and
    # half-close (SHUT_WR) EOF truncation; raise listen backlog to 128 and
    # SCM_RIGHTS capacity to Linux's SCM_MAX_FD (253); support proxying the
    # host Venus socket in rootless mode.
    Path("tools/helpers/socket_proxy.py").write_text(
        '''"""Forward desktop and GPU sockets without changing their access permissions.

SCM_RIGHTS forwarding is required by Wayland (buffers/keymaps), PulseAudio
(shared memory), and Venus (dma-buf and sync_file descriptors). The public end
is only exposed inside the Android container; its parent directory remains
private to the desktop user.
"""
import array
import os
import shutil
import socket
import tempfile
import threading

_MAX_FDS = 253


class Proxy:
    def __init__(self, source, destination):
        self.source = source
        self.closed = False
        self.lock = threading.Lock()
        self.connections = set()
        self.listener = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.listener.bind(destination)
        os.chmod(destination, 0o666)
        self.listener.listen(128)
        threading.Thread(target=self.accept, daemon=True).start()

    def accept(self):
        while not self.closed:
            client = None
            upstream = None
            try:
                client, _ = self.listener.accept()
            except OSError:
                if self.closed:
                    return
                continue
            try:
                upstream = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
                upstream.connect(self.source)
            except OSError:
                if client is not None:
                    client.close()
                if upstream is not None:
                    upstream.close()
                if self.closed:
                    return
                continue
            with self.lock:
                if self.closed:
                    client.close()
                    upstream.close()
                    return
                self.connections.update((client, upstream))
            pair_state = {"remaining": 2}
            for reader, writer in ((client, upstream), (upstream, client)):
                threading.Thread(
                    target=self.forward,
                    args=(reader, writer, pair_state),
                    daemon=True,
                ).start()

    def forward(self, reader, writer, pair_state):
        clean_eof = False
        try:
            while True:
                data, ancillary, flags, _ = reader.recvmsg(
                    65536, socket.CMSG_SPACE(_MAX_FDS * 4)
                )
                descriptors = []
                for level, kind, value in ancillary:
                    if level == socket.SOL_SOCKET and kind == socket.SCM_RIGHTS:
                        fds = array.array("i")
                        fds.frombytes(value[: len(value) - len(value) % fds.itemsize])
                        descriptors.extend(fds)
                try:
                    if flags & socket.MSG_CTRUNC:
                        raise OSError("Truncated desktop socket descriptors")
                    if not data and not descriptors:
                        clean_eof = True
                        break
                    rights = [
                        (level, kind, value)
                        for level, kind, value in ancillary
                        if level == socket.SOL_SOCKET and kind == socket.SCM_RIGHTS
                    ]
                    sent = writer.sendmsg([data], rights)
                    if sent < len(data):
                        writer.sendall(data[sent:])
                finally:
                    for fd in descriptors:
                        os.close(fd)
            if clean_eof:
                try:
                    writer.shutdown(socket.SHUT_WR)
                except OSError:
                    pass
        except OSError:
            for conn in (reader, writer):
                try:
                    conn.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass
        finally:
            with self.lock:
                pair_state["remaining"] -= 1
                done = pair_state["remaining"] == 0
                if done:
                    self.connections.discard(reader)
                    self.connections.discard(writer)
            if done:
                reader.close()
                writer.close()

    def close(self):
        with self.lock:
            self.closed = True
            conns = tuple(self.connections)
            self.connections.clear()
        try:
            self.listener.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
        self.listener.close()
        for connection in conns:
            try:
                connection.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            connection.close()


def start(args, session):
    runtime = session["xdg_runtime_dir"]
    directory = tempfile.mkdtemp(prefix="miodroid-sockets-", dir=runtime)
    args.socket_proxy_directory = directory
    args.socket_proxies = []
    wayland = session["wayland_display"]
    if not os.path.isabs(wayland):
        wayland = os.path.join(runtime, wayland)
    args.socket_proxies.append(Proxy(wayland, directory + "/wayland"))
    session["wayland_display"] = directory + "/wayland"
    pulse = os.path.join(session["pulse_runtime_path"], "native")
    if os.path.exists(pulse):
        args.socket_proxies.append(Proxy(pulse, directory + "/native"))
        session["pulse_runtime_path"] = directory
    venus_host = session.pop("venus_host_socket", None)
    if venus_host:
        venus_dir = os.path.join(directory, "venus")
        os.makedirs(venus_dir, mode=0o755, exist_ok=True)
        os.chmod(venus_dir, 0o755)
        venus_name = os.path.basename(venus_host)
        args.socket_proxies.append(Proxy(venus_host, os.path.join(venus_dir, venus_name)))
        session["venus_runtime_dir"] = venus_dir


def stop(args):
    for proxy in getattr(args, "socket_proxies", []):
        proxy.close()
    directory = getattr(args, "socket_proxy_directory", None)
    if directory:
        shutil.rmtree(directory, ignore_errors=True)
'''
    )


def patch_rootless() -> None:
    # M15: Never fall back to shared /tmp/tools.log in rootless mode (breaks multi-user
    # setups with PermissionError when another user already created /tmp/tools.log).
    replace_exact(
        "tools/__init__.py",
        """        if os.geteuid() == 0:
            if not os.path.exists(args.work):
                os.mkdir(args.work)
        elif not os.path.exists(args.log):
            args.log = "/tmp/tools.log"

        if os.environ.get("MIODROID_ROOTLESS"):
            os.makedirs(args.work, mode=0o700, exist_ok=True)
            if os.stat(args.work).st_uid != os.getuid():
                raise RuntimeError("Rootless work directory must belong to the current user")
            os.chmod(args.work, 0o700)""",
        """        if os.environ.get("MIODROID_ROOTLESS"):
            os.makedirs(args.work, mode=0o700, exist_ok=True)
            if os.stat(args.work).st_uid != os.getuid():
                raise RuntimeError("Rootless work directory must belong to the current user")
            os.chmod(args.work, 0o700)
        elif os.geteuid() == 0:
            if not os.path.exists(args.work):
                os.mkdir(args.work)
        elif not os.path.exists(args.log):
            args.log = "/tmp/tools.log\"""",
    )
    replace_exact(
        "tools/__init__.py",
        'log_hint = "Run \'waydroid log\' for details."',
        'log_hint = "Run \'miodroid log\' for details."',
    )
    # M16: Fall back to system-wide /run/pulse when PULSE_RUNTIME_PATH is unset and no
    # per-user PulseAudio/PipeWire socket exists (e.g. NixOS services.pipewire.systemWide).
    replace_exact(
        "tools/config/__init__.py",
        """if session_defaults["pulse_runtime_path"] == "None":
    session_defaults["pulse_runtime_path"] = session_defaults["xdg_runtime_dir"] + "/pulse\"""",
        """if session_defaults["pulse_runtime_path"] == "None":
    user_pulse = session_defaults["xdg_runtime_dir"] + "/pulse"
    if not os.path.exists(os.path.join(user_pulse, "native")) and os.path.exists("/run/pulse/native"):
        session_defaults["pulse_runtime_path"] = "/run/pulse"
    else:
        session_defaults["pulse_runtime_path"] = user_pulse""",
    )
    # M17: Pick the largest subordinate ID range for a user when /etc/subuid or
    # /etc/subgid contains multiple entries (e.g. a 65536 auto range plus a larger range).
    replace_exact(
        "tools/helpers/rootless.py",
        """def _subid_range(path, uid, name):
    \"\"\"First subordinate id range for the user in an /etc/subuid
    style file, as (start, count). NixOS writes the account name,
    other systems may write the numeric id.\"\"\"
    try:
        with open(path) as subids:
            for line in subids:
                fields = line.split(":")
                if len(fields) == 3 and fields[0] in (name, str(uid)):
                    return int(fields[1]), int(fields[2])
    except (OSError, ValueError):
        pass
    raise RuntimeError("Missing subordinate ID range in " + path + " for " + name)""",
        """def _subid_range(path, uid, name):
    \"\"\"Largest subordinate id range for the user in an /etc/subuid
    style file, as (start, count). NixOS writes the account name,
    other systems may write the numeric id.\"\"\"
    best = None
    try:
        with open(path) as subids:
            for line in subids:
                fields = line.strip().split(":")
                if len(fields) == 3 and fields[0] in (name, str(uid)):
                    start, count = int(fields[1]), int(fields[2])
                    if best is None or count > best[1]:
                        best = (start, count)
    except (OSError, ValueError):
        pass
    if best is not None:
        return best
    raise RuntimeError("Missing subordinate ID range in " + path + " for " + name)""",
    )
    # M10 & N9: Always store raw images under args.work/raw-images (never /tmp!),
    # include realpath(source) + grow flag in the cache key so /nix/store symlink
    # rebuilds invalidate properly, write atomically via temp file + os.replace(),
    # and prune superseded cached images not currently active.
    replace_exact(
        "tools/helpers/rootless.py",
        """    if source.endswith(".img"):
        with open(source, "rb") as image:
            is_sparse = image.read(4) == b"\\x3a\\xff\\x26\\xed"
        cache_dir = os.path.join(
            os.environ.get("MIODROID_WORK", "/tmp"),
            "raw-images")
        os.makedirs(cache_dir, exist_ok=True)
        cache = os.path.join(
            cache_dir,
            hashlib.sha256(os.fsencode(source) + str((os.stat(source).st_size, os.stat(source).st_mtime_ns)).encode()).hexdigest() + ".img")
        if not os.path.exists(cache):
            if is_sparse:
                _run(args, ["simg2img", source, cache])
            else:
                shutil.copyfile(source, cache)
        # simg2img and shutil.copyfile can inherit the read-only mode of the
        # store copy, and both fuse2fs and e2fsck want to open the cache
        # read-write.
        os.chmod(cache, os.stat(cache).st_mode | stat.S_IWUSR)
        if not readonly:
            # Only a read-write image can be left inconsistent or full, so
            # the fsck and the one-off growth belong to that case alone: a
            # read-only image gets its writes from the overlay above it.
            status = _run(args, ["e2fsck", "-fy", cache], check=False)
            if status not in (0, 1, 2):
                raise RuntimeError(
                    "e2fsck failed for rootless image: " + source)
            _grow(args, cache)
        source = cache""",
        """    if source.endswith(".img"):
        source = ensure_raw_image(args, source, grow=not readonly)""",
    )
    replace_exact(
        "tools/helpers/rootless.py",
        "def mount(args, source, destination, create_folders=True, umount=False,",
        """def ensure_raw_image(args, source, grow=False):
    with open(source, "rb") as image:
        is_sparse = image.read(4) == b"\\x3a\\xff\\x26\\xed"
    real_source = os.path.realpath(source)
    st = os.stat(real_source)
    cache_dir = os.path.join(args.work, "raw-images")
    os.makedirs(cache_dir, exist_ok=True)
    digest = hashlib.sha256(
        os.fsencode(source)
        + b"\\0"
        + os.fsencode(real_source)
        + str((st.st_size, st.st_mtime_ns, bool(grow))).encode()
    ).hexdigest()
    cache = os.path.join(cache_dir, digest + ".img")
    if not os.path.exists(cache):
        tmp_cache = "{}.tmp-{}".format(cache, os.getpid())
        try:
            if os.path.exists(tmp_cache):
                os.unlink(tmp_cache)
            if is_sparse:
                _run(args, ["simg2img", real_source, tmp_cache])
            else:
                shutil.copyfile(real_source, tmp_cache)
            # simg2img and shutil.copyfile can inherit the read-only mode of a
            # Nix store image, and both fuse2fs and e2fsck open the cache RW.
            os.chmod(tmp_cache, 0o644)
            if grow:
                rc = tools.helpers.run.user(args, ["e2fsck", "-fy", tmp_cache], check=False)
                if rc is not None and rc >= 4:
                    raise RuntimeError("e2fsck failed for rootless image: " + source)
                _grow(args, tmp_cache)
            os.replace(tmp_cache, cache)
        except BaseException:
            if os.path.exists(tmp_cache):
                os.unlink(tmp_cache)
            raise
    elif grow:
        rc = tools.helpers.run.user(args, ["e2fsck", "-fy", cache], check=False)
        if rc is not None and rc >= 4:
            raise RuntimeError("e2fsck failed for rootless image: " + source)
        _grow(args, cache)
    active = getattr(args, "active_raw_images", None)
    if active is None:
        active = set()
        args.active_raw_images = active
    active.add(os.path.realpath(cache))
    try:
        with open("/proc/mounts", "r") as mounts_file:
            mounted_sources = {line.split()[0] for line in mounts_file if line.split()}
    except OSError:
        mounted_sources = set()
    for entry in os.listdir(cache_dir):
        if not entry.endswith(".img"):
            continue
        candidate = os.path.realpath(os.path.join(cache_dir, entry))
        if candidate not in active and candidate not in mounted_sources:
            try:
                os.unlink(candidate)
            except OSError:
                pass
    return cache


def mount(args, source, destination, create_folders=True, umount=False,""",
    )
    replace_exact(
        "tools/helpers/rootless.py",
        """    if folder == os.path.realpath(tools.config.defaults["rootfs"]):
        umount_all(args, os.path.join(args.work, "image-mounts"))
        args.rootless_lowerdirs = {}""",
        """    if folder == os.path.realpath(tools.config.defaults["rootfs"]):
        umount_all(args, os.path.join(args.work, "image-mounts"))
        args.rootless_lowerdirs = {}
        args.active_raw_images = set()""",
    )


def patch_gpu_and_images() -> None:
    # N5: Explicit drm_device bypasses gpu.py's nvidia skip list.
    replace_exact(
        "tools/helpers/gpu.py",
        """        renderDev = os.path.basename(node)
        if getKernelDriver(args, renderDev) not in unsupported:
            return node, getCardFromRender(args, renderDev)
        return "", "\"""",
        """        # An explicitly configured drm_device is trusted as-is; the
        # unsupported skip list only guards auto-detection below.
        renderDev = os.path.basename(node)
        return node, getCardFromRender(args, renderDev)""",
    )
    # N5: Per-session display refresh / vsync snap properties when nvidia_native is installed.
    replace_exact(
        "tools/helpers/images.py",
        """    dpi = cfg["lcd_density"]
    if dpi != "0":
        props.append("ro.sf.lcd_density=" + dpi)

    with open(full_props_path, "w") as f:""",
        """    dpi = cfg["lcd_density"]
    if dpi != "0":
        props.append("ro.sf.lcd_density=" + dpi)

    try:
        from tools.helpers import nvidia_native
    except ImportError:
        nvidia_native = None
    if nvidia_native is not None:
        miodroid_cfg = tools.config.load(args)["miodroid"]
        if nvidia_native.driver_mode(miodroid_cfg) is not None:
            rates, notes = nvidia_native.active_refresh_rates()
            props, more = nvidia_native.session_properties(props, rates)
            for note in notes + more:
                logging.info(note)

    with open(full_props_path, "w") as f:""",
    )


def patch_lxc() -> None:
    # M1: Only bind world-accessible /dev/dma_heap/* in rootless mode, and skip
    # unreadable /sys/kernel/debug.
    replace_exact(
        "tools/helpers/lxc.py",
        """    for n in glob.glob("/dev/dma_heap/*"):
        make_entry(n)""",
        """    for n in glob.glob("/dev/dma_heap/*"):
        if os.environ.get("MIODROID_ROOTLESS"):
            try:
                if os.stat(n).st_mode & 0o006 != 0o006:
                    continue
            except OSError:
                continue
        make_entry(n)""",
    )
    replace_exact(
        "tools/helpers/lxc.py",
        '    make_entry("/sys/kernel/debug", options="rbind,create=dir,optional 0 0")',
        """    if not os.environ.get("MIODROID_ROOTLESS") or os.access("/sys/kernel/debug", os.R_OK | os.X_OK):
        make_entry("/sys/kernel/debug", options="rbind,create=dir,optional 0 0")""",
    )
    # N5 & N8: NVIDIA LXC node generation (venus, glibc-shim, nvidia-prolapse)
    # + rootless venus socket proxy mount in generate_session_lxc_config +
    # drop_unsupported_apparmor + make_base_props + start/stop hardening (M4, M11).
    replace_exact(
        "tools/helpers/lxc.py",
        """    # NFC config
    make_entry("/system/etc/libnfc-nci.conf", options="bind,optional 0 0")

    return nodes""",
        """    # NFC config
    make_entry("/system/etc/libnfc-nci.conf", options="bind,optional 0 0")

    try:
        from tools.helpers import nvidia_native
    except ImportError:
        nvidia_native = None
    if nvidia_native is not None:
        cfg = tools.config.load(args)
        miodroid_cfg = cfg["miodroid"]
        driver = nvidia_native.driver_mode(miodroid_cfg)
        if driver is not None:
            logging.info(nvidia_native.announce(driver))
            nvidia_native.check_properties(cfg["properties"], driver)
        if driver is not None and driver.mode == "venus":
            nvidia_native.check_venus(driver, miodroid_cfg)
        native = driver is not None and driver.native
        guest_layout = driver is not None and driver.guest_layout
        venus_socket = driver.venus_socket if driver is not None and driver.mode == "venus" else None
        not_in_native = (
            "vendor/lib/hw/vulkan.virtio.so",
            "vendor/lib64/hw/vulkan.virtio.so",
            "vendor/lib64/libgbm_mesa_wrapper.so",
            "vendor/lib/egl/libEGL_angle.so",
            "vendor/lib/egl/libGLESv1_CM_angle.so",
            "vendor/lib/egl/libGLESv2_angle.so",
            "vendor/lib64/egl/libEGL_angle.so",
            "vendor/lib64/egl/libGLESv1_CM_angle.so",
            "vendor/lib64/egl/libGLESv2_angle.so",
        )
        if venus_socket or (native and guest_layout):
            if venus_socket and not native and not os.environ.get("MIODROID_ROOTLESS"):
                venus_dir = os.path.dirname(venus_socket)
                nodes.append("lxc.mount.entry = {} dev/venus none rbind,create=dir 0 0".format(venus_dir))
            if miodroid_cfg.get("nvidia_guest_layout") == "2":
                guest_root = nvidia_native.guest_root()
                for guest_file in nvidia_native.VENUS_GUEST_FILES:
                    if guest_file in not_in_native and native:
                        continue
                    nodes.append(
                        "lxc.mount.entry = {}/{} {} none rbind,create=file 0 0".format(
                            guest_root, guest_file, guest_file
                        )
                    )
            elif native:
                raise OSError(
                    "NVIDIA native mode reuses ANGLE, hwcomposer and surfaceflinger from "
                    "{} and needs nvidia_guest_layout = 2 in miodroid.cfg "
                    "(provisioned by miodroid-nvidia-setup)".format(nvidia_native.guest_root())
                )
        if driver is not None and getattr(args, "nvidia_init", False):
            entries, args.nvidia_pending = nvidia_native.init_nodes(driver, miodroid_cfg, existing=nodes)
            if args.nvidia_pending:
                logging.warning(args.nvidia_pending)
            nodes.extend(entries)
        elif driver is not None:
            nodes.extend(nvidia_native.mode_nodes(driver, miodroid_cfg, existing=nodes))

    return nodes""",
    )
    replace_exact(
        "tools/helpers/lxc.py",
        """    if get_apparmor_status(args):
        command = ["sed", "-i", "-E", "/lxc.aa_profile|lxc.apparmor.profile/ s/unconfined/{}/g".format(LXC_APPARMOR_PROFILE), lxc_path + "/config"]
        tools.helpers.run.user(args, command)""",
        """    if get_apparmor_status(args):
        command = ["sed", "-i", "-E", "/lxc.aa_profile|lxc.apparmor.profile/ s/unconfined/{}/g".format(LXC_APPARMOR_PROFILE), lxc_path + "/config"]
        tools.helpers.run.user(args, command)
    _drop_unsupported_apparmor(lxc_path + "/config")""",
    )
    replace_exact(
        "tools/helpers/lxc.py",
        'LXC_APPARMOR_PROFILE = "lxc-miodroid"\ndef get_apparmor_status(args):',
        '''LXC_APPARMOR_PROFILE = "lxc-miodroid"
APPARMOR_KEYS = ("lxc.aa_profile", "lxc.apparmor.profile")


def _lxc_parses(config_text):
    import tempfile
    with tempfile.TemporaryDirectory(prefix="miodroid-lxc-probe-") as tmp:
        os.mkdir(os.path.join(tmp, "probe"))
        with open(os.path.join(tmp, "probe", "config"), "w") as f:
            f.write(config_text)
        proc = subprocess.run(
            ["lxc-info", "-P", tmp, "-n", "probe"],
            capture_output=True,
            text=True,
            env=dict(os.environ, LC_ALL="C"),
        )
    return proc.returncode == 0, proc.stderr.strip()


def _drop_unsupported_apparmor(config_path):
    with open(config_path) as f:
        lines = f.read().splitlines(True)
    keys = [l for l in lines if l.split("=")[0].strip() in APPARMOR_KEYS]
    if not keys:
        return
    ok, message = _lxc_parses("")
    if not ok:
        raise OSError("LXC cannot load an empty container config: " + message)
    ok, message = _lxc_parses("".join(keys))
    if ok:
        return
    logging.info(
        "LXC rejects {} ({}): leaving it out of the container config".format(
            " / ".join(l.strip() for l in keys),
            message.splitlines()[0] if message else "no message",
        )
    )
    with open(config_path, "w") as f:
        f.writelines(l for l in lines if l not in keys)


def get_apparmor_status(args):''',
    )
    replace_exact(
        "tools/helpers/lxc.py",
        """    if os.path.exists(pulse_host_socket):
        make_entry("tmpfs", tools.config.defaults["container_pulse_runtime_path"].lstrip("/"), "tmpfs", "mode=0777,create=dir 0 0")
        make_entry(pulse_host_socket, pulse_container_socket[1:], options="bind,create=file,optional 0 0")""",
        """    if os.path.exists(pulse_host_socket):
        make_entry("tmpfs", tools.config.defaults["container_pulse_runtime_path"].lstrip("/"), "tmpfs", "mode=0777,create=dir 0 0")
        make_entry(pulse_host_socket, pulse_container_socket[1:], options="bind,create=file,optional 0 0")

    venus_runtime_dir = session.get("venus_runtime_dir")
    if venus_runtime_dir and os.path.isdir(venus_runtime_dir):
        if not make_entry(venus_runtime_dir, "dev/venus", options="bind,create=dir 0 0"):
            raise OSError("Failed to bind Venus socket proxy directory")""",
    )
    replace_exact(
        "tools/helpers/lxc.py",
        """    # now append/override with values in [properties] section of waydroid.cfg
    cfg = tools.config.load(args)
    for k, v in cfg["properties"].items():""",
        """    # now append/override with values in [properties] section of miodroid.cfg
    cfg = tools.config.load(args)
    try:
        from tools.helpers import nvidia_native
    except ImportError:
        nvidia_native = None
    if nvidia_native is not None:
        driver = nvidia_native.driver_mode(cfg["miodroid"])
        if driver is not None:
            nvidia_native.check_properties(cfg["properties"], driver)
            props = nvidia_native.apply_mode_properties(props, driver)
    for k, v in cfg["properties"].items():""",
    )
    replace_exact(
        "tools/helpers/lxc.py",
        """def start(args):
    rootless = bool(os.environ.get("MIODROID_ROOTLESS"))
    command = ["lxc-start", "-P", tools.config.defaults["lxc"],
               "-F", "-n", get_container_name(), "-l", "DEBUG", "-o", args.work + "/lxc.log",
               "--", "/miodroid-init" if rootless else "/init"]""",
        """def _reap_lxc_process(args):
    proc = getattr(args, "lxc_process", None)
    if proc is not None:
        with suppress(Exception):
            proc.wait(timeout=5)
        args.lxc_process = None


def start(args):
    try:
        from tools.helpers import nvidia_native
    except ImportError:
        nvidia_native = None
    if nvidia_native is not None:
        miodroid_cfg = tools.config.load(args)["miodroid"]
        driver = nvidia_native.driver_mode(miodroid_cfg)
        if driver is not None:
            logging.info(nvidia_native.announce(driver))
            nvidia_native.check_base_prop(args.work + "/miodroid_base.prop", driver)
            nvidia_native.check_start(
                driver,
                miodroid_cfg,
                os.path.join(tools.config.defaults["lxc"], get_container_name(), "config_nodes"),
            )
    rootless = bool(os.environ.get("MIODROID_ROOTLESS"))
    _reap_lxc_process(args)
    with suppress(OSError):
        open(args.work + "/lxc.log", "w").close()
    command = ["lxc-start", "-P", tools.config.defaults["lxc"],
               "-F", "-n", get_container_name(), "-l", "DEBUG", "-o", args.work + "/lxc.log",
               "--", "/miodroid-init" if rootless else "/init"]""",
    )
    replace_exact(
        "tools/helpers/lxc.py",
        """            for _ in range(100):
                if status(args) != "RUNNING":
                    return
                time.sleep(0.1)
            raise RuntimeError("Rootless Miodroid container did not stop")
    else:
        command.append("-k")
    tools.helpers.run.user(args, command)""",
        """            for _ in range(100):
                if status(args) != "RUNNING":
                    _reap_lxc_process(args)
                    return
                time.sleep(0.1)
            raise RuntimeError("Rootless Miodroid container did not stop")
        if status(args) != "RUNNING":
            _reap_lxc_process(args)
            return
        raise RuntimeError("Rootless Miodroid container is RUNNING without a PID")
    else:
        command.append("-k")
    tools.helpers.run.user(args, command)
    _reap_lxc_process(args)""",
    )


def patch_initializer() -> None:
    # M8: Complete Initializer D-Bus/Polkit/UI rebrand.
    init_path = Path("tools/actions/initializer.py")
    text = init_path.read_text()
    assert "id.waydro.Initializer" in text, "expected id.waydro.Initializer in initializer.py"
    text = text.replace("id.waydro.Initializer", "id.miodro.Initializer")
    text = text.replace('title="Initialize Waydroid"', 'title="Initialize Miodroid"')
    text = text.replace("Waiting for waydroid container service...", "Waiting for miodroid container service...")
    text = text.replace('GLib.set_prgname("Waydroid")', 'GLib.set_prgname("Miodroid")')
    init_path.write_text(text)

    # M18: Honor an explicit `-i <dir>` bundle that already contains system.img and
    # vendor.img as preinstalled images instead of overwriting it with
    # /etc/miodroid-extra/images or attempting OTA download into a read-only store path.
    replace_exact(
        "tools/actions/initializer.py",
        """    has_preinstalled_images = False
    preinstalled_images_paths = tools.config.defaults["preinstalled_images_paths"]
    for preinstalled_images in preinstalled_images_paths:
        if os.path.isdir(preinstalled_images):
            system_path = preinstalled_images + "/system.img"
            vendor_path = preinstalled_images + "/vendor.img"
            system_exists = os.path.isfile(system_path) or stat.S_ISBLK(os.stat(system_path).st_mode)
            vendor_exists = os.path.isfile(vendor_path) or stat.S_ISBLK(os.stat(vendor_path).st_mode)
            if system_exists and vendor_exists:
                has_preinstalled_images = True
                args.images_path = preinstalled_images
                break
            else:
                logging.warning("Found directory {} but missing system or vendor image, ignoring...".format(preinstalled_images))""",
        """    has_preinstalled_images = False
    preinstalled_images_paths = list(tools.config.defaults["preinstalled_images_paths"])
    candidate_paths = ([args.images_path] if args.images_path else []) + preinstalled_images_paths
    for preinstalled_images in candidate_paths:
        if os.path.isdir(preinstalled_images):
            system_path = preinstalled_images + "/system.img"
            vendor_path = preinstalled_images + "/vendor.img"
            system_exists = os.path.exists(system_path) and (os.path.isfile(system_path) or stat.S_ISBLK(os.stat(system_path).st_mode))
            vendor_exists = os.path.exists(vendor_path) and (os.path.isfile(vendor_path) or stat.S_ISBLK(os.stat(vendor_path).st_mode))
            if system_exists and vendor_exists:
                has_preinstalled_images = True
                args.images_path = preinstalled_images
                if preinstalled_images not in tools.config.defaults["preinstalled_images_paths"]:
                    tools.config.defaults["preinstalled_images_paths"].append(preinstalled_images)
                break
            elif preinstalled_images in preinstalled_images_paths:
                logging.warning("Found directory {} but missing system or vendor image, ignoring...".format(preinstalled_images))""",
    )
    replace_exact(
        "tools/actions/initializer.py",
        "    os.makedirs(args.images_path, exist_ok=True)",
        """    if not os.path.isdir(args.images_path):
        os.makedirs(args.images_path, exist_ok=True)""",
    )

    # N5: Optional nvidia_native init hooks (only auto-selects NVIDIA defaults when
    # nvidia_native is installed AND an NVIDIA render node exists on the host).
    replace_exact(
        "tools/actions/initializer.py",
        """    if has_preinstalled_images:
        cfg["miodroid"]["system_ota"] = args.system_ota = "None"
        cfg["miodroid"]["vendor_ota"] = args.vendor_ota = "None"
        cfg["miodroid"]["system_datetime"] = tools.config.defaults["system_datetime"]
        cfg["miodroid"]["vendor_datetime"] = tools.config.defaults["vendor_datetime"]
        tools.config.save(args, cfg)
        return True""",
        """    if has_preinstalled_images:
        cfg["miodroid"]["system_ota"] = args.system_ota = "None"
        cfg["miodroid"]["vendor_ota"] = args.vendor_ota = "None"
        cfg["miodroid"]["system_datetime"] = tools.config.defaults["system_datetime"]
        cfg["miodroid"]["vendor_datetime"] = tools.config.defaults["vendor_datetime"]
        try:
            from tools.helpers import nvidia_native
        except ImportError:
            nvidia_native = None
        if nvidia_native is not None and nvidia_native.has_nvidia_gpu():
            written = nvidia_native.init_defaults(cfg["miodroid"])
            if written:
                logging.info(written)
        tools.config.save(args, cfg)
        return True""",
    )
    replace_exact(
        "tools/actions/initializer.py",
        """    cfg["miodroid"]["vendor_type"] = args.vendor_type
    cfg["miodroid"]["system_ota"] = args.system_ota
    cfg["miodroid"]["vendor_ota"] = args.vendor_ota
    tools.config.save(args, cfg)
    return True""",
        """    cfg["miodroid"]["vendor_type"] = args.vendor_type
    cfg["miodroid"]["system_ota"] = args.system_ota
    cfg["miodroid"]["vendor_ota"] = args.vendor_ota
    try:
        from tools.helpers import nvidia_native
    except ImportError:
        nvidia_native = None
    if nvidia_native is not None and nvidia_native.has_nvidia_gpu():
        written = nvidia_native.init_defaults(cfg["miodroid"])
        if written:
            logging.info(written)
    tools.config.save(args, cfg)
    return True""",
    )
    replace_exact(
        "tools/actions/initializer.py",
        """    helpers.lxc.setup_host_perms(args)
    helpers.lxc.set_lxc_config(args)
    helpers.lxc.make_base_props(args)""",
        """    helpers.lxc.setup_host_perms(args)
    args.nvidia_init = True
    helpers.lxc.set_lxc_config(args)
    helpers.lxc.make_base_props(args)""",
    )
    replace_exact(
        "tools/actions/initializer.py",
        """        except Exception as e:
            logging.debug(e)
            logging.error("Failed to restart container. Please do so manually.")""",
        """        except Exception as e:
            logging.debug(e)
            logging.error("Failed to restart container. Please do so manually.")
    if getattr(args, "nvidia_pending", None):
        from tools.helpers import nvidia_native
        logging.warning(nvidia_native.INIT_NEXT_STEP)""",
    )


def patch_lifecycle_and_session() -> None:
    # M11: Guard freeze/unfreeze in container_manager.py.
    cm_path = Path("tools/actions/container_manager.py")
    cm_text = cm_path.read_text()
    assert "def freeze(args):" in cm_text and "def unfreeze(args):" in cm_text
    replace_exact(
        "tools/actions/container_manager.py",
        """def freeze(args):
    status = helpers.lxc.status(args)
    if status == "RUNNING":
        helpers.lxc.freeze(args)
        while helpers.lxc.status(args) == "RUNNING":
            pass
    else:
        logging.error("Miodroid container is {}".format(status))

def unfreeze(args):
    status = helpers.lxc.status(args)
    if status == "FROZEN":
        helpers.lxc.unfreeze(args)
        while helpers.lxc.status(args) == "FROZEN":
            pass""",
        """def freeze(args):
    if os.environ.get("MIODROID_ROOTLESS"):
        raise RuntimeError("Container freeze is not supported in rootless mode")
    status = helpers.lxc.status(args)
    if status == "RUNNING":
        helpers.lxc.freeze(args)
        for _ in range(100):
            if helpers.lxc.status(args) != "RUNNING":
                break
            time.sleep(0.05)
    elif status != "FROZEN":
        logging.error("Miodroid container is {}".format(status))

def unfreeze(args):
    status = helpers.lxc.status(args)
    if status == "RUNNING":
        return
    if status == "FROZEN":
        helpers.lxc.unfreeze(args)
        for _ in range(100):
            if helpers.lxc.status(args) != "FROZEN":
                break
            time.sleep(0.05)
    else:
        logging.error("Miodroid container is {}".format(status))""",
    )

    # M11 & N5: hardware_manager.py suspend_action=none + rootless no-op +
    # Binder FD refresh on guest-initiated reboot().
    replace_exact(
        "tools/services/hardware_manager.py",
        """    def suspend():
        cfg = tools.config.load(args)
        if cfg["miodroid"]["suspend_action"] == "stop":
            tools.actions.session_manager.stop(args)
        else:
            tools.actions.container_manager.freeze(args)

    def reboot():
        helpers.lxc.stop(args)
        helpers.lxc.start(args)""",
        """    def _refresh_after_guest_restart():
        if getattr(args, "hardwareLoop", None):
            args.hardwareLoop.quit()
        try:
            helpers.ipc.DBusSessionService().RefreshServices()
        except Exception:
            pass

    def suspend():
        cfg = tools.config.load(args)
        action = cfg["miodroid"].get("suspend_action", "freeze")
        if action == "stop":
            tools.actions.session_manager.stop(args)
        elif action == "none" or os.environ.get("MIODROID_ROOTLESS"):
            logging.debug("Ignoring suspend request (rootless or suspend_action = none)")
        else:
            tools.actions.container_manager.freeze(args)

    def reboot():
        helpers.lxc.stop(args)
        helpers.lxc.start(args)
        _refresh_after_guest_restart()""",
    )
    replace_exact(
        "tools/services/hardware_manager.py",
        """        if is_reboot:
            helpers.lxc.start(args)
        else:
            tools.actions.container_manager.stop(args)""",
        """        if is_reboot:
            helpers.lxc.start(args)
            _refresh_after_guest_restart()
        else:
            tools.actions.container_manager.stop(args)""",
    )

    # N5 & N8: Venus socket preflight check & rootless socket_proxy handoff in session_manager.py.
    replace_exact(
        "tools/actions/session_manager.py",
        """    if not os.path.exists(wayland_socket_path):
        logging.error(f"Wayland socket '{wayland_socket_path}' doesn't exist; are you running a Wayland compositor?")
        sys.exit(1)

    miodroid_data = session["miodroid_data"]""",
        """    if not os.path.exists(wayland_socket_path):
        logging.error(f"Wayland socket '{wayland_socket_path}' doesn't exist; are you running a Wayland compositor?")
        sys.exit(1)

    try:
        from tools.helpers import nvidia_native
    except ImportError:
        nvidia_native = None
    if nvidia_native is not None:
        driver = nvidia_native.driver_mode(tools.config.load(args)["miodroid"])
        venus_socket = driver.venus_socket if driver is not None and driver.mode == "venus" else None
        if venus_socket:
            import socket as _socket
            sock = _socket.socket(_socket.AF_UNIX, _socket.SOCK_STREAM)
            try:
                sock.connect(venus_socket)
            except OSError as e:
                logging.error(f"Venus render server socket '{venus_socket}' is not accepting connections ({e.strerror}).")
                logging.error("Start it as your desktop user: systemctl --user enable --now miodroid-venus.service")
                sys.exit(1)
            finally:
                sock.close()
            if os.environ.get("MIODROID_ROOTLESS"):
                session["venus_host_socket"] = venus_socket

    miodroid_data = session["miodroid_data"]""",
    )


def patch_cli_commands() -> None:
    # M14: Non-zero exit codes on stopped sessions in prop.py and app_manager.py:list,
    # and rootless + multi-instance support in bugreport.py.
    replace_exact(
        "tools/actions/prop.py",
        """    except (dbus.DBusException, KeyError):
        logging.error("WayDroid session is stopped")

def set(args):""",
        """    except (dbus.DBusException, KeyError) as e:
        raise RuntimeError("Miodroid session is stopped") from e

def set(args):""",
    )
    replace_exact(
        "tools/actions/prop.py",
        """    except (dbus.DBusException, KeyError):
        logging.error("WayDroid session is stopped")""",
        """    except (dbus.DBusException, KeyError) as e:
        raise RuntimeError("Miodroid session is stopped") from e""",
    )
    replace_exact(
        "tools/actions/app_manager.py",
        """        if session["state"] == "FROZEN":
            cm.Freeze()
    except dbus.DBusException:
        logging.error("WayDroid session is stopped")""",
        """        if session["state"] == "FROZEN":
            cm.Freeze()
    except (dbus.DBusException, KeyError) as e:
        raise RuntimeError("Miodroid session is stopped") from e""",
    )
    replace_exact(
        "tools/actions/app_manager.py",
        '        logging.error("Starting waydroid session")',
        '        logging.info("Starting miodroid session")',
    )

    # M14: Rootless & instance-aware bugreport.py
    Path("tools/actions/bugreport.py").write_text(
        """# Copyright 2025 Alessandro Astone
# SPDX-License-Identifier: GPL-3.0-or-later
import tools.config
import dbus

import logging
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time

MIODROID = sys.argv[0]
TARBALL = "miodroid-bugreport.tar.xz"


def _needs_sudo():
    return not os.environ.get("MIODROID_ROOTLESS") and os.geteuid() != 0


def _sudo_prefix():
    return ["sudo"] if _needs_sudo() else []


def logcat(output_path):
    with open(output_path, "w+") as fd:
        return subprocess.Popen(_sudo_prefix() + [MIODROID, "logcat"], stdout=fd, stderr=sys.stderr, stdin=None)


def dmesg(params, output_path):
    with open(output_path, "w+") as fd:
        return subprocess.Popen(_sudo_prefix() + ["dmesg", "-T"] + params, stdout=fd, stderr=fd, stdin=None)


def miodroid_session(output_path):
    with open(output_path, "w+") as fd:
        return subprocess.Popen([MIODROID, "session", "start"], stdout=fd, stderr=fd, stdin=None, start_new_session=True)


def clear_line():
    sys.stdout.write("\\33[2K\\r")


def sleep_progress(seconds):
    bar_length = 50
    time_increment = 0.1
    spinner_chars = ["|", "/", "-", "\\\\"]

    iteration = 0
    time_slept = 0

    try:
        while time_slept < seconds:
            spinner_char = spinner_chars[iteration % len(spinner_chars)]
            filled_length = int(bar_length * time_slept // seconds)
            sys.stdout.write(f"[{'=' * filled_length}{' ' * (bar_length - filled_length)}] {spinner_char}\\r")
            sys.stdout.flush()

            time.sleep(time_increment)
            time_slept += time_increment
            iteration += 1
        clear_line()
    except KeyboardInterrupt:
        clear_line()
        print("Interrupted.")


def bugreport(args):
    tmp = tempfile.mkdtemp()
    work = args.work

    print(f\"\"\"\\
The following information will be collected:
  - System kernel logs (kmsg, when accessible)
  - Android system and user logs (logcat)
  - Miodroid container manager logs ({args.log})
  - Miodroid configuration files ({work}/*)

The information will be stored on your machine.
\"\"\")

    if _needs_sudo():
        print("Please authenticate as administrator in order to read system logs.\\n")
        try:
            subprocess.run(["sudo", "-v"], check=True)
            print()
        except FileNotFoundError:
            print("The 'sudo' command is not available. Cannot read system logs.")
            shutil.rmtree(tmp)
            return
        except subprocess.CalledProcessError:
            print("Authentication failed or was cancelled.")
            shutil.rmtree(tmp)
            return

    procs = []
    logfiles = []

    def logfile(name):
        file = os.path.join(tmp, name)
        logfiles.append(file)
        return file

    session = None
    try:
        session = tools.helpers.ipc.DBusContainerService().GetSession()
    except dbus.DBusException:
        pass

    if not session:
        print("Miodroid session not found. Trying to start one...")
        procs.append(miodroid_session(logfile("session.txt")))
        sleep_progress(10)
        try:
            session = tools.helpers.ipc.DBusContainerService().GetSession()
        except dbus.DBusException:
            pass

    if session:
        print(
            "\\n\\033[1mPlease try to reproduce the problem now.\\033[0m\\n"
            "Miodroid will collect logs for up to 5 minutes. You may interrupt this operation earlier.\\n"
        )
        procs.append(logcat(logfile("logcat.txt")))
        procs.append(dmesg(["-w"], logfile("dmesg.txt")))
        sleep_progress(5 * 60)
    else:
        print("Session did not start\\n")
        procs.append(dmesg([], logfile("dmesg.txt")))

    for p in procs:
        p.terminate()
    for p in procs:
        p.wait()

    print("Creating archive...")

    try:
        with tarfile.open(TARBALL, "w:xz", preset=9) as tar:
            files = [
                args.log,
                args.config,
                os.path.join(work, "miodroid_base.prop"),
                os.path.join(work, "waydroid.prop"),
                os.path.join(work, "lxc"),
            ] + logfiles

            for f in files:
                try:
                    tar.add(f, arcname=os.path.basename(f), recursive=True)
                except Exception as e:
                    logging.debug(f"Failed to archive {f}: {repr(e)}")
    finally:
        shutil.rmtree(tmp)

    print(f"Created \\033[1m{TARBALL}\\033[0m")
"""
    )


def main() -> None:
    patch_miodroid_net()
    patch_dbus_and_polkit()
    patch_instance()
    patch_socket_proxy()
    patch_rootless()
    patch_gpu_and_images()
    patch_lxc()
    patch_initializer()
    patch_lifecycle_and_session()
    patch_cli_commands()


if __name__ == "__main__":
    main()
