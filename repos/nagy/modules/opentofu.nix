{
  pkgs,
  lib,
  ...
}:

let
  self = import ../. { inherit pkgs; };
in
{
  imports = [ ./shortcommands.nix ];

  environment.systemPackages = [
    (pkgs.opentofu.withPlugins (p: [
      p.integrations_github
      p.gitlabhq_gitlab
      p.hetznercloud_hcloud
      p.terraform-provider-openstack_openstack
      # Not in nixpkgs' providers.json yet; the assert says when that changes.
      (
        assert lib.assertMsg (!(p ? openrouterteam_openrouter))
          "nixpkgs has terraform-providers.openrouterteam_openrouter now: drop the p.mkProvider call in modules/opentofu.nix and use p.openrouterteam_openrouter";
        p.mkProvider {
          owner = "OpenRouterTeam";
          repo = "terraform-provider-openrouter";
          rev = "v0.3.432";
          spdx = "MIT";
          homepage = "https://registry.terraform.io/providers/OpenRouterTeam/openrouter";
          hash = "sha256-pSp9/iQq527DqZ8vZywIEahncf8EkY2QMtpRJF1HxXE=";
          vendorHash = "sha256-0nsHzEO7SltZJMtIVznh7GVl7fAx0n3SrIvyrMdCcBQ=";
        }
      )
    ]))
    # pkgs.opentofu-ls
    self.pug

    pkgs.terragrunt

  ];

  environment.sessionVariables.PUG_PROGRAM = "tofu";

  nagy.shortcommands.commands = {
    # tf = [ "tofu" ];
    tfp = [
      "tofu"
      "plan"
    ];
    tfa = [
      "tofu"
      "apply"
    ];
    tfs = [
      "tofu"
      "show"
    ];
    tfo = [
      "tofu"
      "output"
    ];
  };
}
