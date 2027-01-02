# abnt2ext

Options: `i18n.abnt2ext`

Sets up [ABNT2 Extended](https://github.com/kugland/abnt2ext), an extended
version of the Brazilian ABNT2 keyboard layout. There is a NixOS module for
X11, the login screen and the consoles, and a Home Manager module for Wayland
compositors, including KDE Plasma.

## NixOS

Exported as `modules.nixos.abnt2ext`.

| Option              | Default         | Description                                                              |
| ------------------- | --------------- | ------------------------------------------------------------------------ |
| `enable`            | `false`         | Make the layout available. It is not used by itself.                     |
| `defaultLayout`     | `false`         | Make it the default layout, unless `services.xserver.xkb.layout` is set. |
| `console.enable`    | `defaultLayout` | Use it on the virtual consoles, unless `console.keyMap` is set.          |
| `capsLockAsControl` | `false`         | Make Caps Lock act as Control.                                           |
| `keymap`            | read-only       | Complete keymap file, see below.                                         |

```nix
{
  i18n.abnt2ext = {
    enable = true;
    defaultLayout = true;
  };
}
```

With `defaultLayout`, `capsLockAsControl` replaces the default value of
`services.xserver.xkb.options`, `terminate:ctrl_alt_bksp`. Add that value to
the option yourself to keep Ctrl+Alt+Backspace.

## Home Manager

Exported as `modules.homeManager.abnt2ext`. It does not need the NixOS module,
so it also works on other distributions.

| Option              | Default                | Description                      |
| ------------------- | ---------------------- | -------------------------------- |
| `enable`            | `false`                | Install the layout.              |
| `capsLockAsControl` | `false`                | Make Caps Lock act as Control.   |
| `xkbOptions`        | `[ ]`                  | Further XKB options.             |
| `hyprland.enable`   | if Hyprland is enabled | Use the layout in Hyprland.      |
| `sway.enable`       | if Sway is enabled     | Use the layout in Sway.          |
| `kde.enable`        | `false`                | Use the layout in KDE Plasma.    |
| `keymap`            | read-only              | Complete keymap file, see below. |

```nix
{
  i18n.abnt2ext.enable = true;
}
```

It installs the layout in `~/.config/xkb`, and configures Sway and Hyprland to
use it if Home Manager manages them. Other Wayland compositors can use the
layout by its name, `abnt2ext`. X11 sessions do not look in `~/.config/xkb`:
they need the NixOS module or, on Arch Linux, the package from the layout's
repository.

Remove `kb_file` and `xkb_file` from your settings: with them, the compositors
ignore the layout and the options.

Home Manager's check of the Sway configuration does not find custom layouts,
so `sway.enable` turns off `wayland.windowManager.sway.checkConfig` by
default.

If you write Hyprland's `settings.input` or, for Lua, `settings.config` as a
list, set `hyprland.enable = false` and add the layout yourself.

Home Manager cannot tell whether you use KDE Plasma, so `kde.enable` is off by
default:

```nix
{
  i18n.abnt2ext = {
    enable = true;
    kde.enable = true;
  };
}
```

It sets the layout and the XKB options in `~/.config/kxkbrc`, through
`qt.kde.settings`, and replaces the ones chosen in System Settings at each
activation. Remove `LayoutList`, `VariantList` and `Options` of `kxkbrc` from
your own `qt.kde.settings`: they take precedence. Plasma reads the changes at
the next login.

If you turn `kde.enable` off, the settings stay in the file, so choose another
layout in System Settings. Do this before you turn `enable` off or remove the
module: if Plasma does not find the layout, it uses its default one, usually
US.

## Complete keymap file

`config.i18n.abnt2ext.keymap` is a complete keymap file, for programs that
cannot load a layout by its name. It includes the XKB options set through the
module. The package `abnt2ext-keymap` is the same without any options.
