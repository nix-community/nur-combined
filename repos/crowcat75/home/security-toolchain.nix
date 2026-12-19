{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # Security assessment
    metasploit
    nuclei
    rustscan
    zap
    sqlmap
    ffuf

    # System security auditing
    lynis

    # With great tooling comes great responsibility.
  ];
}
