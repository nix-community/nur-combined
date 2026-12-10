{
  flake.modules.nixos.security-toolkit =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    with lib;
    {
      environment.systemPackages = with pkgs; [
        pi-coding-agent
        nmap
        masscan
        amass
        gobuster
        ffuf
        dnsutils

        # metasploit
        sqlmap
        nikto
        nuclei
        httpx

        wireshark-cli
        termshark
        tcpdump
        aircrack-ng
        bettercap

        mitmproxy

        binwalk
        radare2
        sleuthkit

        hashcat
        john

        netcat-gnu
      ];
    };
}
