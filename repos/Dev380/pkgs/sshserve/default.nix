{
  lib,
  stdenv,
  fetchFromGitHub,
  bash,
  coreutils,
  findutils,
  gawk,
  gnugrep,
  gnused,
  gnutar,
  gzip,
  iproute2,
  less,
  nano,
  openssh,
  openssl,
  perl,
  shadow,
  sudo,
  util-linux,
  vim,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "sshserve";
  version = "unstable-2025-10-31";

  src = fetchFromGitHub {
    owner = "0xP1ckl3d";
    repo = "sshServe";
    rev = "296f0dcd962e272f4a7be0c814afe7683afc3e88";
    hash = "sha256-qZan5zDlgxKAj1Ut11vawBwzIF64TY5Ns+pNN6t0fE0=";
  };

  # Everything the script shells out to: sshd/ssh-keygen, user management,
  # bind mounts, `ip`/`ss`, and the tools it copies into the chroot when
  # --allow-ssh is used. The PATH is baked into the script rather than set by a
  # wrapper because the script re-execs itself through sudo, which would
  # otherwise drop it.
  runtimeDeps = [
    bash
    coreutils
    findutils
    gawk
    gnugrep
    gnused
    gnutar
    gzip
    iproute2
    less
    nano
    openssh
    openssl
    perl
    shadow
    sudo
    util-linux
    vim
  ];

  # sshd only searches distro paths for sftp-server, and NixOS has none of them.
  postPatch = ''
    substituteInPlace sshserve \
      --replace-fail 'set -euo pipefail' 'set -euo pipefail
PATH="${lib.makeBinPath finalAttrs.runtimeDeps}:$PATH"' \
      --replace-fail 'for p in /usr/lib/openssh/sftp-server' \
      'for p in ${openssh}/libexec/sftp-server /usr/lib/openssh/sftp-server'
  '';

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 sshserve $out/bin/sshserve
    runHook postInstall
  '';

  meta = {
    description = "Ephemeral SSH/SFTP server for sharing the current directory";
    homepage = "https://github.com/0xP1ckl3d/sshServe";
    # Upstream ships no license file.
    mainProgram = "sshserve";
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [];
  };
})
