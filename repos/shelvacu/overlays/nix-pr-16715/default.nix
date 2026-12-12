final: prev: {
  nixVersions = prev.nixVersions.extend (
    vfinal: vprev: {
      # https://github.com/NixOS/nix/pull/16715
      stable =
        (vprev.stable.appendPatches (
          [ ./nix-pr-16715.patch ]
          ++ final.lib.optional (final.lib.versionAtLeast vprev.stable.version "2.36") ./nix-pr-16715-store-submit-output.patch
        )).overrideAllMesonComponents
          (
            finalAttrs: prevAttrs:
            final.lib.optionalAttrs (prevAttrs.pname == "nix-functional-tests") {
              # qemu-user (binfmt aarch64 builds) rejects seccomp, failing every test build; a few tests then hang forever on FIFOs
              postPatch = (prevAttrs.postPatch or "") + ''
                substituteInPlace common/init.sh \
                  --replace-fail 'sandbox = false' $'sandbox = false\nfilter-syscalls = false'
              '';
            }
          );
    }
  );
}
