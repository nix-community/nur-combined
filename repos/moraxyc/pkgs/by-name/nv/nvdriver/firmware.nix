{
  lib,
  runCommand,
  fetchurl,
  python3,
  zstd,
  src,
  version,
  referenceVersion,
  referenceInstaller,
  config,
  acceptLicense ? config.nvidia.acceptLicense or false,
}:

let
  # nvidia_rs defaults to the GSP-RM ABI of this release (gsp_abi=620).
  gspVersion = "620.70.06";
  # Same gate as nixpkgs' NVIDIA driver. Kept lazy so .override can still
  # set acceptLicense.
  gspInstaller =
    lib.throwIfNot acceptLicense
      ''
        nvdriver firmware is extracted from NVIDIA installers. Accept the License For
        Customer Use of NVIDIA Software with nixpkgs.config.nvidia.acceptLicense = true.
      ''
      (fetchurl {
        url = "https://download.nvidia.com/XFree86/Linux-x86_64/${gspVersion}/NVIDIA-Linux-x86_64-${gspVersion}-no-compat32.run";
        hash = "sha256-IIlNiYuDYi44Xc+5NNvWVkcfCeOIIncM9Mn+pBEpkPM=";
      });
in
runCommand "nvdriver-firmware-${version}"
  {
    nativeBuildInputs = [
      python3
      zstd
    ];

    meta = {
      description = "NVIDIA firmware for nvdriver: GSP-RM ${gspVersion} and pre-GSP packs";
      homepage = "https://github.com/QuixiAI/nvdriver";
      license = lib.licenses.unfree;
      sourceProvenance = [ lib.sourceTypes.binaryFirmware ];
      platforms = lib.platforms.linux;
      maintainers = with lib.maintainers; [ moraxyc ];
    };
  }
  ''
    unpackInstaller() {
      local installer=$1 dest=$2
      shift 2
      local skip
      skip=$(sed 's/^skip=//; t; d' "$installer")
      mkdir -p "$dest"
      tail -n +"$skip" "$installer" | zstd -dc | tar -x -C "$dest" "$@"
    }

    unpackInstaller ${referenceInstaller} reference kernel/nvidia/nv-kernel.o_binary
    unpackInstaller ${gspInstaller} gsp firmware/gsp_tu10x.bin firmware/gsp_ga10x.bin LICENSE

    python3 ${src}/tools/extract_gv100_firmware.py \
      --rm-object reference/kernel/nvidia/nv-kernel.o_binary \
      --family all \
      --out packs/gv100.fw \
      --manifest packs/manifest.json

    install -Dm644 -t "$out/lib/firmware/nvidia-rs/${referenceVersion}" packs/*.fw
    install -Dm644 -t "$out/lib/firmware/nvidia/${gspVersion}" gsp/firmware/*.bin
    install -Dm644 gsp/LICENSE "$out/share/licenses/nvdriver-firmware/LICENSE"
  ''
