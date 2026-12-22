_: {
  # MX Master 3S settings (DPI, SmartShift, button mapping, battery) have no
  # Logitech Options+ on Linux; Solaar covers them and ships the udev rules
  # that let the logged-in user talk HID++ to the mouse over Bluetooth.
  programs.solaar.enable = true;
}
