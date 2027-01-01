{
  lib,
  buildGoModule,
  fetchFromGitHub,
  stdenv,
  btrfs-progs,
  gpgme,
  libvirt,
  libxcrypt,
  linuxHeaders,
  krb5,
  pkg-config,
  skopeo,
  systemd,
  writableTmpDirAsHomeHook,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "image-builder";
  version = "93.0.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "osbuild";
    repo = "image-builder";
    tag = "v${finalAttrs.version}";
    hash = "sha256-il8Or85MI87J8Xlc+Ia25y6+9DoU3N7+StwgYtIa4KU=";
  };

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    btrfs-progs
    gpgme
    libxcrypt
    libvirt
    linuxHeaders
    krb5
  ];

  vendorHash = "sha256-XcE3D/PBaBOI+GGplX61F5pAtrHor60EWfDXyGBBm1U=";

  postPatch = ''
    substituteInPlace internal/testutil/testutil.go \
      --replace-fail '#!/bin/bash' "#!${stdenv.shell}"
  '';

  nativeCheckInputs = [
    skopeo
    systemd # systemd-escape
    writableTmpDirAsHomeHook
  ];
  checkFlags = [
    # Need /etc/os-release, and /var/tmp for skopeo copy
    "-skip=^(TestOpenSCAPCheckSkipIncomplete|TestSimpleUpload|TestUploadWithCredentials)$"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Tools to build and deploy disk-images";
    mainProgram = "image-builder";
    homepage = "https://osbuild.org";
    downloadPage = "https://github.com/osbuild/image-builder";
    changelog = "https://github.com/osbuild/image-builder/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
