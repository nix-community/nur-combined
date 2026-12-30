let
  inherit (builtins) readFile;
in {
  perSystem = {pkgs, ...}: {
    legacyPackages.propose-pin-update = pkgs.writeShellApplication {
      name = "propose-pin-update";
      # The caller provides tangled-tg.
      runtimeInputs = with pkgs; [
        # keep-sorted start
        git
        jq
        tack
        # keep-sorted end
      ];
      text = readFile ../scripts/propose-pin-update.sh;
      meta.description = "Open a Tangled pull request with updated tack pins";
    };
  };
}
