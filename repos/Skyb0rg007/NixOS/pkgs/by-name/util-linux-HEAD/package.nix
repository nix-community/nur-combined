{
  lib,
  util-linux,
  fetchFromGitHub,
  asciidoctor,
  autoconf,
  automake,
  bison,
  flex,
  gettext,
  libtool,
  shadow,
  versionCheckHook,
  nix-update-script,
}:

(util-linux.override { translateManpages = false; }).overrideAttrs (
  finalAttrs: prevAttrs: {
    pname = "util-linux-HEAD";
    version = "2.43-devel-unstable-2026-12-22";

    src = fetchFromGitHub {
      owner = "util-linux";
      repo = "util-linux";
      rev = "1bd40cb3c9d873903adf1181b6e40036e0f9eed4";
      hash = "sha256-RimmGsccWNRPXnOB+YOGzLDliTqoqQ3e6oHKCdhQW+U=";
    };

    # nixpkgs' copy of this patch no longer applies to master
    patches = [ ./rtcwake-search-PATH-for-shutdown.patch ];

    # Replaces nixpkgs' postPatch, since its sys-utils/eject.c substitution no
    # longer applies: eject now unmounts via libmount instead of /bin/umount.
    postPatch = ''
      patchShebangs autogen.sh po/update-potfiles tests/run.sh tools

      # The version is normally derived from `git describe`
      echo ${lib.escapeShellArg finalAttrs.version} > .tarball-version

      # fix `mount -t` tab completion
      substituteInPlace bash-completion/{blkid,mount,umount} \
        --replace-fail "/lib/modules" "/run/booted-system/kernel-modules/lib/modules"

      substituteInPlace include/pathnames.h \
        --replace-fail "/bin/login" "${shadow}/bin/login"
    '';

    # Release tarballs ship the generated build system and man pages
    preConfigure = ''
      ./autogen.sh
    '';

    nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [
      asciidoctor
      autoconf
      automake
      bison
      flex
      gettext
      libtool
    ];

    doInstallCheck = true;
    nativeInstallCheckInputs = [ versionCheckHook ];
    versionCheckProgram = "${placeholder "bin"}/bin/lsblk";

    passthru = prevAttrs.passthru // {
      # Too slow for the normal build
      tests.check = finalAttrs.finalPackage.overrideAttrs (prevAttrs: {
        pname = "util-linux-HEAD-check";
        doCheck = true;
        # test_mkfds is linked statically
        dontDisableStatic = true;
        preCheck =
          let
            # Need /bin/bash, /etc/fstab, /sys or socket details that the build
            # sandbox does not have
            excludedTests = [
              "choom/choom"
              "coresched/coresched"
              "enosys/enosys"
              "findmnt/df-options"
              "lsblk/lsblk"
              "lsfd/column-ainodeclass"
              "lsfd/column-type"
              "lsfd/mkfds-netlink-protocol"
              "lsfd/mkfds-socketpair"
              "lsfd/mkfds-tcp"
              "lsfd/mkfds-tcp6"
              "lsfd/mkfds-udp"
              "lsfd/mkfds-udp6"
              "lsfd/mkfds-udp6-lite"
              "lsfd/mkfds-udp-lite"
              "lsfd/mkfds-unix-dgram"
              "lsfd/mkfds-unix-stream"
              "lsfd/mkfds-unix-stream-requiring-sockdiag"
              "lsfd/option-inet"
              "lsfd/option-inet-udplite"
              "unshare/env"
            ];
          in
          ''
            checkFlagsArray+=(
              "TESTS_OPTIONS=--nonroot --show-diff --exclude='${toString excludedTests}'"
            )
          '';
        postPatch = prevAttrs.postPatch + ''
          patchShebangs tests
        '';
      });
      updateScript = nix-update-script {
        extraArgs = [ "--version=branch" ];
      };
    };

    meta = prevAttrs.meta // {
      description = "Set of system utilities for Linux, built from git master";
      homepage = "https://github.com/util-linux/util-linux";
      changelog = "https://github.com/util-linux/util-linux/commits/${finalAttrs.src.rev}";
      maintainers = [ lib.maintainers.skyesoss ];
      teams = [ ];
      platforms = lib.platforms.linux;
    };
  }
)
