"""Verify Miodroid's Shiro836/waydroid-nvidia NixOS + rootless + multi-instance adaptations."""
import ast
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

pkg = Path(sys.argv[1]).resolve()
nv_lib = pkg / "lib/miodroid-nvidia"
miodroid_lib = pkg / "lib/miodroid"


def load_native(env_overrides):
    saved = os.environ.copy()
    try:
        os.environ.update(env_overrides)
        spec = importlib.util.spec_from_file_location(
            "nvidia_native_test", miodroid_lib / "tools/helpers/nvidia_native.py"
        )
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        return mod
    finally:
        os.environ.clear()
        os.environ.update(saved)


# 1. Both copies of nvidia_native.py are byte-identical and package files exist
assert (miodroid_lib / "tools/helpers/nvidia_native.py").read_bytes() == (
    nv_lib / "native/waydroid/nvidia_native.py"
).read_bytes()
assert (pkg / "bin/miodroid-nvidia-setup").is_file()
assert (nv_lib / "virgl_test_server").is_file()
assert (nv_lib / "virgl_render_server").is_file()
assert (pkg / "lib/udev/rules.d/70-miodroid-nvidia-gpu.rules").is_file()

# Verify direct CLI executability (shebangs + wrapped interpreters on NixOS)
help_out = subprocess.run([str(pkg / "bin/miodroid-nvidia-setup"), "--help"], capture_output=True, text=True, check=True)
assert "miodroid-nvidia-setup" in help_out.stdout
dm_help = subprocess.run([str(nv_lib / "native/dev/driver-mode"), "--help"], capture_output=True, text=True, check=True)
assert "verify-active" in dm_help.stdout

# Verify wd-native and miodroid-venus.service NixOS paths
wd_native_text = (nv_lib / "wd-native").read_text()
assert "WD=/var/lib/miodroid" in wd_native_text
assert "CONF=/etc/miodroid-nvidia/wd-native.conf" in wd_native_text
assert '"$WD/miodroid.cfg"' in wd_native_text
assert "/var/lib/waydroid" not in wd_native_text.splitlines()[18:]

venus_unit = (pkg / "lib/systemd/user/miodroid-venus.service").read_text()
assert "/run/opengl-driver/lib" in venus_unit

# Verify AST of adapted Python modules has no functional Path('/var/lib/waydroid...') calls
for py_path in (
    nv_lib / "native/waydroid/nvidia_native.py",
    nv_lib / "native/dev/source-native",
    nv_lib / "native/dev/driver-mode",
    nv_lib / "native/packaging/native/vendor_image.py",
    nv_lib / "native/packaging/native/glibc_shim.py",
    nv_lib / "native/packaging/native/release_gate.py",
):
    tree = ast.parse(py_path.read_text(), filename=str(py_path))
    for node in ast.walk(tree):
        if (
            isinstance(node, ast.Call)
            and isinstance(node.func, ast.Name)
            and node.func.id == "Path"
            and node.args
            and isinstance(node.args[0], ast.Constant)
            and isinstance(node.args[0].value, str)
        ):
            assert not node.args[0].value.startswith("/var/lib/waydroid"), (
                f"unadapted Path literal in {py_path.name}:{node.lineno}: {node.args[0].value!r}"
            )

# Verify MIODROID_NVIDIA_DEFAULT_* does not conflict with --restore-official-vendor
with tempfile.TemporaryDirectory() as restore_tmp:
    proc = subprocess.run(
        [str(pkg / "bin/miodroid-nvidia-setup"), "--rootless", "--restore-official-vendor"],
        env={
            **os.environ,
            "MIODROID_WORK": restore_tmp,
            "MIODROID_NVIDIA_DEFAULT_MODE": "venus",
            "MIODROID_NVIDIA_DEFAULT_NATIVE_GL": "off",
            "MIODROID_NVIDIA_DEFAULT_REFRESH": "144",
        },
        capture_output=True,
        text=True,
    )
    assert "takes no other option" not in proc.stderr, proc.stderr
    assert "nothing to restore" in proc.stderr, proc.stderr

# 2. Rootful, Rootless, and Named-Instance path isolation (N4, N6, N8)
rf = load_native({})
assert rf.CFG_PATH == "/var/lib/miodroid/miodroid.cfg"
assert rf.VENDOR_IMAGE_STATE == "/var/lib/miodroid-nvidia/vendor-image"
assert rf.VENUS_SOCKET == "/run/miodroid-venus/venus.sock"
assert rf.RENDER_DEVICE_UNIT == "sys-subsystem-miodroid_nvidia-render.device"

rf_inst = load_native({"MIODROID_INSTANCE": "work2"})
assert rf_inst.CFG_PATH == "/var/lib/miodroid.work2/miodroid.cfg"
assert rf_inst.VENDOR_IMAGE_STATE == "/var/lib/miodroid.work2/nvidia/vendor-image"

with tempfile.TemporaryDirectory() as tmp:
    rl = load_native(
        {
            "MIODROID_ROOTLESS": "1",
            "XDG_DATA_HOME": tmp + "/data",
            "XDG_RUNTIME_DIR": tmp + "/run",
            "MIODROID_INSTANCE": "play",
        }
    )
    assert rl.CFG_PATH == f"{tmp}/data/miodroid.play/miodroid.cfg"
    assert rl.VENDOR_IMAGE_STATE == f"{tmp}/data/miodroid.play/nvidia/vendor-image"
    assert rl.VENUS_SOCKET == f"{tmp}/run/miodroid-venus/venus.sock"
    assert rl.SETUP == "miodroid-nvidia-setup"

    # 3. NixOS /run/opengl-driver{,-32}/lib fallback without /etc/ld.so.cache (N1)
    gl64 = Path(tmp) / "opengl-driver/lib"
    gl32 = Path(tmp) / "opengl-driver-32/lib"
    gl64.mkdir(parents=True)
    gl32.mkdir(parents=True)
    # Copy real ELF64 and ELF32 objects from the verified glibc-shim bundle to test ELF class filtering
    shim64 = nv_lib / "native/release/glibc-shim/root/vendor_extra/lib64/libdrm.so.2"
    shim32 = nv_lib / "native/release/glibc-shim/root/vendor_extra/lib/libdrm.so.2"
    shutil.copyfile(shim64, gl64 / "libEGL_nvidia.so.580.99.01")
    (gl64 / "libEGL_nvidia.so.0").symlink_to(gl64 / "libEGL_nvidia.so.580.99.01")
    shutil.copyfile(shim32, gl32 / "libEGL_nvidia.so.580.99.01")
    (gl32 / "libEGL_nvidia.so.0").symlink_to(gl32 / "libEGL_nvidia.so.580.99.01")

    os.environ["MIODROID_OPENGL_DRIVER_DIRS"] = f"64={gl64}:32={gl32}"
    try:
        entries = rl.read_ld_cache()
        by_bits = {(flags, soname): p for flags, soname, p in entries}
        assert (rl.LD_CACHE_FLAGS[64], "libEGL_nvidia.so.0") in by_bits
        assert (rl.LD_CACHE_FLAGS[32], "libEGL_nvidia.so.0") in by_bits
        assert by_bits[(rl.LD_CACHE_FLAGS[64], "libEGL_nvidia.so.0")].endswith("opengl-driver/lib/libEGL_nvidia.so.580.99.01")
        assert by_bits[(rl.LD_CACHE_FLAGS[32], "libEGL_nvidia.so.0")].endswith("opengl-driver-32/lib/libEGL_nvidia.so.580.99.01")
    finally:
        os.environ.pop("MIODROID_OPENGL_DRIVER_DIRS", None)

    # NixOS 32-bit remedy check
    os_rel = Path(tmp) / "os-release"
    os_rel.write_text('ID=nixos\nNAME="NixOS"\n')
    assert "hardware.graphics.enable32Bit = true" in rl.lib32_remedy(str(os_rel))

    # 4. Sparse Android ext4 image transparent unsparsing before debugfs (N9)
    ext4_dir = Path(tmp) / "ext4-root"
    ext4_dir.mkdir()
    (ext4_dir / "build.prop").write_text(
        "ro.vendor.build.fingerprint=waydroid/lineage_waydroid_x86_64/test\n"
        "ro.vendor.build.date=Sun Nov 28 2026\n"
    )
    raw_img = Path(tmp) / "raw-vendor.img"
    sparse_img = Path(tmp) / "sparse-vendor.img"
    subprocess.run(["truncate", "-s", "8M", str(raw_img)], check=True)
    subprocess.run(["mkfs.ext4", "-q", "-d", str(ext4_dir), str(raw_img)], check=True)
    subprocess.run(["img2simg", str(raw_img), str(sparse_img)], check=True)
    raw_img.unlink()

    os.environ["MIODROID_WORK"] = tmp + "/work"
    try:
        rl2 = load_native({"MIODROID_ROOTLESS": "1", "MIODROID_WORK": tmp + "/work"})
        props = rl2.image_build_props(str(sparse_img))
        assert props["ro.vendor.build.fingerprint"] == "waydroid/lineage_waydroid_x86_64/test"
    finally:
        os.environ.pop("MIODROID_WORK", None)

print("Miodroid NVIDIA NixOS, rootless, multi-instance, and sparse-image checks passed")
