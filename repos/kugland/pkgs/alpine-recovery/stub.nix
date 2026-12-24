# systemd-stub that starts the image with nothing but what is signed in it.
#
# The original also passes on an initrd that the boot loader registered, and
# credentials and extensions that it finds on the ESP. None of these are
# verified, not even with Secure Boot, so anyone who can write to the ESP could
# add files to the image, and with them run commands as root. Addons remain,
# because the firmware verifies their signatures.
{ systemdMinimal }:
(systemdMinimal.override {
  # Also the name in the SBAT section.
  pname = "systemd";
  withEfi = true;
  withBootloader = true;
}).overrideAttrs
  (old: {
    name = "alpine-recovery-stub-${old.version}";

    # If a new version of systemd changes these calls, this has to fail, not
    # build a stub that accepts unsigned files again.
    postPatch = old.postPatch + ''
      substituteInPlace src/boot/stub.c \
        --replace-fail \
          'acquire_previous_initrd(initrds);' \
          '(void) acquire_previous_initrd;' \
        --replace-fail \
          'generate_sidecar_initrds(loaded_image, initrds, &parameters_measured, &sysext_measured, &confext_measured);' \
          '(void) generate_sidecar_initrds;'
    '';

    # Only the stub, which takes seconds instead of minutes.
    outputs = [ "out" ];
    separateDebugInfo = false;
    ninjaFlags = [ "src/boot/linuxx64.efi.stub" ];
    installPhase = ''
      runHook preInstall
      install -D -m 644 src/boot/linuxx64.efi.stub $out/linuxx64.efi.stub
      runHook postInstall
    '';
    preInstall = "";
    postInstall = "";
    doInstallCheck = false;
    dontStrip = true;
    postFixup = "";
  })
