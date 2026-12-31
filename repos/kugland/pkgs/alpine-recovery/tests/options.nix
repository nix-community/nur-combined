# Checks for the arguments of the image, including the ones that must fail.
{
  pkgs,
  image,
}:
let
  # Variants of the image that compress quickly.
  variant = args: image.override ({ compressionLevel = 1; } // args);

  # The build of drv must fail, with message in its log.
  fails =
    drv: message:
    pkgs.runCommand "${drv.name}-fails-check"
      {
        failed = pkgs.testers.testBuildFailure drv;
        inherit message;
      }
      ''
        grep -F -- "$message" $failed/testBuildFailure.log
        touch $out
      '';

  # A small stand-in for linux-firmware.
  firmware = pkgs.runCommand "fake-firmware" { } ''
    mkdir -p $out/lib/firmware/vendor
    echo one > $out/lib/firmware/vendor/a.bin
    ln -s a.bin $out/lib/firmware/vendor/b.bin
    echo no > $out/lib/firmware/vendor/other.fw
  '';
  withFirmware =
    extraFirmware:
    (image.override {
      inherit extraFirmware;
      linux-firmware = firmware;
    }).rootfs;
in
{
  alpine-recovery-extra-packages =
    let
      inherit
        (image.override {
          extraPackages = [
            "tmux"
            "xfsprogs"
          ];
        })
        rootfs
        apks
        ;
    in
    # The choice of packages does not affect the fixed-output derivation.
    assert apks.outPath == image.apks.outPath;
    pkgs.runCommand "alpine-recovery-extra-packages-check" { } ''
      test -x ${rootfs}/root/usr/bin/tmux
      test -x ${rootfs}/root/sbin/mkfs.xfs
      test -x ${rootfs}/root/sbin/cryptsetup
      touch $out
    '';
  alpine-recovery-unknown-package =
    fails (variant { extraPackages = [ "nosuchpkg" ]; }).rootfs
      "nosuchpkg (no such package)";
  alpine-recovery-kernel-package =
    fails (variant { extraPackages = [ "zfs-lts" ]; }).rootfs
      "alpine-recovery: extraPackages must not pull in linux-lts";

  alpine-recovery-firmware-package =
    fails (variant { extraPackages = [ "linux-firmware-amdgpu" ]; }).rootfs
      "alpine-recovery: use extraFirmware instead of linux-firmware packages";
  alpine-recovery-extra-firmware = pkgs.runCommand "alpine-recovery-extra-firmware-check" { } ''
    cd ${withFirmware [ "vendor/*.bin" ]}/root/lib/firmware
    test -f vendor/b.bin
    test ! -L vendor/b.bin
    test "$(cat vendor/b.bin)" = one
    test ! -e vendor/other.fw
    test -d rtl_nic
    touch $out
  '';
  alpine-recovery-no-firmware = fails (withFirmware [
    "nope/*"
  ]) "alpine-recovery: no firmware matches: nope/*";
  alpine-recovery-bad-firmware = fails (withFirmware [
    "../*"
  ]) "alpine-recovery: invalid firmware pattern: ../*";

  alpine-recovery-extra-modules =
    let
      inherit (image.override { extraKernelModules = [ "raid1" ]; }) rootfs;
    in
    pkgs.runCommand "alpine-recovery-extra-modules-check" { nativeBuildInputs = [ pkgs.kmod ]; } ''
      root=${rootfs}/root
      modprobe -d $root -S "$(ls $root/lib/modules)" --show-depends raid1
      touch $out
    '';
  alpine-recovery-unknown-module =
    fails (variant { extraKernelModules = [ "nosuchmod" ]; }).rootfs
      "alpine-recovery: unknown kernel module: nosuchmod";

  # Nothing of it is left, not even in the help.
  alpine-recovery-no-wifi =
    let
      custom = variant { wifi = false; };
    in
    pkgs.runCommand "alpine-recovery-no-wifi-check"
      {
        nativeBuildInputs = with pkgs; [
          cpio
          zstd
        ];
      }
      ''
        mkdir with without
        zstd -dc ${(variant { }).initrd} | (cd with && cpio -idm --quiet --no-absolute-filenames)
        zstd -dc ${custom.initrd} | (cd without && cpio -idm --quiet --no-absolute-filenames)
        find_wifi() {
          find $1 -name 'wifi*' -o -name 'wpa_*' -o -name '*80211*' -o -name 'iwl*' -o -name 'regulatory.db*'
        }
        [ "$(find_wifi with | wc -l)" -ge 10 ]
        grep wifi-up with/etc/recovery-help
        [ -z "$(find_wifi without)" ]
        ! grep -i wi-*fi without/etc/recovery-help
        test -x without/usr/bin/net-up
        touch $out
      '';

  alpine-recovery-settings =
    let
      custom = variant {
        extraTools = [
          "${pkgs.pkgsStatic.hello}/bin/hello"
          # A store path itself, as for a path literal.
          "${pkgs.runCommand "greet" { } "cp ${pkgs.pkgsStatic.hello}/bin/hello $out"}"
        ];
        hostName = "rescue";
        mirror = "https://mirror.example/alpine";
        title = "Rescue";
        sortKey = "aa-rescue";
        kernelParams = [
          "quiet"
          "foo=bar"
        ];
        # Shown as it is, not run by the shell.
        helpText = "Call $HOME `reboot`\nHELP";
      };
    in
    pkgs.runCommand "alpine-recovery-settings-check"
      {
        nativeBuildInputs = with pkgs; [
          binutils
          cpio
          zstd
        ];
      }
      ''
        fail() { echo "FAIL: $*" >&2; exit 1; }
        objcopy -O binary --dump-section .osrel=osrel --dump-section .cmdline=cmdline \
          ${custom}/alpine-recovery.efi /dev/null
        grep -qx 'ID=aa-rescue' osrel || fail ID
        grep -qx 'NAME="Rescue"' osrel || fail NAME
        grep -qx 'PRETTY_NAME="Rescue ${image.iso.version}"' osrel || fail PRETTY_NAME
        [ "$(tr -d '\0\n' < cmdline)" = "quiet foo=bar" ] || fail cmdline

        mkdir root
        zstd -dc ${custom.initrd} | (cd root && cpio -idm --quiet --no-absolute-filenames)
        test -x root/opt/static/bin/hello || fail "extra tool"
        test -x root/opt/static/bin/greet || fail "extra tool from a store path"
        test -x root/opt/static/bin/ntfs-3g || fail "built-in tool"
        [ "$(cat root/etc/hostname)" = rescue ] || fail "host name"
        printf 'https://mirror.example/alpine/v${image.iso.branch}/%s\n' main community |
          cmp - root/etc/apk/repositories || fail mirror
        printf '%s\n' 'Call $HOME `reboot`' HELP | cmp - root/etc/recovery-help || fail "help text"
        touch $out
      '';
  alpine-recovery-dynamic-tool =
    fails (variant { extraTools = [ "${pkgs.hello}/bin/hello" ]; }).initrd
      "alpine-recovery: not a static program: ";
  alpine-recovery-tool-directory =
    fails (variant { extraTools = [ "${pkgs.pkgsStatic.hello}" ]; }).initrd
      "alpine-recovery: not a static program: ";
  alpine-recovery-duplicate-tool =
    fails (variant { extraTools = pkgs.lib.replicate 2 "${pkgs.pkgsStatic.hello}/bin/hello"; }).initrd
      "alpine-recovery: duplicate program: hello";

  alpine-recovery-console =
    let
      unpack =
        name: args:
        "zstd -dc ${(variant args).initrd} | (mkdir ${name} && cd ${name} && cpio -idm --quiet --no-absolute-filenames etc/keymap.bmap etc/font.psf etc/X11/xorg.conf.d/00-keyboard.conf 'usr/share/X11/xkb/*')";
      symbols = pkgs.writeText "symbols" "xkb_symbols \"basic\" { include \"us\" };\n";
      fontFile = pkgs.runCommand "font.psfu" { } ''
        zcat ${pkgs.kbd}/share/consolefonts/LatArCyrHeb-16.psfu.gz > $out
      '';
    in
    pkgs.runCommand "alpine-recovery-console-check"
      {
        nativeBuildInputs = with pkgs; [
          cpio
          zstd
        ];
      }
      ''
        fail() { echo "FAIL: $*" >&2; exit 1; }
        ${unpack "default" { }}
        ${unpack "named" {
          keymap = "br-abnt2";
          font = "Lat2-Terminus16";
        }}
        ${unpack "path" {
          font = fontFile;
          keymap = "${pkgs.kbd}/share/keymaps/i386/qwerty/br-abnt2.map.gz";
        }}
        ${unpack "xkb" {
          keymap = "${pkgs.kbd}/share/keymaps/i386/qwerty/br-abnt2.map.gz";
          xkb = {
            layout = "mine,us";
            options = "caps:ctrl_modifier";
            extraLayouts.mine.symbolsFile = symbols;
          };
        }}

        [ "$(head -c 7 default/etc/keymap.bmap)" = bkeymap ] || fail "not a keymap"
        [ "$(head -c 7 named/etc/keymap.bmap)" = bkeymap ] || fail "not a keymap"
        if cmp -s default/etc/keymap.bmap named/etc/keymap.bmap; then fail "same keymap"; fi

        layout=etc/X11/xorg.conf.d/00-keyboard.conf
        grep -q '"XkbLayout" "us"' default/$layout || fail "default X layout"
        grep -q '"XkbLayout" "br"' named/$layout || fail "X layout"
        grep -q '"XkbModel" "abnt2"' named/$layout || fail "X keyboard model"
        if grep -q XkbVariant named/$layout; then fail "empty X variant"; fi
        [ ! -e path/$layout ] || fail "X layout for a keymap file"
        grep -q '"XkbLayout" "mine,us"' xkb/$layout || fail "explicit X layout"
        grep -q '"XkbOptions" "caps:ctrl_modifier"' xkb/$layout || fail "explicit X options"
        if grep -q -e XkbModel -e XkbVariant xkb/$layout; then fail "X settings that are not set"; fi
        cmp ${symbols} xkb/usr/share/X11/xkb/symbols/mine || fail "X symbols"

        [ ! -e default/etc/font.psf ] || fail "font by default"
        zcat ${pkgs.kbd}/share/consolefonts/Lat2-Terminus16.psfu.gz | cmp - named/etc/font.psf ||
          fail "named font"
        cmp ${fontFile} path/etc/font.psf || fail "font from a path"
        touch $out
      '';
  alpine-recovery-unknown-font =
    fails (variant { font = "nosuchfont"; }).initrd
      "alpine-recovery: font not found: nosuchfont";

  alpine-recovery-microcode =
    let
      # Early-initrd images like the ones in nixpkgs, without the unfree contents.
      vendor =
        name:
        pkgs.runCommand "fake-microcode-${name}" { nativeBuildInputs = [ pkgs.cpio ]; } ''
          mkdir -p kernel/x86/microcode
          echo ${name} > kernel/x86/microcode/${name}.bin
          find kernel | cpio -o -H newc --quiet > $out
        '';
      intel = vendor "GenuineIntel";
      amd = vendor "AuthenticAMD";
      efi = microcode: "${variant { inherit microcode; }}/alpine-recovery.efi";
    in
    pkgs.runCommand "alpine-recovery-microcode-check"
      {
        nativeBuildInputs = [ pkgs.binutils ];
      }
      ''
        fail() { echo "FAIL: $*" >&2; exit 1; }
        has() { grep -q "kernel/x86/microcode/$2.bin" "$1"; }
        objcopy -O binary --dump-section .ucode=one ${efi [ amd ]} /dev/null
        objcopy -O binary --dump-section .ucode=both ${
          efi [
            intel
            amd
          ]
        } /dev/null
        has one AuthenticAMD || fail "one vendor"
        if has one GenuineIntel; then fail "the other vendor is there too"; fi
        has both AuthenticAMD || fail "both vendors: AMD"
        has both GenuineIntel || fail "both vendors: Intel"
        objdump -h ${image}/alpine-recovery.efi > sections
        grep -q '\.linux' sections || fail "cannot read the sections"
        if grep -q '\.ucode' sections; then fail "microcode by default"; fi
        touch $out
      '';
}
