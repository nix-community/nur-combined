{ ... }:
{
  sane.programs.usbutils = {
    # usbutils.sandbox.method = null;  # fixes `usbhid-dump`. OTOH `lsusb`, `usb-devices` work under bunpen
    sandbox.extraPaths = [
      "/sys/devices"
      "/sys/bus/usb"
    ];
  };
}
