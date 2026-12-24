#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Adapt Shiro836/waydroid-nvidia (v0.4.0) host scripts and generator for Miodroid on NixOS.

Covers:
  - N1: NixOS /run/opengl-driver{,-32}/lib discovery when /etc/ld.so.cache is absent
  - N2: NixOS store paths, systemd drop-in mirror, and nvidia_native.py SHA-256 parity
  - N3: Read-only /nix/store (/etc/miodroid-extra/images) -> writable <work>/images migration
  - N4: Miodroid host rebranding ([miodroid], miodroid.cfg, miodroid_base.prop, -I <instance>)
        while keeping guest Android property names (persist.waydroid.*, /vendor/waydroid.prop)
  - N6: Rootless unprivileged support (MIODROID_ROOTLESS=1) across setup, vendor_image, glibc_shim, driver-mode
  - N7: NixOS /run/wrappers/bin/nvidia-modprobe lookup and rootless device guidance
  - N8: Rootless per-user Venus socket ($XDG_RUNTIME_DIR/miodroid-venus/venus.sock)
  - N9: Automatic simg2img conversion for sparse Android images before debugfs calls
  - N10: World-readable (0755/0644) staged trees for subordinate container UIDs
  - N11: Android 13 (SDK 33) system.img compatibility check
"""

from pathlib import Path
import shutil
import sys


def replace_exact(path: Path, old: str, new: str) -> None:
    text = path.read_text()
    count = text.count(old)
    if count != 1:
        raise RuntimeError(f"{path}: expected 1 match, found {count} for:\n{old[:240]}")
    path.write_text(text.replace(old, new, 1))


def adapt_nvidia_native(nv_lib: Path, miodroid_lib: Path) -> None:
    path = nv_lib / "native/waydroid/nvidia_native.py"

    # 1. Inject dynamic Miodroid work/state/instance/rootless/sparse-image helpers + NixOS GL dirs
    replace_exact(
        path,
        """LD_SO_CACHE = "/etc/ld.so.cache"
OS_RELEASE = "/etc/os-release\"""",
        '''LD_SO_CACHE = "/etc/ld.so.cache"
OS_RELEASE = "/etc/os-release"
NIXOS_GL_DIRS = ((64, "/run/opengl-driver/lib"), (32, "/run/opengl-driver-32/lib"))


def _miodroid_work():
    inst = os.environ.get("MIODROID_INSTANCE", "")
    if inst and not re.fullmatch(r"[a-zA-Z0-9_]{1,48}", inst):
        raise OSError("Invalid MIODROID_INSTANCE {!r}".format(inst))
    suffix = "." + inst if inst else ""
    if os.environ.get("MIODROID_WORK"):
        return os.path.abspath(os.environ["MIODROID_WORK"])
    if os.environ.get("MIODROID_ROOTLESS"):
        xdg = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
        return os.path.abspath(os.path.join(xdg, "miodroid" + suffix))
    return "/var/lib/miodroid" + suffix


def _miodroid_nv_state():
    if os.environ.get("MIODROID_ROOTLESS") or os.environ.get("MIODROID_INSTANCE") or os.environ.get("MIODROID_WORK"):
        return os.path.join(_miodroid_work(), "nvidia")
    return "/var/lib/miodroid-nvidia"


def _miodroid_venus_socket():
    if os.environ.get("MIODROID_VENUS_SOCKET"):
        return os.environ["MIODROID_VENUS_SOCKET"]
    if os.environ.get("MIODROID_ROOTLESS"):
        runtime = os.environ.get("XDG_RUNTIME_DIR") or "/run/user/{}".format(os.getuid())
        return os.path.join(runtime, "miodroid-venus", "venus.sock")
    return "/run/miodroid-venus/venus.sock"


def guest_root():
    return os.path.join(_miodroid_work(), "nv", "guest")


def has_nvidia_gpu(sysfs="/sys/class/drm"):
    try:
        nvidia_render_node(sysfs=sysfs)
        return True
    except OSError:
        return False


def _raw_image_path(image):
    """Return a raw ext4 path for `image`, unsparsing Android sparse images (0x3aff26ed) into <work>/raw-images."""
    import subprocess
    try:
        with open(image, "rb") as f:
            magic = f.read(4)
    except OSError:
        return image
    if magic != b"\\x3a\\xff\\x26\\xed":
        return image
    real = os.path.realpath(image)
    st = os.stat(real)
    cache_dir = os.path.join(_miodroid_work(), "raw-images")
    os.makedirs(cache_dir, exist_ok=True)
    digest = hashlib.sha256(
        os.fsencode(image) + b"\\0" + os.fsencode(real) + str((st.st_size, st.st_mtime_ns, False)).encode()
    ).hexdigest()
    raw = os.path.join(cache_dir, digest + ".img")
    if not os.path.isfile(raw):
        tmp = "{}.tmp-{}".format(raw, os.getpid())
        try:
            if os.path.exists(tmp):
                os.unlink(tmp)
            subprocess.run(["simg2img", real, tmp], check=True)
            os.chmod(tmp, 0o644)
            os.replace(tmp, raw)
        except BaseException:
            if os.path.exists(tmp):
                os.unlink(tmp)
            raise
    return raw''',
    )

    # 2. Update default paths & command strings to Miodroid
    replace_exact(
        path,
        'DEPLOY = "sudo waydroid-nvidia-setup --mode glibc-shim, or dev/native-deploy in a dev checkout"',
        'DEPLOY = ("miodroid-nvidia-setup --mode glibc-shim" if os.environ.get("MIODROID_ROOTLESS") else "sudo miodroid-nvidia-setup --mode glibc-shim")',
    )
    replace_exact(
        path,
        'ANGLE_GUEST_ROOT = "/var/lib/waydroid/nv/guest"',
        "ANGLE_GUEST_ROOT = guest_root()",
    )
    replace_exact(
        path,
        """SETUP = "sudo waydroid-nvidia-setup"
# Fixed conventions, the one place they are defined (read at call time: tests point them elsewhere).
ROOT_LINKS = {"nvidia-prolapse": "/var/lib/waydroid/nvidia-prolapse",
              "glibc-shim": "/var/lib/waydroid/nvidia-glibc-shim"}
VENUS_SOCKET = "/run/waydroid-venus/venus.sock"
# Default glibc-shim staging tree written by dev/native-deploy (the glibc-shim link points at it).
GLIBC_SHIM_STAGING = "/var/lib/waydroid/nvidia-glibc-shim-staging"
# The privileged helper (packaging/native/wd-native, one NOPASSWD sudoers rule): the packaged copy, or a
# developer's root-owned copy; WD_NATIVE_HELPER overrides. Only used in messages here.
WD_NATIVE_HELPERS = ("/usr/lib/waydroid-nvidia/wd-native", "/usr/local/sbin/wd-native")""",
        f"""SETUP = "miodroid-nvidia-setup" if os.environ.get("MIODROID_ROOTLESS") else "sudo miodroid-nvidia-setup"
# Fixed conventions, derived from the active Miodroid work/instance/rootless environment.
ROOT_LINKS = {{"nvidia-prolapse": os.path.join(_miodroid_work(), "nvidia-prolapse"),
              "glibc-shim": os.path.join(_miodroid_work(), "nvidia-glibc-shim")}}
VENUS_SOCKET = _miodroid_venus_socket()
GLIBC_SHIM_STAGING = os.path.join(_miodroid_work(), "nvidia-glibc-shim-staging")
WD_NATIVE_HELPERS = ("{nv_lib}/wd-native", "/usr/local/sbin/wd-native")""",
    )
    replace_exact(
        path,
        """RENAMED_MODES = {"rust-driver": ("nvidia-prolapse", "/var/lib/waydroid/nvidia-rust-driver")}
RETIRED_KEYS = (LEGACY_ROOT_KEY, "nvidia_rust_driver_root", "nvidia_glibc_shim_root", "nvidia_venus_socket")
NVIDIA_KEYS = (MODE_KEY, GL_KEY, LAYOUT_KEY, INSTALL_KEY) + RETIRED_KEYS
CFG_PATH = "/var/lib/waydroid/waydroid.cfg"
SWITCH_TOOL = "dev/driver-mode set MODE [--native-gl on|off] (waydroid-nvidia checkout)\"""",
        """RENAMED_MODES = {"rust-driver": ("nvidia-prolapse", os.path.join(_miodroid_work(), "nvidia-rust-driver"))}
RETIRED_KEYS = (LEGACY_ROOT_KEY, "nvidia_rust_driver_root", "nvidia_glibc_shim_root", "nvidia_venus_socket")
NVIDIA_KEYS = (MODE_KEY, GL_KEY, LAYOUT_KEY, INSTALL_KEY) + RETIRED_KEYS
CFG_PATH = os.path.join(_miodroid_work(), "miodroid.cfg")
SWITCH_TOOL = SETUP + " --mode MODE [--native-gl on|off]\"""",
    )
    replace_exact(
        path,
        """def _cfg_error(text):
    return OSError("NVIDIA driver mode: {} ({}; then 'waydroid upgrade -o', or {})".format(
        text, CFG_PATH + " [waydroid]", SWITCH_TOOL))""",
        """def _cfg_error(text):
    return OSError("NVIDIA driver mode: {} ({}; then 'miodroid upgrade -o', or {})".format(
        text, CFG_PATH + " [miodroid]", SWITCH_TOOL))""",
    )

    # 3. N1: NixOS /run/opengl-driver{,-32}/lib fallback in read_ld_cache() + NixOS lib32_remedy()
    replace_exact(
        path,
        """def read_ld_cache(path=None):
    \"\"\"[(flags, soname, path)] of glibc's loader cache (format 1.1, alone or after the old format).

    path defaults to LD_SO_CACHE, read at call time (tests point it at a fake cache).\"\"\"
    import struct
    path = path or LD_SO_CACHE
    try:
        with open(path, "rb") as f:
            d = f.read()
    except OSError as e:
        raise OSError("NVIDIA driver mode glibc-shim: cannot read the loader cache {} ({}); run ldconfig".format(
            path, e.strerror))""",
        """def _scan_nixos_gl_dirs():
    override = os.environ.get("MIODROID_OPENGL_DRIVER_DIRS")
    if override:
        pairs = []
        for item in override.split(":"):
            if "=" in item:
                b, d = item.split("=", 1)
                pairs.append((int(b), d))
        dirs = tuple(pairs)
    else:
        dirs = NIXOS_GL_DIRS
    entries = []
    for bits, libdir in dirs:
        if not os.path.isdir(libdir):
            continue
        flags = LD_CACHE_FLAGS[bits]
        for name in sorted(os.listdir(libdir)):
            if ".so" not in name:
                continue
            full = os.path.join(libdir, name)
            try:
                if os.path.isfile(full) and _elf_class(full) == bits:
                    entries.append((flags, name, os.path.realpath(full)))
            except OSError:
                continue
    return entries


def read_ld_cache(path=None):
    \"\"\"[(flags, soname, path)] of glibc's loader cache, or NixOS /run/opengl-driver{,-32}/lib when absent.\"\"\"
    import struct
    if path is None and (os.environ.get("MIODROID_OPENGL_DRIVER_DIRS") or not os.path.exists(LD_SO_CACHE)):
        nixos_entries = _scan_nixos_gl_dirs()
        if nixos_entries:
            return nixos_entries
    path = path or LD_SO_CACHE
    try:
        with open(path, "rb") as f:
            d = f.read()
    except OSError as e:
        raise OSError("NVIDIA driver mode glibc-shim: cannot read {} ({}) and found no libraries in "
                      "/run/opengl-driver/lib (on NixOS enable hardware.graphics and NVIDIA drivers)".format(
                          path, e.strerror))""",
    )
    replace_exact(
        path,
        """    if "arch" in ids:
        return ("on Arch: install lib32-nvidia-utils (the lib32 package of your driver branch, e.g. "
                "lib32-nvidia-580xx-utils; needs the multilib repository)")""",
        """    if "nixos" in ids:
        return "on NixOS: set hardware.graphics.enable32Bit = true; in your NixOS configuration and rebuild"
    if "arch" in ids:
        return ("on Arch: install lib32-nvidia-utils (the lib32 package of your driver branch, e.g. "
                "lib32-nvidia-580xx-utils; needs the multilib repository)")""",
    )

    # 4. N9: Sparse Android image support in _debugfs
    replace_exact(
        path,
        """def _debugfs(image, request):
    \"\"\"stdout of `debugfs -R request image` (read-only open); raises OSError on failure.\"\"\"
    import subprocess
    try:
        # the C locale: the listing is parsed, and waydroid-container.service runs in the system's locale
        out = subprocess.run(["debugfs", "-R", request, image], capture_output=True, timeout=60,
                             env=dict(os.environ, LC_ALL="C"))""",
        """def _debugfs(image, request):
    \"\"\"stdout of `debugfs -R request image` (read-only open); raises OSError on failure.\"\"\"
    import subprocess
    raw_image = _raw_image_path(image)
    try:
        out = subprocess.run(["debugfs", "-R", request, raw_image], capture_output=True, timeout=60,
                             env=dict(os.environ, LC_ALL="C"))""",
    )

    # 5. N4 & N7: Render device alias/unit + NixOS /run/wrappers/bin/nvidia-modprobe + rootless remedy
    replace_exact(
        path,
        """RENDER_DEVICE_ALIAS = "/sys/subsystem/waydroid_nvidia/render"   # SYSTEMD_ALIAS in 70-waydroid-nvidia-gpu.rules
RENDER_DEVICE_UNIT = "sys-subsystem-waydroid_nvidia-render.device"   # systemd-escape --path --suffix=device""",
        """RENDER_DEVICE_ALIAS = "/sys/subsystem/miodroid_nvidia/render"
RENDER_DEVICE_UNIT = "sys-subsystem-miodroid_nvidia-render.device\"""",
    )
    replace_exact(
        path,
        """    if missing:
        tool = which(NVIDIA_MODPROBE)
        if not tool:""",
        """    if missing:
        wrapper = "/run/wrappers/bin/" + NVIDIA_MODPROBE
        tool = wrapper if os.path.isfile(wrapper) and os.access(wrapper, os.X_OK) else which(NVIDIA_MODPROBE)
        if os.environ.get("MIODROID_ROOTLESS") and (not tool or not (os.stat(tool).st_mode & 0o4000)):
            raise OSError("NVIDIA GPU: {} missing in rootless mode and no setuid {} is available. "
                          "Enable virtualisation.miodroid-rootless.nvidia.enable = true on your NixOS host "
                          "(or run 'sudo nvidia-modprobe -c 0 -m') so /dev/nvidia* exist before starting "
                          "the rootless container.".format(", ".join(missing), NVIDIA_MODPROBE))
        if not tool:""",
    )

    # 6. N4: Dynamic state/bundle/cfg section in vendor-image & load_cfg
    replace_exact(
        path,
        'SOURCE_RM_BACKUPS = "/var/lib/waydroid/before-source-native-*"',
        'SOURCE_RM_BACKUPS = os.path.join(_miodroid_work(), "before-source-native-*")',
    )
    replace_exact(
        path,
        'VENDOR_IMAGE_STATE = "/var/lib/waydroid-nvidia/vendor-image"',
        'VENDOR_IMAGE_STATE = os.path.join(_miodroid_nv_state(), "vendor-image")',
    )
    replace_exact(
        path,
        """IMAGES_PATH = "/var/lib/waydroid/images"
# The installed package's release bundle: when present, the image must carry exactly it.
PACKAGED_BUNDLE_RECORD = "/usr/lib/waydroid-nvidia/native/release/BUILD-RECORD.json"
RESTORE_OFFICIAL = "sudo waydroid-nvidia-setup --restore-official-vendor\"""",
        f"""IMAGES_PATH = os.path.join(_miodroid_work(), "images")
PACKAGED_BUNDLE_RECORD = "{nv_lib}/native/release/BUILD-RECORD.json"
RESTORE_OFFICIAL = SETUP + " --restore-official-vendor\"""",
    )
    replace_exact(
        path,
        """    section = lambda name: dict(cfg[name]) if cfg.has_section(name) else {}
    return section("waydroid"), section("properties")""",
        """    section = lambda name: dict(cfg[name]) if cfg.has_section(name) else {}
    main_sec = section("miodroid") if cfg.has_section("miodroid") else section("waydroid")
    return main_sec, section("properties")""",
    )

    # Ensure mode 0644 so wrapPythonProgramsIn does not turn nvidia_native.py into a C ELF wrapper,
    # and keep both copies byte-identical (checked by dev/source-native at runtime).
    path.chmod(0o644)
    dest = miodroid_lib / "tools/helpers/nvidia_native.py"
    shutil.copyfile(path, dest)
    dest.chmod(0o644)


def adapt_release_gate(nv_lib: Path) -> None:
    path = nv_lib / "native/packaging/native/release_gate.py"
    replace_exact(
        path,
        """BUNDLE = Path('/usr/lib/waydroid-nvidia/native/release')
LOG_ROOT = Path('/var/lib/waydroid-nvidia')""",
        f"""def _load_native():
    import importlib.machinery, importlib.util
    p = REPO / 'waydroid/nvidia_native.py'
    loader = importlib.machinery.SourceFileLoader('nvidia_native_rg', str(p))
    spec = importlib.util.spec_from_loader('nvidia_native_rg', loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod

BUNDLE = Path('{nv_lib}/native/release')
LOG_ROOT = Path(_load_native()._miodroid_nv_state())""",
    )
    # N9 & N11: Unsparse system.img if sparse, and check Android 13 (SDK 33) compatibility
    replace_exact(
        path,
        """def _dump(image, source, dest):
    dest.unlink(missing_ok=True)
    subprocess.run(['debugfs', '-R', f'dump {source} {dest}', str(image)], capture_output=True, check=True)
    return dest.is_file() and dest.stat().st_size > 0""",
        """def _dump(image, source, dest):
    dest.unlink(missing_ok=True)
    raw = _load_native()._raw_image_path(str(image))
    subprocess.run(['debugfs', '-R', f'dump {source} {dest}', str(raw)], capture_output=True, check=True)
    return dest.is_file() and dest.stat().st_size > 0""",
    )
    replace_exact(
        path,
        """    bits = 64 if sub == 'lib64' else 32
    dest.mkdir(parents=True, exist_ok=True)""",
        """    bits = 64 if sub == 'lib64' else 32
    dest.mkdir(parents=True, exist_ok=True)
    bprop = dest / '.system-build.prop'
    if _dump(system_img, '/system/build.prop', bprop):
        props = dict(
            line.split('=', 1)
            for line in bprop.read_text(errors='replace').splitlines()
            if '=' in line and not line.lstrip().startswith('#')
        )
        bprop.unlink(missing_ok=True)
        sdk = (props.get('ro.system.build.version.sdk') or props.get('ro.build.version.sdk') or '').strip()
        if sdk and sdk != '33':
            raise RuntimeError(
                f'{system_img} is Android SDK {sdk} ({props.get("ro.system.build.id", "unknown")}), '
                'but Shiro836/waydroid-nvidia v0.2.0 supports LineageOS 20 (Android 13, SDK 33, x86_64) only. '
                'Use the LineageOS 20 image bundle (robotnix-image or miodroid-images.a13 / l20-nvidia).'
            )""",
    )
    replace_exact(
        path,
        "def run(sn, native, bundle=BUNDLE, images=Path('/var/lib/waydroid/images'), log_root=LOG_ROOT, vendor_image=None):",
        """def run(sn, native, bundle=BUNDLE, images=None, log_root=LOG_ROOT, vendor_image=None):
    if images is None:
        images = Path(native.IMAGES_PATH)""",
    )


def adapt_vendor_image(nv_lib: Path) -> None:
    path = nv_lib / "native/packaging/native/vendor_image.py"
    replace_exact(
        path,
        """CFG = Path('/var/lib/waydroid/waydroid.cfg')
WORK = Path('/var/lib/waydroid')""",
        """# Initialized after loading nvidia_native below so MIODROID_WORK / MIODROID_INSTANCE / MIODROID_ROOTLESS apply.
CFG = None
WORK = None""",
    )
    replace_exact(
        path,
        "native = _load(REPO / 'waydroid/nvidia_native.py', 'nvidia_native')",
        """native = _load(REPO / 'waydroid/nvidia_native.py', 'nvidia_native')
WORK = Path(native._miodroid_work())
CFG = Path(native.CFG_PATH)""",
    )
    replace_exact(
        path,
        """def read_cfg():
    cp = configparser.ConfigParser()
    cp.optionxform = str
    if not cp.read(CFG):
        raise RuntimeError(f'cannot read {CFG}: run `waydroid init` first')
    for section in ('waydroid', 'properties'):
        if not cp.has_section(section):
            cp.add_section(section)
    return cp""",
        """def read_cfg():
    cp = configparser.ConfigParser()
    cp.optionxform = str
    if not cp.read(CFG):
        raise RuntimeError(f'cannot read {CFG}: run `miodroid init` first')
    for section in ('miodroid', 'properties'):
        if not cp.has_section(section):
            cp.add_section(section)
    return cp""",
    )
    replace_exact(
        path,
        """def image_file(image, path, dest):
    \"\"\"Dump one file out of an ext4 image (debugfs, read-only).\"\"\"
    dest.unlink(missing_ok=True)
    subprocess.run(['debugfs', '-R', f'dump {path} {dest}', str(image)], capture_output=True, check=True)""",
        """def image_file(image, path, dest):
    \"\"\"Dump one file out of an ext4 image (debugfs, read-only).\"\"\"
    dest.unlink(missing_ok=True)
    raw = native._raw_image_path(str(image))
    subprocess.run(['debugfs', '-R', f'dump {path} {dest}', str(raw)], capture_output=True, check=True)""",
    )
    # N6, N3, N9, N10: Rootless support + EROFS-safe read-only store images_path migration + cache cleanup
    replace_exact(
        path,
        """def install(args):
    if os.geteuid() != 0:
        raise RuntimeError('install needs root (sudo waydroid-nvidia-setup)')
    container_stopped()""",
        """def _clear_mutable_image_caches():
    for rel in ('overlay_rw/vendor', 'overlay_work/vendor'):
        p = WORK / rel
        if p.is_dir():
            shutil.rmtree(p, ignore_errors=True)
            p.mkdir(parents=True, exist_ok=True)
    raw_dir = WORK / 'raw-images'
    if raw_dir.is_dir():
        for img in raw_dir.glob('*.img'):
            img.unlink(missing_ok=True)


def install(args):
    if not os.environ.get('MIODROID_ROOTLESS') and os.geteuid() != 0:
        raise RuntimeError('install needs root (sudo miodroid-nvidia-setup)')
    container_stopped()""",
    )
    replace_exact(
        path,
        """    cp = read_cfg()
    w = cp['waydroid']
    images = Path(w.get('images_path') or native.IMAGES_PATH)
    live = images / 'vendor.img'
    system_img = images / 'system.img'
    if not system_img.is_file():
        raise RuntimeError(f'{system_img} missing: run `waydroid init` first')""",
        """    cp = read_cfg()
    w = cp['miodroid']
    orig_images = Path(w.get('images_path') or native.IMAGES_PATH)
    orig_system = orig_images / 'system.img'
    orig_vendor = orig_images / 'vendor.img'
    if not orig_system.is_file():
        raise RuntimeError(f'{orig_system} missing: run `miodroid init` first')
    readonly_source_images = None
    if not os.access(orig_images, os.W_OK):
        # N3: NixOS /etc/miodroid-extra/images (or /nix/store) is read-only.
        # Stage <work>/images with a symlink to the store system.img so vendor.img is writable.
        readonly_source_images = orig_images
        images = WORK / 'images'
        images.mkdir(parents=True, exist_ok=True)
        os.chmod(images, 0o755)
        sys_link = images / 'system.img'
        real_sys = Path(os.path.realpath(orig_system))
        if sys_link.is_symlink() or sys_link.exists():
            if not sys_link.is_symlink() or Path(os.path.realpath(sys_link)) != real_sys:
                sys_link.unlink()
                sys_link.symlink_to(real_sys)
        else:
            sys_link.symlink_to(real_sys)
        say(f'{orig_images} is read-only; staging writable images directory {images} (system.img -> {real_sys})')
    else:
        images = orig_images
    live = images / 'vendor.img'
    system_img = images / 'system.img'""",
    )
    replace_exact(
        path,
        """    shutil.copy2(CFG, backup / 'waydroid.cfg')""",
        """    shutil.copy2(CFG, backup / 'miodroid.cfg')""",
    )
    replace_exact(
        path,
        """    official = state / 'official'
    live_props = native.image_build_props(str(live)) if live.is_file() else {}
    previous = images / '.vendor.img.previous'
    previous.unlink(missing_ok=True)
    moved_official = False
    if live.is_file() and native.VERSION_PROP not in live_props:
        if (official / 'vendor.img').exists():
            say(f'replacing the earlier official backup in {official} with the current official image')
        official.mkdir(parents=True, exist_ok=True)
        os.chmod(official, 0o700)
        info = {'vendor_ota': w.get('vendor_ota'), 'vendor_datetime': w.get('vendor_datetime'),
                'sha256': sha256(live), 'fingerprint': live_props.get('ro.vendor.build.fingerprint'),
                'saved': now(), 'from': str(live)}
        os.replace(live, official / 'vendor.img.tmp') if os.stat(live).st_dev == os.stat(official).st_dev \\
            else shutil.copy2(live, official / 'vendor.img.tmp')
        os.replace(official / 'vendor.img.tmp', official / 'vendor.img')
        write_json(official / 'official.json', info)
        moved_official = True
        say(f'official vendor image kept in {official} (restore: sudo waydroid-nvidia-setup --restore-official-vendor)')
    elif live.is_file():
        os.replace(live, previous)""",
        """    official = state / 'official'
    source_vendor = live if live.is_file() else (orig_vendor if readonly_source_images and orig_vendor.is_file() else None)
    live_props = native.image_build_props(str(source_vendor)) if source_vendor else {}
    previous = images / '.vendor.img.previous'
    previous.unlink(missing_ok=True)
    moved_official = False
    if source_vendor and native.VERSION_PROP not in live_props:
        if (official / 'vendor.img').exists():
            say(f'replacing the earlier official backup in {official} with the current official image')
        official.mkdir(parents=True, exist_ok=True)
        os.chmod(official, 0o755)
        real_vendor = Path(os.path.realpath(source_vendor))
        info = {'vendor_ota': w.get('vendor_ota'), 'vendor_datetime': w.get('vendor_datetime'),
                'sha256': sha256(real_vendor), 'fingerprint': live_props.get('ro.vendor.build.fingerprint'),
                'saved': now(), 'from': str(source_vendor),
                'original_images_path': str(readonly_source_images) if readonly_source_images else None}
        if source_vendor == live and not live.is_symlink() and os.stat(live).st_dev == os.stat(official).st_dev:
            os.replace(live, official / 'vendor.img.tmp')
        else:
            shutil.copy2(real_vendor, official / 'vendor.img.tmp')
            if source_vendor == live:
                live.unlink(missing_ok=True)
        os.chmod(official / 'vendor.img.tmp', 0o644)
        os.replace(official / 'vendor.img.tmp', official / 'vendor.img')
        write_json(official / 'official.json', info)
        moved_official = not bool(readonly_source_images)
        say(f'official vendor image kept in {official} (restore: {native.RESTORE_OFFICIAL})')
    elif live.is_file():
        os.replace(live, previous)""",
    )
    replace_exact(
        path,
        """        cfg = dmt.switched(read_cfg(), 'nvidia-prolapse', gl, say=say, install='vendor-image')
        cw = cfg['waydroid']
        if cw.get('vendor_ota') != channel_url:
            say(f'vendor_ota = {channel_url} (was {cw.get("vendor_ota")})')
        cw['vendor_ota'] = channel_url
        cw['vendor_datetime'] = str(entry['datetime'])
        if cw.get(native.LAYOUT_KEY):
            say(f'dropping {native.LAYOUT_KEY} (the vendor image binds nothing from /var/lib/waydroid/nv/guest)')
            del cw[native.LAYOUT_KEY]
        new_text = render(cfg)
        if dmt.identity(old_text) != dmt.identity(new_text) or not old or old['vendor_img']['sha256'] != image_sha:
            srcn.invalidate_caches(backup)          # another driver: fresh HWUI/EGL shader caches
        srcn.write_atomic(CFG, new_text)
        subprocess.run([*srcn.waydroid_argv(), 'upgrade', '-o'], check=True)
        srcn.OVERRIDE.parent.mkdir(parents=True, exist_ok=True)
        srcn.write_atomic(srcn.OVERRIDE, srcn.render_override(None))
        subprocess.run(['systemctl', 'daemon-reload'], check=True)
        dmt.verify_active()""",
        """        cfg = dmt.switched(read_cfg(), 'nvidia-prolapse', gl, say=say, install='vendor-image')
        cw = cfg['miodroid']
        cw['images_path'] = str(images)
        if cw.get('vendor_ota') != channel_url:
            say(f'vendor_ota = {channel_url} (was {cw.get("vendor_ota")})')
        cw['vendor_ota'] = channel_url
        cw['vendor_datetime'] = str(entry['datetime'])
        if cw.get(native.LAYOUT_KEY):
            say(f'dropping {native.LAYOUT_KEY} (the vendor image binds nothing from {native.guest_root()})')
            del cw[native.LAYOUT_KEY]
        new_text = render(cfg)
        if dmt.identity(old_text) != dmt.identity(new_text) or not old or old['vendor_img']['sha256'] != image_sha:
            srcn.invalidate_caches(backup)
        _clear_mutable_image_caches()
        srcn.write_atomic(CFG, new_text)
        subprocess.run([*srcn.waydroid_argv(), 'upgrade', '-o'], check=True)
        srcn.OVERRIDE.parent.mkdir(parents=True, exist_ok=True)
        srcn.write_atomic(srcn.OVERRIDE, srcn.render_override(None))
        if not os.environ.get('MIODROID_ROOTLESS') and shutil.which('systemctl'):
            subprocess.run(['systemctl', 'daemon-reload'], check=False)
        dmt.verify_active()""",
    )
    replace_exact(
        path,
        """        shutil.copy2(backup / 'waydroid.cfg', CFG)""",
        """        shutil.copy2(backup / 'miodroid.cfg', CFG)""",
    )
    replace_exact(
        path,
        """        subprocess.run(['systemctl', 'daemon-reload'])
        subprocess.run([*srcn.waydroid_argv(), 'upgrade', '-o'])""",
        """        if not os.environ.get('MIODROID_ROOTLESS') and shutil.which('systemctl'):
            subprocess.run(['systemctl', 'daemon-reload'], check=False)
        subprocess.run([*srcn.waydroid_argv(), 'upgrade', '-o'])""",
    )
    replace_exact(
        path,
        """def restore_official(args):
    if os.geteuid() != 0:
        raise RuntimeError('restore-official needs root (sudo waydroid-nvidia-setup --restore-official-vendor)')
    container_stopped()
    state = state_dir()
    official = state / 'official'
    cp = read_cfg()
    w = cp['waydroid']
    images = Path(w.get('images_path') or native.IMAGES_PATH)
    live = images / 'vendor.img'
    live_props = native.image_build_props(str(live)) if live.is_file() else {}
    if live.is_file() and native.VERSION_PROP not in live_props:
        say(f'{live} is already an official vendor image ({native.describe_image(live_props)})')
    else:
        if not (official / 'vendor.img').is_file() or not (official / 'official.json').is_file():
            raise RuntimeError(f'no official vendor image backup in {official}. Remedy: sudo waydroid init -f '
                               '(downloads the official images again; apps and data are kept)')
        info = json.loads((official / 'official.json').read_text())
        if sha256(official / 'vendor.img') != info['sha256']:
            raise RuntimeError(f'{official}/vendor.img differs from its record; Remedy: sudo waydroid init -f')
        os.replace(official / 'vendor.img', live) if os.stat(official).st_dev == os.stat(images).st_dev \\
            else shutil.copy2(official / 'vendor.img', live)
        w['vendor_ota'] = info['vendor_ota'] or w.get('vendor_ota', '')
        w['vendor_datetime'] = info['vendor_datetime'] or '0'
        sn().write_atomic(CFG, render(cp))
        (official / 'official.json').unlink()
        (official / 'vendor.img').unlink(missing_ok=True)
        say(f'official vendor image back in place ({info["fingerprint"]}); vendor_ota = {w["vendor_ota"]}')
    for name in state_files():
        (state / name).unlink(missing_ok=True)""",
        """def restore_official(args):
    if not os.environ.get('MIODROID_ROOTLESS') and os.geteuid() != 0:
        raise RuntimeError(f'restore-official needs root ({native.RESTORE_OFFICIAL})')
    container_stopped()
    state = state_dir()
    official = state / 'official'
    cp = read_cfg()
    w = cp['miodroid']
    images = Path(w.get('images_path') or native.IMAGES_PATH)
    live = images / 'vendor.img'
    live_props = native.image_build_props(str(live)) if live.is_file() else {}
    if live.is_file() and native.VERSION_PROP not in live_props:
        say(f'{live} is already an official vendor image ({native.describe_image(live_props)})')
    else:
        if not (official / 'vendor.img').is_file() or not (official / 'official.json').is_file():
            raise RuntimeError(f'no official vendor image backup in {official}. Remedy: miodroid init -f '
                               '(downloads/links the official images again; apps and data are kept)')
        info = json.loads((official / 'official.json').read_text())
        if sha256(official / 'vendor.img') != info['sha256']:
            raise RuntimeError(f'{official}/vendor.img differs from its record; Remedy: miodroid init -f')
        orig_dir = info.get('original_images_path')
        if orig_dir and (Path(orig_dir) / 'system.img').is_file() and (Path(orig_dir) / 'vendor.img').is_file():
            live.unlink(missing_ok=True)
            w['images_path'] = orig_dir
        else:
            os.replace(official / 'vendor.img', live) if os.stat(official).st_dev == os.stat(images).st_dev \\
                else shutil.copy2(official / 'vendor.img', live)
            os.chmod(live, 0o644)
        w['vendor_ota'] = info['vendor_ota'] or w.get('vendor_ota', '')
        w['vendor_datetime'] = info['vendor_datetime'] or '0'
        _clear_mutable_image_caches()
        sn().write_atomic(CFG, render(cp))
        (official / 'official.json').unlink()
        (official / 'vendor.img').unlink(missing_ok=True)
        say(f'official vendor image back in place ({info["fingerprint"]}); vendor_ota = {w["vendor_ota"]}')
    for name in state_files():
        (state / name).unlink(missing_ok=True)""",
    )
    replace_exact(
        path,
        "    w = dict(cp['waydroid'])",
        "    w = dict(cp['miodroid'])",
    )


def adapt_glibc_shim(nv_lib: Path) -> None:
    path = nv_lib / "native/packaging/native/glibc_shim.py"
    replace_exact(
        path,
        "SETUP = 'sudo waydroid-nvidia-setup --mode glibc-shim'",
        "SETUP = ('miodroid-nvidia-setup --mode glibc-shim' if os.environ.get('MIODROID_ROOTLESS') else 'sudo miodroid-nvidia-setup --mode glibc-shim')",
    )
    replace_exact(
        path,
        "def gate(bundle, root, closures, images=Path('/var/lib/waydroid/images'), log_root=Path('/var/lib/waydroid-nvidia')):",
        """def _configured_images():
    try:
        w, _ = native.load_cfg(native.CFG_PATH)
        return Path(w.get('images_path') or native.IMAGES_PATH)
    except OSError:
        return Path(native.IMAGES_PATH)


def gate(bundle, root, closures, images=None, log_root=None):
    images = Path(images) if images is not None else _configured_images()
    log_root = Path(log_root) if log_root is not None else Path(native._miodroid_nv_state())""",
    )
    replace_exact(
        path,
        """    if os.geteuid() != 0:
        raise Refused('stage needs root (it writes under /var/lib/waydroid)')""",
        """    if not os.environ.get('MIODROID_ROOTLESS') and os.geteuid() != 0:
        raise Refused(f'stage needs root (it writes under {native._miodroid_work()})')""",
    )


def adapt_source_native_and_driver_mode(out: Path, nv_lib: Path, wd_python: str) -> None:
    sn_path = nv_lib / "native/dev/source-native"
    dm_path = nv_lib / "native/dev/driver-mode"

    # Patch shebangs first (NixOS has no /usr/bin/env)
    for script in (
        sn_path,
        dm_path,
        nv_lib / "native/packaging/native/vendor_image.py",
        nv_lib / "native/packaging/native/glibc_shim.py",
        nv_lib / "native/packaging/native/release_gate.py",
    ):
        lines = script.read_text().splitlines(True)
        if lines and lines[0] == "#!/usr/bin/env python3\n":
            lines[0] = f"#!{wd_python}\n"
            script.write_text("".join(lines))
        assert lines and lines[0] == f"#!{wd_python}\n", f"unexpected shebang in {script}: {lines[0]!r}"
        script.chmod(0o755)

    # Adapt dev/source-native
    replace_exact(
        sn_path,
        """CFG = Path('/var/lib/waydroid/waydroid.cfg')
NODES = Path('/var/lib/waydroid/lxc/waydroid/config_nodes')
OVERRIDE = Path('/etc/systemd/system/waydroid-container.service.d/source-native.conf')
# alpm-hooks(5) "OVERRIDING HOOKS": a file of the same name in a higher-priority hook directory
# (pacman.conf(5) HookDir, default /etc/pacman.d/hooks) replaces the packaged one.
HOOK = Path('/etc/pacman.d/hooks/90-waydroid-nvidia-prolapse.hook')
PACKAGED_HOOK = Path('/usr/share/libalpm/hooks/90-waydroid-nvidia-prolapse.hook')
LEGACY_SETUP = '/usr/bin/waydroid-nvidia-prolapse-setup'
PYTHON = '/usr/bin/python3'
RUNNER = DRIVER / 'tests/vulkan/run.py'   # its programs: <driver>/tests/vulkan/build.py
RUNNER_ARGS = ('--run', '--target', 'all', '--suite', 'all')
LXC_PATH = ('-P', '/var/lib/waydroid/lxc', '-n', 'waydroid')
UNIT = 'waydroid-container.service'
# == nvidia_native.RENDER_DEVICE_UNIT: the NVIDIA render node (SYSTEMD_ALIAS in 70-waydroid-nvidia-gpu.rules)
RENDER_UNIT = 'sys-subsystem-waydroid_nvidia-render.device'
BACKUPS = '/var/lib/waydroid/before-source-native-*'
FORBIDDEN_MAPS = ('libnvidia-', 'libEGL_nvidia', 'libnvglibc')
REQUIRED_MAPS = ('libvulkan_nouveau.so', 'libnv_bionic_native.so')
NVRM_REQUIRED_MAPS = ('libgallium_dri_nvrm.so', 'libnv_bionic_native.so')
MANIFEST = 'source-rm.json'   # == nvidia_native.SOURCE_RM_MANIFEST; the hook works without that module
MEDIA = DRIVER / 'media'
MEDIA_OUT = DRIVER / 'build/media-c2/out'
MEDIA_SERVICE_BIN = MEDIA_OUT / 'bin/android.hardware.media.c2@1.2-service-nvprolapse'
IMAGES = Path('/var/lib/waydroid/images')
VNDK_APEX = '/system/apex/com.android.vndk.current/lib64'
# LLNDK libraries the vendor namespace reaches in /system/lib64 (same list as media/vndk/build.sh verify)
LLNDK = ('libc.so', 'libm.so', 'libdl.so', 'liblog.so', 'libnativewindow.so', 'libsync.so', 'libvndksupport.so',
         'libandroid_net.so', 'libbinder_ndk.so', 'libmediandk.so', 'libvulkan.so', 'libEGL.so', 'libGLESv1_CM.so',
         'libGLESv2.so', 'libGLESv3.so', 'libselinux.so')
""",
        f"""def _boot_native():
    spec = importlib.util.spec_from_file_location('nvidia_native_sn', REPO / 'waydroid/nvidia_native.py')
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

_BOOT_NV = _boot_native()
_WORK_DIR = Path(_BOOT_NV._miodroid_work())
_STATE_DIR = Path(_BOOT_NV._miodroid_nv_state())
CFG = Path(_BOOT_NV.CFG_PATH)
NODES = _WORK_DIR / 'lxc/miodroid/config_nodes'
OVERRIDE = _STATE_DIR / 'systemd/miodroid-container.service.d/source-native.conf'
HOOK = _STATE_DIR / 'pacman.d/hooks/90-miodroid-nvidia-prolapse.hook'
PACKAGED_HOOK = Path('{nv_lib}/hooks/90-miodroid-nvidia-prolapse.hook')
LEGACY_SETUP = '{out}/bin/miodroid-nvidia-setup'
PYTHON = '{wd_python}'
RUNNER = DRIVER / 'tests/vulkan/run.py'
RUNNER_ARGS = ('--run', '--target', 'all', '--suite', 'all')
LXC_PATH = ('-P', str(_WORK_DIR / 'lxc'), '-n', 'miodroid')
UNIT = 'miodroid-container.service'
RENDER_UNIT = 'sys-subsystem-miodroid_nvidia-render.device'
BACKUPS = str(_WORK_DIR / 'before-source-native-*')
FORBIDDEN_MAPS = ('libnvidia-', 'libEGL_nvidia', 'libnvglibc')
REQUIRED_MAPS = ('libvulkan_nouveau.so', 'libnv_bionic_native.so')
NVRM_REQUIRED_MAPS = ('libgallium_dri_nvrm.so', 'libnv_bionic_native.so')
MANIFEST = 'source-rm.json'
MEDIA = DRIVER / 'media'
MEDIA_OUT = DRIVER / 'build/media-c2/out'
MEDIA_SERVICE_BIN = MEDIA_OUT / 'bin/android.hardware.media.c2@1.2-service-nvprolapse'
IMAGES = Path(_BOOT_NV.IMAGES_PATH)
VNDK_APEX = '/system/apex/com.android.vndk.current/lib64'
LLNDK = ('libc.so', 'libm.so', 'libdl.so', 'liblog.so', 'libnativewindow.so', 'libsync.so', 'libvndksupport.so',
         'libandroid_net.so', 'libbinder_ndk.so', 'libmediandk.so', 'libvulkan.so', 'libEGL.so', 'libGLESv1_CM.so',
         'libGLESv2.so', 'libGLESv3.so', 'libselinux.so')""",
    )
    replace_exact(
        sn_path,
        """SYSTEM_WAYDROID = Path('/usr/lib/waydroid')


def waydroid_argv():
    \"\"\"How this installation runs Waydroid: the checkout's build/waydroid, or (packaged) the system Waydroid,
    which must carry exactly our generator (tools/helpers/nvidia_native.py from the same release).\"\"\"
    if not PACKAGED:
        return [sys.executable, str(REPO / 'build/waydroid/waydroid.py')]
    helper = SYSTEM_WAYDROID / 'tools/helpers/nvidia_native.py'
    if not helper.is_file() or sha256(helper) != sha256(REPO / 'waydroid/nvidia_native.py'):
        raise RuntimeError(f'{helper} is missing or differs from {REPO}/waydroid/nvidia_native.py: the installed '
                           'waydroid is not the one this package patched. Reinstall waydroid-nvidia (AUR '
                           'waydroid-nvidia-bin, or packaging/install.sh) so both come from one release')
    return [PYTHON, str(SYSTEM_WAYDROID / 'waydroid.py')]""",
        f"""SYSTEM_WAYDROID = Path('{out}/lib/miodroid')


def waydroid_argv():
    \"\"\"Run the packaged Miodroid CLI after verifying tools/helpers/nvidia_native.py matches byte-for-byte.\"\"\"
    if not PACKAGED:
        return [sys.executable, str(REPO / 'build/waydroid/waydroid.py')]
    helper = SYSTEM_WAYDROID / 'tools/helpers/nvidia_native.py'
    if not helper.is_file() or sha256(helper) != sha256(REPO / 'waydroid/nvidia_native.py'):
        raise RuntimeError(f'{{helper}} is missing or differs from {{REPO}}/waydroid/nvidia_native.py')
    return ['{out}/bin/miodroid']""",
    )
    # Rootless-safe invalidate_caches: subordinate-UID /data/data/*/code_cache dirs are 0700 in rootless mode
    replace_exact(
        sn_path,
        """    for pattern in ('data/*/code_cache', 'user/*/*/code_cache', 'user_de/*/*/code_cache'):
        for directory in data.glob(pattern):
            for name in ('com.android.skia.shaders_cache', 'com.android.opengl.shaders_cache'):
                path = directory / name
                if not path.is_file() or path.resolve() in seen:
                    continue
                seen.add(path.resolve())
                out = backup / 'shader-caches' / path.relative_to(data)
                out.parent.mkdir(parents=True, exist_ok=True)
                if out.exists():
                    raise RuntimeError(f'Cache backup already exists: {out}')
                shutil.move(path, out)
                count += 1""",
        """    try:
        for pattern in ('data/*/code_cache', 'user/*/*/code_cache', 'user_de/*/*/code_cache'):
            for directory in data.glob(pattern):
                for name in ('com.android.skia.shaders_cache', 'com.android.opengl.shaders_cache'):
                    try:
                        if not (directory / name).is_file():
                            continue
                        path = directory / name
                        if path.resolve() in seen:
                            continue
                        seen.add(path.resolve())
                        out = backup / 'shader-caches' / path.relative_to(data)
                        out.parent.mkdir(parents=True, exist_ok=True)
                        if out.exists():
                            raise RuntimeError(f'Cache backup already exists: {out}')
                        shutil.move(path, out)
                        count += 1
                    except PermissionError:
                        continue
    except PermissionError:
        pass""",
    )
    sn_text = sn_path.read_text()
    sn_text = sn_text.replace("cfg.has_section('waydroid')", "cfg.has_section('miodroid')")
    sn_text = sn_text.replace("cfg['waydroid']", "cfg['miodroid']")
    sn_text = sn_text.replace("cp.has_section('waydroid')", "cp.has_section('miodroid')")
    sn_text = sn_text.replace("cp['waydroid']", "cp['miodroid']")
    sn_text = sn_text.replace("Path('/var/lib/waydroid/lxc/waydroid/config_session')", "(_WORK_DIR / 'lxc/miodroid/config_session')")
    sn_text = sn_text.replace("Path('/var/lib/waydroid/nv/guest')", "Path(native.guest_root())")
    sn_text = sn_text.replace("Path('/var/lib/waydroid')", "_WORK_DIR")
    sn_text = sn_text.replace(
        "def stage_release(bundle, dest):\n    \"\"\"The packaged stage: gate the CI-built release bundle on this machine (packaging/native/release_gate.py)\n    and write it to the new root `dest` with a format-3 manifest, like stage() does for build/.\"\"\"\n    if os.geteuid() != 0:",
        "def stage_release(bundle, dest):\n    \"\"\"The packaged stage: gate the CI-built release bundle on this machine (packaging/native/release_gate.py)\n    and write it to the new root `dest` with a format-3 manifest, like stage() does for build/.\"\"\"\n    if not os.environ.get('MIODROID_ROOTLESS') and os.geteuid() != 0:",
    )
    sn_text = sn_text.replace("backup / 'waydroid.cfg'", "backup / 'miodroid.cfg'")
    sn_text = sn_text.replace("Path(backup) / 'waydroid.cfg'", "Path(backup) / 'miodroid.cfg'")
    sn_text = sn_text.replace("No saved waydroid.cfg in ", "No saved miodroid.cfg in ")
    sn_path.write_text(sn_text)

    # Adapt dev/driver-mode
    replace_exact(
        dm_path,
        """CFG = Path('/var/lib/waydroid/waydroid.cfg')
WORK = Path('/var/lib/waydroid')
NODES = WORK / 'lxc/waydroid/config_nodes'
BASE_PROP = WORK / 'waydroid_base.prop'
VENUS_GUEST = Path('/var/lib/waydroid/nv/guest')""",
        """CFG = None
WORK = None
NODES = None
BASE_PROP = None
VENUS_GUEST = None""",
    )
    replace_exact(
        dm_path,
        """native = _load(REPO / 'waydroid/nvidia_native.py', 'nvidia_native')
HELPER = native.wd_native_helper()""",
        """native = _load(REPO / 'waydroid/nvidia_native.py', 'nvidia_native')
HELPER = native.wd_native_helper()
WORK = Path(native._miodroid_work())
CFG = Path(native.CFG_PATH)
NODES = WORK / 'lxc/miodroid/config_nodes'
BASE_PROP = WORK / 'miodroid_base.prop'
VENUS_GUEST = Path(native.guest_root())""",
    )
    replace_exact(
        dm_path,
        """def read_cfg(path):
    cp = configparser.ConfigParser()
    cp.optionxform = str                       # property names are case-sensitive
    if not cp.read(path):
        raise RuntimeError(f'cannot read {path}')
    for section in ('waydroid', 'properties'):
        if not cp.has_section(section):
            cp.add_section(section)
    return cp""",
        """def read_cfg(path):
    cp = configparser.ConfigParser()
    cp.optionxform = str
    if not cp.read(path):
        raise RuntimeError(f'cannot read {path}')
    for section in ('miodroid', 'properties'):
        if not cp.has_section(section):
            cp.add_section(section)
    return cp""",
    )
    replace_exact(
        dm_path,
        "    w, props = new['waydroid'], new['properties']",
        "    w, props = new['miodroid'], new['properties']",
    )
    replace_exact(
        dm_path,
        "    w = cp['waydroid'] if cp.has_section('waydroid') else {}",
        "    w = cp['miodroid'] if cp.has_section('miodroid') else (cp['waydroid'] if cp.has_section('waydroid') else {})",
    )
    replace_exact(
        dm_path,
        """    if os.geteuid() != 0:
        raise RuntimeError(f'apply needs root: sudo python3 {REPO}/dev/driver-mode apply MODE ... '
                           f'(or sudo -n {HELPER} driver-mode apply MODE ... where that helper is installed)')""",
        """    if not os.environ.get('MIODROID_ROOTLESS') and os.geteuid() != 0:
        raise RuntimeError(f'apply needs root: sudo python3 {REPO}/dev/driver-mode apply MODE ...')""",
    )
    replace_exact(
        dm_path,
        "    shutil.copy2(CFG, backup / 'waydroid.cfg')",
        "    shutil.copy2(CFG, backup / 'miodroid.cfg')",
    )
    replace_exact(
        dm_path,
        """        subprocess.run(['systemctl', 'daemon-reload'], check=True)
        verify_active()
    except BaseException:
        shutil.copy2(backup / 'waydroid.cfg', CFG)
        if (backup / 'source-native.conf').exists():
            shutil.copy2(backup / 'source-native.conf', sn.OVERRIDE)
        elif sn.OVERRIDE.exists():
            sn.OVERRIDE.unlink()
        subprocess.run(['systemctl', 'daemon-reload'])""",
        """        if not os.environ.get('MIODROID_ROOTLESS') and shutil.which('systemctl'):
            subprocess.run(['systemctl', 'daemon-reload'], check=False)
        verify_active()
    except BaseException:
        shutil.copy2(backup / 'miodroid.cfg', CFG)
        if (backup / 'source-native.conf').exists():
            shutil.copy2(backup / 'source-native.conf', sn.OVERRIDE)
        elif sn.OVERRIDE.exists():
            sn.OVERRIDE.unlink()
        if not os.environ.get('MIODROID_ROOTLESS') and shutil.which('systemctl'):
            subprocess.run(['systemctl', 'daemon-reload'], check=False)""",
    )
    replace_exact(
        dm_path,
        """    if dm.mode == 'venus':
        want = [f'lxc.mount.entry = {os.path.dirname(dm.venus_socket)} dev/venus none rbind,create=dir 0 0']""",
        """    if dm.mode == 'venus':
        want = [] if os.environ.get('MIODROID_ROOTLESS') else [f'lxc.mount.entry = {os.path.dirname(dm.venus_socket)} dev/venus none rbind,create=dir 0 0']""",
    )
    replace_exact(
        dm_path,
        """    if os.geteuid() != 0:
        raise RuntimeError(f'link needs root: sudo -n {HELPER} driver-mode link MODE ROOT')""",
        """    if not os.environ.get('MIODROID_ROOTLESS') and os.geteuid() != 0:
        raise RuntimeError(f'link needs root: sudo -n {HELPER} driver-mode link MODE ROOT')""",
    )
    replace_exact(
        dm_path,
        "    w = cp['waydroid']",
        "    w = cp['miodroid']",
    )
    replace_exact(
        dm_path,
        "        path = Path(tmp) / 'waydroid.cfg'",
        "        path = Path(tmp) / 'miodroid.cfg'",
    )


def adapt_setup_and_units(out: Path, nv_lib: Path, wd_python: str, setup_path: str) -> None:
    setup = out / "bin/miodroid-nvidia-setup"
    # Replace hardcoded paths, config keys, and root-only assumptions in miodroid-nvidia-setup
    replace_exact(
        setup,
        """set -euo pipefail
# Tool output parsed here""",
        f"""set -euo pipefail
export PATH="{out}/bin:{setup_path}:$PATH"
# Tool output parsed here""",
    )
    replace_exact(
        setup,
        """die() { echo "waydroid-nvidia-setup: $*" >&2; exit 1; }
say() { echo "== $*"; }
[ "$(id -u)" = 0 ] || die "must run as root (sudo waydroid-nvidia-setup)"

REFRESH="" MODE_ARG="" GL_ARG="" RESTORE=0 SYSTEM_TYPE=""
while [ $# -gt 0 ]; do
    case "$1" in
        --restore-official-vendor) RESTORE=1; shift ;;""",
        """die() { echo "miodroid-nvidia-setup: $*" >&2; exit 1; }
say() { echo "== $*"; }

REFRESH="" MODE_ARG="" GL_ARG="" RESTORE=0 SYSTEM_TYPE="" INSTANCE_ARG="${MIODROID_INSTANCE:-}"
while [ $# -gt 0 ]; do
    case "$1" in
        --rootless) export MIODROID_ROOTLESS=1; shift ;;
        -I|--instance) INSTANCE_ARG="${2:?$1 needs an instance name}"; export MIODROID_INSTANCE="$INSTANCE_ARG"; shift 2 ;;
        --restore-official-vendor) RESTORE=1; shift ;;""",
    )
    replace_exact(
        setup,
        """CFG=/var/lib/waydroid/waydroid.cfg
LIB=/usr/lib/waydroid-nvidia
GUEST=$LIB/guest
NATIVE=$LIB/native
BUNDLE=$NATIVE/release
NV_GUEST=/var/lib/waydroid/nv/guest
VENDOR_TOOL="python3 $NATIVE/packaging/native/vendor_image.py\"""",
        f"""if [ -z "${{MIODROID_ROOTLESS:-}}" ] && [ "$(id -u)" != 0 ]; then
    die "must run as root in rootful mode (sudo miodroid-nvidia-setup), or pass --rootless / set MIODROID_ROOTLESS=1"
fi
PY="{wd_python}"
WORK=$("$PY" -I -c 'import importlib.util; s=importlib.util.spec_from_file_location("n","{nv_lib}/native/waydroid/nvidia_native.py"); m=importlib.util.module_from_spec(s); s.loader.exec_module(m); print(m._miodroid_work())')
CFG="$WORK/miodroid.cfg"
LIB="{nv_lib}"
GUEST="$LIB/guest"
NATIVE="$LIB/native"
BUNDLE="$NATIVE/release"
NV_GUEST="$WORK/nv/guest"
VENDOR_TOOL="$PY $NATIVE/packaging/native/vendor_image.py\"""",
    )
    replace_exact(
        setup,
        """lxc_state() {   # call as state=$(lxc_state): a failure then stops the setup
    local out
    out=$(lxc-info -P /var/lib/waydroid/lxc -n waydroid -sH 2>&1) ||
        die "lxc-info cannot read the Waydroid container: $out
Remedy: sudo waydroid upgrade -o (regenerates /var/lib/waydroid/lxc/waydroid/config for this LXC), then re-run this
setup; if LXC still rejects the config, report this message"
    echo "$out"
}
WAS_ACTIVE=0
systemctl is-active --quiet waydroid-container.service && WAS_ACTIVE=1
stop_container() {
    local state
    state=$(lxc_state)
    if [ "$state" != STOPPED ] || systemctl is-active --quiet waydroid-container.service; then
        say "stopping the Waydroid container for the switch (a running session ends)"
        systemctl stop waydroid-container.service
        for _ in $(seq 30); do state=$(lxc_state); [ "$state" = STOPPED ] && break; sleep 1; done
        [ "$state" = STOPPED ] ||
            die "the Waydroid container did not stop; stop it (waydroid session stop; systemctl stop waydroid-container) and re-run"
    fi
}
restart() {   # after a failure: back to the state we found
    if [ "$WAS_ACTIVE" = 1 ]; then say "starting waydroid-container.service again"; systemctl start waydroid-container.service; fi
}
RENDER_UNIT=sys-subsystem-waydroid_nvidia-render.device
render_unit_up() {
    # 70-waydroid-nvidia-gpu.rules names the NVIDIA render node $RENDER_UNIT; the container unit drop-in waits for it
    # at boot. A rule installed after the node appeared applies from the node's next uevent, so replay one, then
    # wait for systemd to see the unit (a device unit's start job waits until the device appears, up to
    # DefaultDeviceTimeoutSec).
    systemctl is-active --quiet "$RENDER_UNIT" && return 0
    udevadm trigger --action=change "/sys/class/drm/${NVNODE#/dev/dri/}" ||
        die "udevadm trigger on $NVNODE failed (see above)"
    systemctl start "$RENDER_UNIT" && systemctl is-active --quiet "$RENDER_UNIT" ||
        die "$NVNODE did not become the systemd device $RENDER_UNIT: /usr/lib/udev/rules.d/70-waydroid-nvidia-gpu.rules
is missing or not loaded (check: udevadm info $NVNODE | grep -E 'TAGS|SYSTEMD_ALIAS'). Reinstall the package, run
'sudo udevadm control --reload', then re-run this setup. Without it the container cannot wait for the GPU at boot."
    say "NVIDIA render node $NVNODE is $RENDER_UNIT (the container waits for it at boot)"
}
start() {
    render_unit_up
    say "enabling and starting waydroid-container.service"
    systemctl enable --now waydroid-container.service
}
is_our_image() {   # the booted vendor.img carries the nvidia-prolapse identity props
    python3 -I -c 'import configparser,os,subprocess,sys
c=configparser.ConfigParser(); c.read(sys.argv[1])
img=os.path.join(c.get("waydroid","images_path",fallback="/var/lib/waydroid/images"),"vendor.img")
out=subprocess.run(["debugfs","-R","cat /build.prop",img],capture_output=True).stdout.decode(errors="replace")
sys.exit(0 if "\\nro.vendor.nvidia_prolapse.version=" in "\\n"+out else 1)' "$CFG"
}""",
        """lxc_state() {
    local out
    if [ ! -d "$WORK/lxc/miodroid" ]; then echo "STOPPED"; return 0; fi
    out=$(lxc-info -P "$WORK/lxc" -n miodroid -sH 2>&1) ||
        die "lxc-info cannot read the Miodroid container: $out
Remedy: miodroid upgrade -o (regenerates $WORK/lxc/miodroid/config), then re-run this setup"
    echo "$out"
}
WAS_ACTIVE=0
if [ -n "${MIODROID_ROOTLESS:-}" ]; then
    systemctl --user is-active --quiet miodroid-container.service 2>/dev/null && WAS_ACTIVE=1 || true
elif [ -z "${MIODROID_INSTANCE:-}" ]; then
    systemctl is-active --quiet miodroid-container.service 2>/dev/null && WAS_ACTIVE=1 || true
fi
stop_container() {
    local state
    state=$(lxc_state)
    if [ -n "${MIODROID_ROOTLESS:-}" ]; then
        if [ "$state" != STOPPED ] || systemctl --user is-active --quiet miodroid-container.service 2>/dev/null; then
            say "stopping the rootless Miodroid container for the switch"
            miodroid container stop 2>/dev/null || true
            systemctl --user stop miodroid-session.service miodroid-container.service 2>/dev/null || true
            for _ in $(seq 30); do state=$(lxc_state); [ "$state" = STOPPED ] && break; sleep 1; done
            [ "$state" = STOPPED ] || die "the rootless Miodroid container did not stop"
        fi
    elif [ -n "${MIODROID_INSTANCE:-}" ]; then
        if [ "$state" != STOPPED ]; then
            say "stopping Miodroid instance '$MIODROID_INSTANCE' for the switch"
            miodroid container stop 2>/dev/null || true
            for _ in $(seq 30); do state=$(lxc_state); [ "$state" = STOPPED ] && break; sleep 1; done
            [ "$state" = STOPPED ] || die "Miodroid instance '$MIODROID_INSTANCE' did not stop"
        fi
    else
        if [ "$state" != STOPPED ] || systemctl is-active --quiet miodroid-container.service 2>/dev/null; then
            say "stopping miodroid-container.service for the switch"
            systemctl stop miodroid-container.service 2>/dev/null || miodroid container stop 2>/dev/null || true
            for _ in $(seq 30); do state=$(lxc_state); [ "$state" = STOPPED ] && break; sleep 1; done
            [ "$state" = STOPPED ] || die "the Miodroid container did not stop"
        fi
    fi
}
restart() {
    if [ "$WAS_ACTIVE" = 1 ]; then
        if [ -n "${MIODROID_ROOTLESS:-}" ]; then
            systemctl --user start miodroid-container.service || true
        else
            systemctl start miodroid-container.service || true
        fi
    fi
}
RENDER_UNIT=sys-subsystem-miodroid_nvidia-render.device
render_unit_up() {
    [ -z "${MIODROID_ROOTLESS:-}" ] || return 0
    command -v systemctl >/dev/null 2>&1 || return 0
    systemctl is-active --quiet "$RENDER_UNIT" && return 0
    udevadm trigger --action=change "/sys/class/drm/${NVNODE#/dev/dri/}" || true
    systemctl start "$RENDER_UNIT" 2>/dev/null || true
}
start() {
    if [ -n "${MIODROID_ROOTLESS:-}" ]; then
        if systemctl --user list-unit-files miodroid-container.service >/dev/null 2>&1; then
            say "starting user miodroid-container.service"
            systemctl --user start miodroid-container.service || true
        fi
    elif [ -z "${MIODROID_INSTANCE:-}" ]; then
        render_unit_up
        say "starting miodroid-container.service"
        systemctl start miodroid-container.service || true
    fi
}
is_our_image() {
    "$PY" -I -c 'import configparser,importlib.util,os,subprocess,sys
s=importlib.util.spec_from_file_location("n",sys.argv[2]); m=importlib.util.module_from_spec(s); s.loader.exec_module(m)
c=configparser.ConfigParser(); c.read(sys.argv[1])
sec="miodroid" if c.has_section("miodroid") else "waydroid"
img=os.path.join(c.get(sec,"images_path",fallback=m.IMAGES_PATH),"vendor.img")
if not os.path.isfile(img): sys.exit(1)
raw=m._raw_image_path(img)
out=subprocess.run(["debugfs","-R","cat /build.prop",raw],capture_output=True).stdout.decode(errors="replace")
sys.exit(0 if "\\nro.vendor.nvidia_prolapse.version=" in "\\n"+out else 1)' "$CFG" "$NATIVE/waydroid/nvidia_native.py"
}""",
    )
    s_text = setup.read_text()
    s_text = s_text.replace(
        '[ "$RESTORE" = 0 ] || [ -z "$MODE_ARG$GL_ARG$REFRESH$SYSTEM_TYPE" ] || die "--restore-official-vendor takes no other option"',
        """[ "$RESTORE" = 0 ] || [ -z "$MODE_ARG$GL_ARG$REFRESH$SYSTEM_TYPE" ] || die "--restore-official-vendor takes no other option"
if [ "$RESTORE" = 0 ]; then
    if [ -r /etc/miodroid-nvidia/defaults.env ]; then
        . /etc/miodroid-nvidia/defaults.env
    fi
    [ -n "$MODE_ARG" ] || MODE_ARG="${MIODROID_NVIDIA_DEFAULT_MODE:-}"
    [ -n "$GL_ARG" ] || GL_ARG="${MIODROID_NVIDIA_DEFAULT_NATIVE_GL:-}"
    [ -n "$REFRESH" ] || REFRESH="${MIODROID_NVIDIA_DEFAULT_REFRESH:-}"
fi""",
    )
    s_text = s_text.replace('cp["waydroid"]', 'cp["miodroid"]')
    s_text = s_text.replace('for section in ("waydroid", "properties"):', 'for section in ("miodroid", "properties"):')
    s_text = s_text.replace('c.get("waydroid",', 'c.get("miodroid",')
    s_text = s_text.replace(
        'print(c.get("miodroid","images_path",fallback="/var/lib/waydroid/images")))\' "$CFG")',
        'print(c.get("miodroid","images_path",fallback=sys.argv[2])))\' "$CFG" "$WORK/images")',
    )
    s_text = s_text.replace(
        'if [ -f "$dropin" ] && grep -q "$NATIVE" "$dropin"; then rm -f "$dropin"; systemctl daemon-reload; fi',
        'if [ -f "$dropin" ] && grep -q "$NATIVE" "$dropin"; then rm -f "$dropin"; if [ -n "${MIODROID_ROOTLESS:-}" ]; then systemctl --user daemon-reload 2>/dev/null || true; else systemctl daemon-reload; fi; fi',
    )
    s_text = s_text.replace('python3 -I ', '"$PY" -I ')
    s_text = s_text.replace('python3 "$NATIVE/dev/driver-mode"', '"$PY" "$NATIVE/dev/driver-mode"')
    s_text = s_text.replace("waydroid init", "miodroid init")
    s_text = s_text.replace("waydroid upgrade -o", "miodroid upgrade -o")
    s_text = s_text.replace("waydroid session start", "miodroid session start")
    s_text = s_text.replace("waydroid shell", "miodroid shell")
    s_text = s_text.replace("wd-venus.service", "miodroid-venus.service")
    s_text = s_text.replace("waydroid-nvidia-setup", "miodroid-nvidia-setup")
    s_text = s_text.replace(
        "/etc/systemd/system/waydroid-container.service.d/source-native.conf",
        "$WORK/nvidia/systemd/miodroid-container.service.d/source-native.conf",
    )
    # Use _raw_image_path when venus checks minigbm AIDL gralloc in vendor.img
    s_text = s_text.replace(
        'debugfs -R "stat /lib64/hw/gralloc.minigbm_gbm_mesa.so" "$VIMG"',
        'RAW_VIMG=$("$PY" -I -c \'import importlib.util,sys; s=importlib.util.spec_from_file_location("n",sys.argv[1]); m=importlib.util.module_from_spec(s); s.loader.exec_module(m); print(m._raw_image_path(sys.argv[2]))\' "$NATIVE/waydroid/nvidia_native.py" "$VIMG") && debugfs -R "stat /lib64/hw/gralloc.minigbm_gbm_mesa.so" "$RAW_VIMG"',
    )
    setup.write_text(s_text)
    setup.chmod(0o755)


def main() -> None:
    out = Path(sys.argv[1]).resolve()
    wd_python = sys.argv[2]
    setup_path = sys.argv[3]
    nv_lib = out / "lib/miodroid-nvidia"
    miodroid_lib = out / "lib/miodroid"

    adapt_nvidia_native(nv_lib, miodroid_lib)
    adapt_release_gate(nv_lib)
    adapt_vendor_image(nv_lib)
    adapt_glibc_shim(nv_lib)
    adapt_source_native_and_driver_mode(out, nv_lib, wd_python)
    adapt_setup_and_units(out, nv_lib, wd_python, setup_path)


if __name__ == "__main__":
    main()
