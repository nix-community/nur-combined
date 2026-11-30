{
  inputs,
  config,
  lib,
}:

let
  base_path = "${inputs.dotfiles}/config/ai-agents";

in
{
  hooksDir = "${base_path}/hooks";
  rulesDir = "${base_path}/rules";
  # TODO: To be used on hm 26.11
  # plugins = lib.attrsets.genAttrs [ "aws" "eks" ] (
  #   name: "${inputs.sr-marketplace}/plugins/${name}-skills"
  # );
  plugins = lib.map (name: "${inputs.sr-marketplace}/plugins/${name}-skills}") [
    "aws"
    "eks"
  ];
  settings = {
    includeCoAuthoredBy = true;
    model = "opus";
    effortLevel = "high";
    hooks = {
      SessionStart = [
        {
          hooks = [
            {
              type = "command";
              command = "${config.home.homeDirectory}/.claude/hooks/detect-direnv";
            }
            {
              type = "command";
              command = "${config.home.homeDirectory}/.claude/hooks/detect-nix";
            }
            {
              type = "command";
              command = "${config.home.homeDirectory}/.claude/hooks/detect-vcs";
            }
          ];
        }
      ];

      PostToolUse = [
        {
          matcher = "Edit|Write|MultiEdit";
          hooks = [
            {
              type = "command";
              command = "${config.home.homeDirectory}/.claude/hooks/remind-gorin-regen";
            }
          ];
        }
      ];
    };
  };
}
