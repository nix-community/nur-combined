# locale-en-xx

Options: `i18n.locale-en-xx`

Adds [Xyne's `en_XX.UTF-8@POSIX`](https://xyne.dev/projects/locale-en_xx/) to the system's locales:
English, with ISO 8601 dates, 24-hour time and weeks that start on Monday.

## Options

| Option   | Default | Description                                          |
| -------- | ------- | ---------------------------------------------------- |
| `enable` | `false` | Make the locale available. It is not used by itself. |

## Usage

```nix
{
  i18n = {
    locale-en-xx.enable = true;
    defaultLocale = "en_XX.UTF-8@POSIX";
    # X11 does not know en_XX, and needs this for the Compose key.
    extraLocaleSettings.LC_CTYPE = "en_US.UTF-8";
  };
}
```

Do not set `LC_ALL`, which overrides all of the above.

Programs that bring their own locale data, such as those written with Qt, do not know `en_XX` and
use US formats.

## Home Manager

As a NixOS module, Home Manager uses the system's locales. Standalone, it has its own, without
`en_XX`, and programs fall back to the `C` locale. Point it at the system's:

```nix
{ i18n.glibcLocales = osConfig.i18n.glibcLocales; }
```

`osConfig` is the `config` of the NixOS system, which you have to pass in `extraSpecialArgs`.

## How it works

nixpkgs' `glibcLocales` can only build the locales that glibc lists. The module sets
`i18n.glibcLocales` to a copy of that package's archive, with `en_XX` added by `localedef`.
