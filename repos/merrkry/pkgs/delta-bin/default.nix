{
  pkgs,
  lib,
  callPackage,
  nix-update-script,
  versionCheckHook,
  source ? callPackage ./source.nix { },
}:

let
  upstreamSource = builtins.fetchTarball {
    inherit (source.src) url;
    sha256 = source.src.outputHash;
  };
  upstream = builtins.scopedImport {
    import = _: _: pkgs;
  } "${upstreamSource}/flake.nix";
  outputs = upstream.outputs {
    self = outputs;
    nixpkgs = { inherit lib; };
  };
  upstreamPackage =
    (outputs.packages.${pkgs.stdenv.hostPlatform.system} or outputs.packages.x86_64-linux).delta;
in
upstreamPackage.overrideAttrs (
  finalAttrs: old: {
    __structuredAttrs = true;
    strictDeps = true;

    pname = "delta-bin";

    nativeInstallCheckInputs = (old.nativeInstallCheckInputs or [ ]) ++ [ versionCheckHook ];

    passthru = (old.passthru or { }) // {
      packagingSource = source.src;
      updateScript = nix-update-script {
        extraArgs = [
          "--version=branch"
          "--file=pkgs/delta-bin/update.nix"
          "--override-filename=pkgs/delta-bin/source.nix"
        ];
      };
    };

    meta = old.meta // {
      description = "Code forge built for agents";
      changelog = "https://delta.dev/docs/whats-in-the-latest#${finalAttrs.version}";
      maintainers = with lib.maintainers; [ merrkry ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  }
)
