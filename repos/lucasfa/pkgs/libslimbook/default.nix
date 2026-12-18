{
  stdenv,
  lib,
  fetchFromGitHub,
  pkg-config,
  meson,
  ninja,
  coreutils,
  util-linux,
  dmidecode,
  gnused,
  gnutar,
  gzip,
  iproute2,
  procps,
  libinputSupport ? true,
  libinput,
  efibootmgrSupport ? true,
  efibootmgr,
  usbutilsSupport ? true,
  usbutils,
  pciutilsSupport ? true,
  pciutils,
}:

let
  # Tools used by the `slimbookctl report` scripts. Tools tied to the running
  # system (journalctl, nmcli, xinput, flatpak, apt...) are deliberately left
  # out: they are looked up on the system PATH, and skipped if missing.
  reportDeps = [
    coreutils
    util-linux
    dmidecode
    gnused
    gnutar
    gzip
    iproute2
    procps
  ]
  ++ lib.optional libinputSupport libinput
  ++ lib.optional efibootmgrSupport efibootmgr
  ++ lib.optional usbutilsSupport usbutils
  ++ lib.optional pciutilsSupport pciutils;
in
stdenv.mkDerivation rec {
  pname = "libslimbook";
  version = "1.29.0";

  src = fetchFromGitHub {
    owner = "Slimbook-Team";
    repo = pname;
    tag = version;
    hash = "sha256-79VQLLTDxeU5wPCY7HzScoNkChi/ZT62C7aqMyWT+UQ=";
  };
  enableParallelBuilding = true;

  nativeBuildInputs = [
    pkg-config
    meson
    ninja
  ];

  postPatch = ''
    substituteInPlace src/slimbookctl.cpp \
      --replace-fail "/usr/libexec" "$out/libexec"
    substituteInPlace slimbook-settings.service slimbook-sleep \
      --replace-fail "/usr/bin" "$out/bin"

    # The report scripts hardcode /usr/bin and /usr/sbin. Call the tools
    # through PATH instead, with reportDeps first, and turn the
    # "[ -f /usr/bin/foo ]" installed checks into PATH lookups.
    for f in report.d/* report-pack; do
      sed -i \
        -e 's|\[ -f /usr/s\?bin/\([a-z-]*\) \]|command -v \1 >/dev/null|' \
        -e 's|/usr/s\?bin/||g' \
        -e "2i export PATH=\"${lib.makeBinPath reportDeps}:\$PATH\"" \
        "$f"
      if grep -q /usr/ "$f"; then
        echo "error: $f still references /usr" >&2
        exit 1
      fi
    done
  '';

  meta = {
    description = "Core functionality for Slimbook apps";
    homepage = "https://github.com/Slimbook-Team/${pname}";
    license = lib.licenses.lgpl3Plus;
    mainProgram = "slimbookctl";
    platforms = lib.platforms.linux;
  };
}
