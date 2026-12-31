{ inputs, pkgs, ... }:
let
  passkey = inputs.linux-passkey.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [ inputs.linux-passkey.nixosModules.default ];

  services.linux-passkey = {
    enable = true;
    user = "shelvacu";
  };
  security.tpm2.applyUdevRules = true;

  programs.firefox = {
    nativeMessagingHosts.packages = [ passkey.default ];
    policies.ExtensionSettings."linux-passkey@koxu1996" = {
      installation_mode = "force_installed";
      install_url = "file://${passkey.browser-extension}/linux-passkey.xpi";
      updates_disabled = true;
    };
  };
}
