{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchpatch2,
  gitUpdater,
  kernel,
  kernelModuleMakeFlags,
  kmod,
}:

let
  kernelDir = "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build";

  # CIX's own Debian package of this tag (cix_mainline_dev, 1.0.2-1) applies
  # debian/patches/series on top of it; re-check that series on updates.
  debianPatch =
    name: hash:
    fetchpatch2 {
      url = "https://raw.githubusercontent.com/cixtech/cix_opensource__vpu_driver/51d1ec01c0952d1d3a8b6ef2fc34a0ca84fe9436/debian/patches/${name}";
      relative = "driver";
      inherit hash;
    };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "cix-vpu-driver";
  # CIX publishes the P1 kernel 7.0 driver line as `p1_7.0_v<version>` tags.
  version = "1.0.2";

  src = fetchFromGitHub {
    owner = "cixtech";
    repo = "cix_opensource__vpu_driver";
    tag = "p1_7.0_v${finalAttrs.version}";
    hash = "sha256-BRwQmDkakclWaKXHqIDrSd7hqkAituiDoDWfEFVU6YU=";
  };

  # Upstream ships `driver/Kbuild` that already defines the module wiring
  # correctly (`-I$(src)`, `obj-$(CONFIG_VIDEO_LINLON) := amvx.o`, full
  # object list). The repo-root Makefile is a DKMS-style wrapper whose
  # EXTRA_CFLAGS depend on `$(PWD)` — which Kbuild reassigns under us —
  # plus it has CRLF endings that defeat simple substitution. So just
  # build directly from `driver/` using the in-tree Kbuild.
  sourceRoot = "${finalAttrs.src.name}/driver";

  patches = [
    # Open sessions in NV12M rather than AFBC, which mainline and clients
    # such as GStreamer and Chromium cannot consume.
    (debianPatch "0001-Revert-use-afbc-as-default-format.patch" "sha256-wylOtiA4obmywKG3tY24TBUpCfaebPm9QB9cad5epAg=")
    # Pad plane strides to 16 bytes so Mali can import decoded frames.
    (debianPatch "0002-mvx_buffer_frame_dim-set-stride_align-to-16-for-chro.patch" "sha256-xSpzZEVKHLAip2sl2n/uNx+2nRa1pg3otMFR4JPM/aE=")
    ./strscpy.patch
  ];

  nativeBuildInputs = [ kmod ] ++ kernel.moduleBuildDependencies;

  hardeningDisable = [
    "format"
    "pic"
  ];

  # The Kbuild gates the `amvx` module on `CONFIG_VIDEO_LINLON`. Nothing
  # else in the tree sets it, so promote it here just for our build.
  buildPhase = ''
    runHook preBuild
    make -C ${kernelDir} M=$PWD modules \
      ${lib.escapeShellArgs kernelModuleMakeFlags} \
      CONFIG_VIDEO_LINLON=m \
      KCFLAGS=-DCONFIG_VIDEO_LINLON=1
    runHook postBuild
  '';

  # Install through Kbuild's `modules_install` so the kernel's signing rule
  # (kmodigest on current nixpkgs) and module compression apply; NixOS's
  # module aggregation expects the resulting per-module `.ko.cer`. Also expose
  # the uapi header for userspace consumers (cix-vaapi, cix-ffmpeg).
  installPhase = ''
    runHook preInstall
    make -C ${kernelDir} M=$PWD modules_install \
      ${lib.escapeShellArgs kernelModuleMakeFlags} \
      INSTALL_MOD_PATH=$out INSTALL_MOD_DIR=extra DEPMOD=true
    install -Dm644 linux/mvx-v4l2-controls.h \
      "$out/include/cix/mvx-v4l2-controls.h"
    runHook postInstall
  '';

  passthru.updateScript = gitUpdater { rev-prefix = "p1_7.0_v"; };

  meta = {
    description = "Out-of-tree V4L2 M2M driver for the CIX P1 (Sky1) VPU (amvx)";
    homepage = "https://github.com/cixtech/cix_opensource__vpu_driver";
    license = lib.licenses.gpl2Only;
    maintainers = with lib.maintainers; [ codgician ];
    platforms = [ "aarch64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };
})
