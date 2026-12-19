{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # Vulnerability scanning
    trivy

    # Secret detection
    betterleaks

    # Git hook execution
    prek

    # Trust no code, including your own.
  ];
}
