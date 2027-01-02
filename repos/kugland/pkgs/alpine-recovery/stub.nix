# systemd-stub without the unsigned initrds, credentials and extensions that it
# would accept from the boot loader and the ESP. Addons stay: they are verified.
{ systemdMinimal }:
(systemdMinimal.override {
  # Also the name in the SBAT section.
  pname = "systemd";
  withEfi = true;
  withBootloader = true;
}).overrideAttrs
  (old: {
    name = "alpine-recovery-stub-${old.version}";

    # --replace-fail, because the build has to fail if systemd changes these
    # calls. Otherwise the stub would accept unsigned files again.
    postPatch = old.postPatch + ''
      substituteInPlace src/boot/stub.c \
        --replace-fail \
          'acquire_previous_initrd(initrds);' \
          '(void) acquire_previous_initrd;' \
        --replace-fail \
          'generate_sidecar_initrds(loaded_image, initrds, &parameters_measured, &sysext_measured, &confext_measured);' \
          '(void) generate_sidecar_initrds;'
    '';

    # Only the stub, which builds in seconds.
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
