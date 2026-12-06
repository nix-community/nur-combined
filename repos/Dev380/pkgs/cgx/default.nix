{
  lib,
  stdenv,
  fetchurl,
}: let
  version = "0.2.0";

  # cargo-dist publishes one archive per target triple, each holding a single
  # `cgx` binary. Linux builds are taken from the musl archives: they are
  # static-pie, so the same store path works on any glibc and needs no patching.
  sources = {
    x86_64-linux = {
      asset = "x86_64-unknown-linux-musl";
      hash = "sha256-PdYfOZY+/NQ1kFBLOMz+Yh2CwJxlI/Jk+9UlzT552/A=";
    };
    aarch64-linux = {
      asset = "aarch64-unknown-linux-musl";
      hash = "sha256-OSmotTvurDBe0sNqpMA0VBFASzcNwwJMI35OpmbZ6uk=";
    };
    x86_64-darwin = {
      asset = "x86_64-apple-darwin";
      hash = "sha256-8JqJNyhrXfXTvsnvZ2j1ygX/2X28j24rFSVwFW+Wacg=";
    };
    aarch64-darwin = {
      asset = "aarch64-apple-darwin";
      hash = "sha256-xZ9/h8pPs+AwEoZMQIiiNi3nEJMwSJeveA3o+1j0G+8=";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "cgx: upstream publishes no prebuilt binary for ${stdenv.hostPlatform.system}");
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "cgx";
    inherit version;

    src = fetchurl {
      url = "https://github.com/anelson/cgx/releases/download/v${finalAttrs.version}/cgx-${source.asset}.tar.xz";
      inherit (source) hash;
    };

    # The archive unpacks to `cgx-<triple>/`; the binary and its docs sit inside.
    sourceRoot = "cgx-${source.asset}";

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      install -Dm755 cgx $out/bin/cgx
      install -Dm644 LICENSE-MIT $out/share/doc/cgx/LICENSE-MIT
      install -Dm644 LICENSE-APACHE $out/share/doc/cgx/LICENSE-APACHE

      runHook postInstall
    '';

    meta = {
      description = "Run Rust crates like uvx or npx, without installing them first";
      longDescription = ''
        cgx runs Cargo plugins and other Rust binaries without installing them
        globally, doing what you would otherwise do by hand with `cargo install`,
        `cargo binstall`, `cargo update` and `cargo run-bin` in one command.

        It builds with the Rust toolchain already on `PATH`, so it carries no
        toolchain of its own.
      '';
      homepage = "https://github.com/anelson/cgx";
      license = with lib.licenses; [mit asl20];
      mainProgram = "cgx";
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = builtins.attrNames sources;
    };
  })
