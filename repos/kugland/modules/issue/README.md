# issue

Options: `console.issue`

Generates a colorful `/etc/issue` for the Linux console. It shows:

- the hostname and the current tty;
- the distro and the kernel release;
- the IPv4 and IPv6 address of each chosen network interface, or `<no ip>` when it has none;
- a reminder to press <kbd>Alt</kbd>+<kbd>SysRq</kbd>+<kbd>K</kbd> (the Secure Attention Key)
  before logging in.

agetty fills in the hostname, tty, distro, kernel and addresses when it shows the prompt, so they
are always current.

![The login prompt on tty1, with the hostname, distro, kernel and IP addresses](./screenshot.png)

## Options

| Option      | Default                                             | Description                       |
| ----------- | --------------------------------------------------- | --------------------------------- |
| `enable`    | `false`                                             | Replace `/etc/issue`.             |
| `padding`   | `16`                                                | Left margin, in columns.          |
| `netIfaces` | `config.hostConfig.{primary,wireless}NetIface`      | Network interfaces to show.       |
| `colors`    | First 16 colors of `config.scheme.toList`           | The 16 console colors, as `rrggbb` hex strings without `#`. |

The defaults of `netIfaces` and `colors` read `config.hostConfig` and `config.scheme`, which are
defined in my own configuration. If you use this module, set both options yourself. `netIfaces`
must not be empty.

## What it does

`/etc/issue` is set (with `lib.mkForce`, mode `0444`) to text that:

1. resets the console and sets the 16-color palette from `colors`;
2. clears the screen and draws the panels;
3. leaves the cursor where agetty will print the login prompt.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.issue ];
  console.issue = {
    enable = true;
    netIfaces = [ "eth0" "wlan0" ];
    colors = [
      "181716" "c74f49" "51c236" "c4903b" "648ecf" "b475ca" "3bc4bf" "ccc8c4"
      "83827b" "ff7068" "7fff57" "ffbf57" "7db7ff" "df91f4" "57fffc" "ffffff"
    ];
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).
