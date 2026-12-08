{
  pname,
  version,
  appDir,
  releaseUrl,
  hash,
  description,
  homepage,
}:
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  glib,
  gtk3,
  libdrm,
  libglvnd,
  libnotify,
  libsecret,
  libxkbcommon,
  mesa,
  nspr,
  nss,
  pango,
  systemd,
  util-linux,
  vulkan-loader,
  xdg-utils,
  libx11,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxscrnsaver,
  libxtst,
  libxcb,
  extraFlags ? [ ],
}:
assert lib.assertMsg (
  builtins.isList extraFlags && lib.all builtins.isString extraFlags
) "${pname} extraFlags must be a list of strings";
stdenv.mkDerivation (finalAttrs: {
  inherit pname version;

  src = fetchurl {
    url = "${releaseUrl}/${finalAttrs.version}/${appDir}-linux-amd64.deb";
    inherit hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libglvnd
    libnotify
    libsecret
    libxkbcommon
    mesa
    nspr
    nss
    pango
    stdenv.cc.cc.lib
    systemd
    util-linux
    vulkan-loader
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxscrnsaver
    libxtst
    libxcb
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  # Upstream ships a musl build of sharp beside the glibc one. NixOS uses the
  # glibc copy, so the musl interpreter is not a runtime dependency.
  autoPatchelfIgnoreMissingDeps = [
    "libc.musl-x86_64.so.1"
  ];

  # ar + tar, not dpkg-deb: the deb marks chrome-sandbox executable for every
  # user, and dpkg-deb preserves that mode in a way the Nix sandbox rejects.
  unpackPhase = ''
    runHook preUnpack
    ar x "$src"
    tar -xf data.tar.* --no-same-permissions
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/opt" "$out/bin" "$out/share"
    app="$out/opt/${appDir}"
    cp -a "opt/${appDir}" "$app"
    cp -a usr/share/icons "$out/share/icons"
    desktop="share/applications/${pname}.desktop"
    install -Dm644 "usr/$desktop" "$out/$desktop"
    substituteInPlace "$out/$desktop" \
      --replace-fail "/opt/${appDir}/${pname}" "${pname}"

    chmod 755 "$app/${pname}" \
      "$app/chrome-sandbox" \
      "$app/chrome_crashpad_handler"

    makeWrapper "$app/${pname}" "$out/bin/${pname}" \
      --add-flags ${lib.escapeShellArg (lib.escapeShellArgs extraFlags)} \
      --prefix PATH : "${lib.makeBinPath [ xdg-utils ]}" \
      --prefix LD_LIBRARY_PATH : "$app:${
        lib.makeLibraryPath [
          libglvnd
          mesa
          vulkan-loader
          alsa-lib
        ]
      }"

    runHook postInstall
  '';

  meta = {
    inherit description homepage;
    license = lib.licenses.unfree;
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
