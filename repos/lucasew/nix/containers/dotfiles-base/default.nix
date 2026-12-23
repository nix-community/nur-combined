{
  lib,
  bashInteractive,
  curl,
  dbus,
  dconf,
  gitMinimal,
  gawk,
  gnugrep,
  gnused,
  gnutar,
  gzip,
  xz,
  which,
  findutils,
  ncurses,
  procps,
  glibc,
  stdenv,
  zlib,
  zstd,
  bzip2,
  openssl,
  sqlite,
  libffi,
  libxml2,
  ...
}:

let
  runtimeLibs = [
    glibc
    (lib.getLib stdenv.cc.cc)
    (lib.getLib zlib)
    (lib.getLib zstd)
    (lib.getLib bzip2)
    (lib.getLib openssl)
    (lib.getLib sqlite)
    (lib.getLib libffi)
    (lib.getLib ncurses)
    (lib.getLib libxml2)
  ];
  libPaths = map (p: "${p}/lib") runtimeLibs;
in
{
  tag = "latest";
  user = "user";
  home = "/user";
  extraDirs = [ ];
  linkSelfDotfiles = false;
  entrypoint = null;

  contents = runtimeLibs ++ [
    bashInteractive
    curl
    dbus
    dconf
    gawk
    gitMinimal
    gnugrep
    gnused
    gnutar
    gzip
    xz
    which
    findutils
    ncurses
    procps
  ];

  extraEnv = [
    "LANG=C.UTF-8"
    "LC_ALL=C.UTF-8"
    "PATH=/user/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
    "LD_LIBRARY_PATH=/lib/x86_64-linux-gnu"
  ];

  # Nixpkgs binaries use /nix/store paths, but modot downloads generic Linux
  # release binaries that expect the FHS loader and libc in standard paths.
  extraCommands = ''
    mkdir -m 755 -p lib64 lib/x86_64-linux-gnu
    ln -sfn ${glibc}/lib/ld-linux-x86-64.so.2 lib64/ld-linux-x86-64.so.2
    for dir in ${lib.concatStringsSep " " libPaths}; do
      if [ -d "$dir" ]; then
        for f in "$dir"/*.so*; do
          if [ -e "$f" ]; then
            ln -sfn "$f" "lib/x86_64-linux-gnu/$(basename "$f")"
          fi
        done
      fi
    done

    # The Nixpkgs dbus package ships a placeholder /etc config because NixOS
    # generates it. Provide a minimal session bus config with dconf service.
    mkdir -m 755 -p etc/dbus-1
    rm -f etc/dbus-1/session.conf
    cat > etc/dbus-1/session.conf <<'EOF'
    <!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
     "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
    <busconfig>
      <type>session</type>
      <keep_umask/>
      <listen>unix:tmpdir=/tmp</listen>
      <auth>EXTERNAL</auth>
      <standard_session_servicedirs/>
      <servicedir>${dconf}/share/dbus-1/services</servicedir>
      <policy context="default">
        <allow send_destination="*" eavesdrop="true"/>
        <allow eavesdrop="true"/>
        <allow own="*"/>
      </policy>
    </busconfig>
    EOF
  '';
}
