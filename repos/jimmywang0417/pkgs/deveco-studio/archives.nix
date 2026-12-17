# Only the archive selected by the downstream package is evaluated. Local
# downloads and requireFile have the same flat, fixed-output store path.
{ lib, callPackage, runCommand, requireFile, hdx, home ? builtins.getEnv "HOME" }:
let
  pins = lib.importJSON ./versions.json;
  cli = pins.deveco-command-line-tools;
  impure = builtins.pathExists /etc/hostname;
  login = impure && home != "" && builtins.pathExists "${home}/.config/hdx/credentials.json";
  mac = pins.deveco-studio;
  # Checking availability must not trigger a build during evaluation.
  available = entry: builtins.pathExists (builtins.unsafeDiscardStringContext (stored entry).outPath);
  tool = callPackage ./fetch.nix { inherit hdx; };
  stored = entry: requireFile {
    inherit (entry) name hash;
    hashMode = "flat";
    message = ''
      Download ${entry.name} at https://developer.huawei.com/consumer/cn/download/
      and check its SHA-256. Then run nix store add --mode flat ${entry.name}.
      Alternatively run nix run .#fetch-deveco with an existing hdx login.
    '';
  };
  fetch = component: pin:
    if !login || available pin then
      stored pin
    else
      runCommand pin.name {
        nativeBuildInputs = [ tool ];
        preferLocalBuild = true;
        allowSubstitutes = false;
        __noChroot = true;
        outputHashMode = "flat";
        outputHash = pin.hash;
      } ''
        export HOME=${lib.escapeShellArg home}
        export XDG_CONFIG_HOME="$HOME/.config"
        fetch-deveco --component ${component} --output-dir "$TMPDIR/archives"
        mv "$TMPDIR/archives/${component}.zip" "$out"
      '';
in
assert cli.version == mac.version;
{
  inherit (cli) version;
  inherit impure;
  cliZip = fetch "cli" cli;
  macZip = fetch "mac" mac;
  ready = login || (impure && available mac && available cli);
}
