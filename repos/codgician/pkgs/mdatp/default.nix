{
  lib,
  stdenvNoCC,
  fetchurl,
  dpkg,
  patchelf,
  installShellFiles,
  buildFHSEnv,
  coreutils,
  gzip,
  runtimeShell,
  extraPkgs ? pkgs: [ ],
  nurTests ? { },
}:

let
  sources = lib.importJSON ./sources.json;

  debArch =
    {
      x86_64-linux = "amd64";
      aarch64-linux = "arm64";
    }
    .${stdenvNoCC.hostPlatform.system}
      or (throw "mdatp: unsupported system ${stdenvNoCC.hostPlatform.system}");

  mdatpRoot = "/opt/microsoft/mdatp";

  baseMeta = {
    description = "Microsoft Defender for Endpoint on Linux";
    homepage = "https://learn.microsoft.com/defender-endpoint/microsoft-defender-endpoint-linux";
    changelog = "https://learn.microsoft.com/defender-endpoint/linux-whatsnew";
    license = lib.licenses.unfree;
    platforms = lib.attrNames sources.hashes;
    maintainers = with lib.maintainers; [ codgician ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };

  unwrapped = stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "mdatp-unwrapped";
    inherit (sources) version ubuntuVersion;

    src = fetchurl {
      url = "https://packages.microsoft.com/ubuntu/${finalAttrs.ubuntuVersion}/prod/pool/main/m/mdatp/mdatp_${finalAttrs.version}_${debArch}.deb";
      hash = sources.hashes.${stdenvNoCC.hostPlatform.system};
    };

    strictDeps = true;
    __structuredAttrs = true;

    nativeBuildInputs = [
      dpkg
      patchelf
      installShellFiles
    ];

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      cp -a opt $out/

      # Create SONAME symlinks normally set up by the Debian postinst script.
      # Derive link names from DT_SONAME so bundled library updates never leave
      # silent dangling symlinks; skip libz so binaries resolve nixpkgs' zlib.
      pushd $out${mdatpRoot}/lib
      for libfile in *.so*; do
        [[ -L $libfile ]] && continue
        [[ $libfile == libz.so.* ]] && continue
        soname=$(patchelf --print-soname "$libfile" 2>/dev/null || true)
        if [[ -n $soname && $soname != "$libfile" && ! -e $soname ]]; then
          ln -s "$libfile" "$soname"
        fi
      done
      popd

      installShellCompletion --cmd mdatp \
        --bash $out${mdatpRoot}/resources/mdatp_completion.bash \
        --zsh $out${mdatpRoot}/resources/mdatp_completion.zsh

      runHook postInstall
    '';

    # Binaries expect the FHS loader and /opt/microsoft/mdatp, and the daemon
    # verifies hashes of its bundled scripts: ship the payload unmodified.
    dontFixup = true;

    meta = baseMeta;
  });

  # mdatp hard-codes /opt/microsoft/mdatp, the FHS loader, /usr/lib64/libpam.so.0
  # for eBPF uprobes, and #!/bin/bash scripts whose SHA-256 hashes the daemon
  # verifies at runtime, so run the unmodified payload inside a bubblewrap FHS
  # environment.
  fhs = buildFHSEnv {
    pname = "mdatp-fhs";
    inherit (sources) version;

    targetPkgs =
      pkgs:
      (with pkgs; [
        acl
        dmidecode
        e2fsprogs
        elfutils
        file
        gnupg
        iproute2
        iptables
        kmod
        libcap
        # The eBPF sensor attaches uprobes to libpam from the FHS library path.
        pam
        procps
        python3
        sqlite
        systemd
        util-linux
        zlib
      ])
      ++ extraPkgs pkgs;

    runScript = "";
    # Services start the sandbox in the background and exit (Type=forking).
    dieWithParent = false;

    extraBuildCommands = ''
      mkdir -p $out${mdatpRoot}
      # Report the host's login and PAM policy rather than shadow's defaults.
      chmod u+w $out/etc
      rm -rf $out/etc/login.defs $out/etc/pam.d
    '';

    extraPreBwrapCmds = ''
      # Show the host /etc as-is so mdatp inspects the real system
      # configuration; the FHS environment only supplies its own entries.
      # Self-referencing fhs.fhsenv is safe because buildFHSEnv excludes
      # extraPreBwrapCmds from the rootfs derivation.
      for i in /etc/*; do
        name=''${i#/etc/}
        if [[ $name == opt || -e ${fhs.fhsenv}/etc/$name || -L ${fhs.fhsenv}/etc/$name ]]; then
          continue
        fi
        symlinks+=(--symlink "/.host-etc/$name" "$i")
        # Also skip buildFHSEnv's own binds of nested entries (e.g. ssl/certs).
        etc_ignored+=("$i" "$i"/*)
      done

      # The daemon greps /boot/config-$(uname -r) for eBPF prerequisites, which
      # NixOS does not install. Rebuild /boot from the host's entries on a
      # tmpfs and add the file there instead of writing to the ESP (vfat
      # rules out an overlay).
      boot_args=()
      kernel_config=/boot/config-$(${lib.getExe' coreutils "uname"} -r)
      if [[ $EUID == 0 && ! -e $kernel_config && -r /proc/config.gz ]]; then
        exec {kernel_config_fd}< <(${lib.getExe' gzip "zcat"} /proc/config.gz)
        ignored+=(/boot)
        boot_args=(--tmpfs /boot)
        for i in /boot/*; do
          if [[ -e $i ]]; then
            boot_args+=(--bind "$i" "$i")
          fi
        done
        boot_args+=(--file "$kernel_config_fd" "$kernel_config")
      fi
    '';

    extraBwrapArgs = [
      "--ro-bind ${unwrapped}${mdatpRoot} ${mdatpRoot}"
      "--bind-try /etc/opt /etc/opt"
      ''"''${boot_args[@]}"''
    ];
  };
in
stdenvNoCC.mkDerivation {
  pname = "mdatp";
  inherit (sources) version;

  strictDeps = true;
  __structuredAttrs = true;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/libexec/mdatp
    ln -s ${fhs}/bin/mdatp-fhs $out/libexec/mdatp/fhs

    cat > $out/bin/mdatp <<EOF
    #!${runtimeShell}
    exec ${fhs}/bin/mdatp-fhs ${mdatpRoot}/sbin/wdavdaemonclient "\$@"
    EOF
    chmod +x $out/bin/mdatp

    ln -s ${unwrapped}/share $out/share

    runHook postInstall
  '';

  passthru = {
    inherit unwrapped fhs;
    updateScript = ./update.sh;
    tests = lib.optionalAttrs (nurTests ? mdatp) {
      inherit (nurTests) mdatp;
    };
  };

  meta = baseMeta // {
    mainProgram = "mdatp";
  };
}
