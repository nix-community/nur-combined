# psfnova

Options: `console.psfnova`

Uses [PSF Nova](https://github.com/kugland/psfnova) as the font of the virtual
consoles. You choose a preset, and can add charsets and single characters to
it. The font is built with just those.

## Options

| Option       | Default   | Description                                                  |
| ------------ | --------- | ------------------------------------------------------------ |
| `enable`     | `false`   | Use the font, unless `console.font` is set.                  |
| `size`       | `"8x16"`  | Size of the characters in pixels, `"8x16"` or `"16x32"`.     |
| `preset`     | `"cp437"` | Set of characters to start from, see below.                  |
| `charsets`   | `[ ]`     | Charsets to add to the preset.                               |
| `characters` | `[ ]`     | Characters to add to the preset, as they are or as `U+XXXX`. |
| `font`       | read-only | The resulting font file.                                     |

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.psfnova ];
  console.psfnova = {
    enable = true;
    size = "16x32";
    preset = "cp850";
    charsets = [
      "iso-8859-15"
      "powerline"
    ];
    characters = [
      "≠"
      "U+FFFD"
      "αβγ"
    ];
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).

To use the font from the initrd on, also set `console.earlySetup = true`.

## Presets

- One charset: `cp437`, `cp737`, `cp775`, `cp850`, `cp852`, `cp857`, `cp858`,
  `cp860`, `cp861`, `cp863`, `cp865`, `cp866`, `cp869`, `koi8_r`, `koi8_u` and
  `ruscii`.
- Many charsets: `pan_latin` and `greek+eastern_european`. PSF Nova's
  [README](https://github.com/kugland/psfnova#512-glyph-fonts) lists what they
  have.

All of them include ASCII.

## Charsets

`charsets` takes the names of the files in PSF Nova's
[`charsets`](https://github.com/kugland/psfnova/tree/master/charsets)
directory, without `.txt`. The exceptions are `koi8_t`, `kz1048` and
`windows-1258`, for which the font does not have all glyphs.

## Limits

The Linux console takes fonts of 256 or 512 glyphs. Characters that look the
same share a glyph. A preset of one charset leaves room for at least 256 more
glyphs, but `pan_latin` only for 6 (3 in 16x32) and `greek+eastern_european`
for 18 (14 in 16x32). The build fails if the characters do not fit, or if PSF
Nova does not have one of them.

With more than 256 glyphs, the console has fewer colors: the font takes over
one of the bits that select them.
