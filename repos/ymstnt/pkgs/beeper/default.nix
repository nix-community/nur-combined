{
  lib,
  fetchurl,
  appimageTools,
  makeWrapper,
  asar,
  writeShellApplication,
  curl,
  common-updater-scripts,
  runCommand,
}:
let
  pname = "beeper";
  version = "4.3.462";
  originalSrc = fetchurl {
    url = "https://beeper-desktop.download.beeper.com/builds/Beeper-${version}-x86_64.AppImage";
    hash = "sha256-dBEilamrg6lW78VhPMUulDGl3RGsOtIp9/wmcyrh4S4=";
  };
  src =  runCommand "${pname}-${version}-fixed.AppImage" { } ''
    cp ${originalSrc} $out
    chmod +w $out
    # Beeper 4.2.985+ ships Linux AppImages without the type-2 magic bytes
    # (ASCII "AI" + 0x02 at ELF offset 8) that appimageTools.extract requires.
    # Restore them so extraction matches the existing x86_64-linux packaging path.
    printf 'AI\x02' | dd of=$out bs=1 seek=8 conv=notrunc status=none
  '';

  appimageContents = appimageTools.extract {
    inherit pname version src;

    postExtract = ''
      appRoot="$out/resources/app"
      ${lib.getExe asar} extract "$out/resources/app.asar" "$appRoot"
      rm "$out/resources/app.asar"

      # disable creating a desktop file and icon in the home folder during runtime
      linuxConfigFilename=$appRoot/build/main/linux-*.mjs
      echo "export function registerLinuxConfig() {}" > $linuxConfigFilename

      # disable auto update
      # $1 = the variable holding user conf; rewrite `x.hw_acceleration??!0`
      # into an object spread that also sets auto_update_disabled
      sed -i -E 's/([[:alnum:]_$]+)\.hw_acceleration\?\?!0/{...(\1??{}),auto_update_disabled:true}/g' $appRoot/build/main/user-conf-*.mjs
      
      # prevent updates
      sed -i -E 's/executeDownload\([^)]+\)\{/executeDownload(){return;/g' $appRoot/build/main/AutoUpdater-*.mjs

      # hide version status element on about page otherwise an error message is shown
      sed -i '$ a\.subview-prefs-about > div:nth-child(2) {display: none;}' $appRoot/build/renderer/*.css
    '';
  };
in

appimageTools.wrapAppImage {
  inherit pname version;

  src = appimageContents;

  extraPkgs = pkgs: [ pkgs.libsecret ];

  extraInstallCommands = ''
    install -Dm 644 ${appimageContents}/beepertexts.png $out/share/icons/hicolor/512x512/apps/beepertexts.png
    install -Dm 644 ${appimageContents}/beepertexts.desktop -t $out/share/applications/
    substituteInPlace $out/share/applications/beepertexts.desktop --replace-fail "AppRun" "beeper"

    . ${makeWrapper}/nix-support/setup-hook
    wrapProgram $out/bin/beeper \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}} --no-update" \
      --set APPIMAGE beeper \
      --run 'exec >/dev/null'
  '';

  passthru = {
    updateScript = lib.getExe (writeShellApplication {
      name = "update-beeper";
      runtimeInputs = [
        curl
        common-updater-scripts
      ];
      text = ''
        set -o errexit
        latestLinux="$(curl --silent --output /dev/null --write-out "%{redirect_url}\n" https://api.beeper.com/desktop/download/linux/x64/stable/com.automattic.beeper.desktop)"
        version="$(echo "$latestLinux" | grep --only-matching --extended-regexp '[0-9]+\.[0-9]+\.[0-9]+')"
        update-source-version beeper "$version"
      '';
    });

    # needed for nix-update
    src = originalSrc;
  };

  meta ={
    description = "Universal chat app";
    longDescription = ''
      Beeper is a universal chat app. With Beeper, you can send
      and receive messages to friends, family and colleagues on
      many different chat networks.
    '';
    homepage = "https://beeper.com";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "beeper";
    platforms = [ "x86_64-linux" ];
  };
}
