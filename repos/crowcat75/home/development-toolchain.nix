{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # Task automation
    just
    entr
    inotify-tools

    # Static analysis
    (import ../. { inherit pkgs; }).jscpd
    ast-grep
    statix

    # Regex and text transformation
    rgx
    grex
    sd
  ];
}
