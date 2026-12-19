{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # Network diagnostics
    nmap
    mtr
    whois
    socat
    openssl
    dig
    ethtool

    # Traffic analysis and monitoring
    termshark
    ngrep
    zeek
    suricata
    bandwhich

    # Wireless networking
    iw
    wavemon
    kismet
    aircrack-ng

    # Hardware inspection
    pciutils
    usbutils

    # Network infrastructure
    # Packages only. No daemon summoning ritual.
    hostapd
    freeradius
    conntrack-tools
  ];
}
