{
  lib,
  stdenv,
  buildGoApplication,
  buildPackages,
  coreutils,
  installShellFiles,
  pname,
  source,
  modules,
}: let
  isStatic = stdenv.hostPlatform.isStatic;
  isMusl = stdenv.hostPlatform.isMusl;
in
  buildGoApplication (
    {
      inherit pname modules;
      inherit (source) src version;

      subPackages = ["cmd/sing-box"];

      # with_naive_outbound links prebuilt cronet-go libcronet.a archives that carry ThinLTO bitcode
      CGO_ENABLED = "1";
      CGO_LDFLAGS = "-fuse-ld=lld";
      # Older cronet-go releases pass -l:libcronet.a, which Go 1.27.4+ rejects unless allowlisted
      CGO_LDFLAGS_ALLOW = "-l:libcronet\\.a";

      tags =
        [
          "with_gvisor"
          "with_quic"
          "with_dhcp"
          "with_wireguard"
          "with_utls"
          "with_acme"
          "with_clash_api"
          "with_tailscale"
          "with_ccm"
          "with_ocm"
          "with_naive_outbound"
          "with_grpc"
          "with_awg"
          "with_openvpn"
          "with_openconnect"
          "with_masque"
          "with_kcp"
          "with_sudoku"
          "with_shadowquic"
          "with_bond"
          "with_call"
          "with_xdrive"
          "with_ikev2"
          "with_v2ray_api"
          "with_conntrack"
          "badlinkname"
          "tfogo_checklinkname0"
        ]
        ++ lib.optional isMusl "with_musl";

      ldflags =
        [
          "-s"
          "-w"
          "-X=github.com/sagernet/sing-box/constant.Version=${source.version}"
          "-X=runtime.godebugDefault=multipathtcp=0,tlssha1=1"
          "-checklinkname=0"
        ]
        ++ lib.optionals isStatic [
          "-linkmode=external"
          "-extldflags=-static"
        ];

      # pkgsStatic cross bintools misses cache.nixos.org and prefixes ld.lld, while GCC -fuse-ld=lld looks up unprefixed ld.lld
      nativeBuildInputs =
        if isStatic
        then [
          buildPackages.llvmPackages_latest.lld
          buildPackages.removeReferencesTo
        ]
        else [
          installShellFiles
          buildPackages.rustc.llvmPackages.bintools
        ];

      # Omitting pwd avoids cross-platform IFD; wire local ./replace/* submodules after goConfigHook and patch v6.0.0's tailscale mismatch
      preBuild = ''
        if grep -qF 'b[0] == device.MessageInitiationType' replace/tailscale/wgengine/magicsock/magicsock.go 2>/dev/null; then
          substituteInPlace replace/tailscale/wgengine/magicsock/magicsock.go \
            --replace-fail 'b[0] == device.MessageInitiationType' 'binary.LittleEndian.Uint32(b) == device.DefaultMessageInitiationType'
        fi
        # Tailscale magicsock manages its own sockets; wireguard-go BindUpdate closes them without reopening
        if [[ -f replace/wireguard-go/device/h_handshake_rebind.go ]] && ! grep -qF 'if _, ok := device.net.bind.(interface{ Rebind() }); ok {' replace/wireguard-go/device/h_handshake_rebind.go; then
          substituteInPlace replace/wireguard-go/device/h_handshake_rebind.go \
            --replace-fail \
            $'func (peer *Peer) rebindAfterFailedHandshake(trigger string) {\n\tdevice := peer.device\n' \
            $'func (peer *Peer) rebindAfterFailedHandshake(trigger string) {\n\tdevice := peer.device\n\tif _, ok := device.net.bind.(interface{ Rebind() }); ok {\n\t\treturn\n\t}\n'
        fi
        cp ${./power_darwin.go} route/power_darwin.go
        cp ${./power_linux.go} route/power_linux.go
        cp ${./power_other.go} route/power_other.go
        substituteInPlace route/network.go \
          --replace-fail 'if runtime.GOOS == "windows" {' 'if runtime.GOOS == "windows" || runtime.GOOS == "darwin" || runtime.GOOS == "linux" || runtime.GOOS == "android" {' \
          --replace-fail 'winpowrprof.NewEventListener(r.notifyWindowsPowerEvent)' 'newPlatformPowerListener(r.notifyWindowsPowerEvent)'
        localReplaceRegex='^[[:space:]]*(replace[[:space:]]+)?([^[:space:]]+)([[:space:]]+[^[:space:]]+)?[[:space:]]*=>[[:space:]]*\./([^[:space:]]+)'
        while IFS= read -r line; do
          line="''${line%%//*}"
          if [[ "$line" =~ $localReplaceRegex ]]; then
            module="''${BASH_REMATCH[2]}"
            rel="''${BASH_REMATCH[4]}"
            mkdir -p "vendor/$(dirname "$module")"
            rm -rf "vendor/$module"
            ln -s "$PWD/$rel" "vendor/$module"
          fi
        done < go.mod
      '';

      doCheck = true;

      postInstall =
        (
          if isStatic
          then ''
            # buildPackages.go patches stdlib time/mime/net with build-platform store paths; scrubbing them preserves /usr and /etc or built-in fallbacks
            remove-references-to \
              -t ${buildPackages.tzdata} \
              -t ${buildPackages.mailcap} \
              -t ${buildPackages.iana-etc} \
              $out/bin/sing-box
          ''
          else ''
            installShellCompletion release/completions/sing-box.{bash,fish,zsh}

            substituteInPlace release/config/sing-box{,@}.service \
              --replace-fail "/usr/bin/sing-box" "$out/bin/sing-box" \
              --replace-fail "/bin/kill" "${coreutils}/bin/kill"
            install -Dm444 -t "$out/lib/systemd/system/" release/config/sing-box{,@}.service

            install -Dm444 release/config/sing-box-split-dns.xml $out/share/dbus-1/system.d/sing-box-split-dns.conf
          ''
        )
        + ''
          install -Dm644 LICENSE README.md -t $out/share/doc/${pname}
        '';

      doInstallCheck = true;
      installCheckPhase =
        ''
          runHook preInstallCheck

          singBoxVersion="$($out/bin/sing-box version)"
          echo "$singBoxVersion"

          echo "$singBoxVersion" | grep -F 'sing-box version ${source.version}'
          echo "$singBoxVersion" | grep -F 'with_naive_outbound'
          echo "$singBoxVersion" | grep -F 'CGO: enabled'
        ''
        + lib.optionalString isMusl ''
          echo "$singBoxVersion" | grep -F 'with_musl'
        ''
        + ''
          $out/bin/sing-box --help >/dev/null

          test -f $out/share/doc/${pname}/LICENSE
          test -f $out/share/doc/${pname}/README.md

          runHook postInstallCheck
        '';

      meta = {
        description = "Hiddify fork of the universal proxy platform sing-box";
        homepage = "https://github.com/hiddify/hiddify-sing-box";
        changelog = "https://github.com/hiddify/hiddify-sing-box/commits/${source.rev}";
        license = lib.licenses.gpl3Plus;
        mainProgram = "sing-box";
        maintainers = [
          {
            name = "mzwing";
          }
        ];
        platforms =
          if isStatic
          then [
            "x86_64-linux"
            "aarch64-linux"
          ]
          else [
            "x86_64-linux"
            "aarch64-linux"
            "aarch64-darwin"
          ];
      };
    }
    // lib.optionalAttrs isStatic {
      allowedReferences = [];
    }
  )
