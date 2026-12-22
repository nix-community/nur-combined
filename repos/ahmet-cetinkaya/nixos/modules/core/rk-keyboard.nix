_: {
  # RK's web driver (drive.rkgaming.com) talks to the keyboard through WebHID,
  # which needs read/write access to its hidraw node; uaccess grants that to the
  # logged-in user instead of leaving it root-only.
  services.udev.extraRules = ''
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="258a", ATTRS{idProduct}=="00c8", TAG+="uaccess"
  '';
}
