# google-authenticator-singlesecret

**I’m not a security expert, so use this at your own risk.**

Options: `security.google-authenticator-singlesecret`

This module overlays a patched version of `google-authenticator-libpam` that hardcodes the options
`secret`, `user` and `echo_verification_code`. It works around the inability of the NixOS
`security.pam` module to pass arbitrary options to the Google Authenticator PAM module.

With the original configuration, you can only use secrets stored at your own home directory and
readable by your own user, making it useless for `sudo` (the secret is readable by your user
*before* you acquire privileges). In this version, the secret is readable only by a single user
(default: `totp-auth`), and resides at this user’s home directory (default: `/var/lib/totp-auth`).

This setup only makes sense on a single-user system.

## Options

| Option       | Default              | Description                                                   |
| ------------ | -------------------- | ------------------------------------------------------------- |
| `enable`     | `false`              | Enable the patched PAM module and create the secret's owner.  |
| `user`       | `"totp-auth"`        | System user that owns the secret.                             |
| `secret-dir` | `"/var/lib/totp-auth"` | Home directory of `user`; the secret is `<secret-dir>/secret`. |
| `echo`       | `false`              | Echo the verification code to the terminal while typing it.   |

## What it does

- Adds an overlay that patches `pkgs.google-authenticator`. Because the overlay goes through
  `nixpkgs.overlays`, it has no effect if your system uses an externally supplied `nixpkgs.pkgs`.
- Creates the system user and group `user`, with `secret-dir` as its home (mode `0700`), no login
  shell and a locked password.
- Installs `google-authenticator` and the `setup-google-authenticator-singlesecret.sh` script.

The module doesn’t turn on 2FA for any PAM service by itself. You choose which services use it.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.google-authenticator-singlesecret ];
  security.google-authenticator-singlesecret = {
    enable = true;
    #user = "totp-auth"; # Change the user name if you want
    #secret-dir = "/var/lib/totp-auth"; # Change the secret directory if you want
    echo = true; # If you want the verification code to be echoed to the terminal, I like it.
  };
  security = {
    sudo = {
      enable = true;
      # For some reason, with this config sudo lectures us every time, let's suppress it.
      extraConfig = ''Defaults lecture="never"'';
    };
    pam.services = {
      # Now enable Google Authenticator for su and sudo :-)
      su.googleAuthenticator.enable = true; # enable 2FA for su
      sudo.googleAuthenticator.enable = true; # enable 2FA for sudo
    };
  };
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`).

After adding this and rebuilding your system, you **MUST** run
`setup-google-authenticator-singlesecret.sh` as root to configure the secret for the user you
specified. If you don’t, you will not be able to easily `sudo` again. It’s a good idea to open a
root shell *before* switching to the new configuration, and run the script from there.

The script runs `google-authenticator` to create `<secret-dir>/secret`, then makes the directory
and the secret owned by `user`, with modes `0700` and `0400`.
