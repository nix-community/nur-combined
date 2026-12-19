{
  services.openssh.knownHosts = {
    # FIXME convert this into toml, since it is only data

    # https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints
    "github.com".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
    "gist.github.com".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";

    # https://docs.gitlab.com/ee/user/gitlab_com/index.html#ssh-host-keys-fingerprints
    "gitlab.com".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAfuCHKVTjquxvt6CM6tdG4SLp1Btn/nOeHHE5UOzRdf";
    # https://about.gitlab.com/blog/gitlabcom-now-supports-post-quantum-ssh/
    "gitlab.com/mldsa44-ed25519" = {
      hostNames = [ "gitlab.com" ];
      publicKey = "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA0Uz39fSn2FbwvYI1Le2MiR8Xh7UrNeYM9n4jxTKNhkSqi3UwE1WqE45/Qbj2C8jvfi78FaveeBiz47OTBulQFW6e4AmDvsVfH7fRDjrY5Lcyrz8NgpEYcQncofqsA+ugWwtZ+zZQ/fdr9jxCkhQ3BLjGYFnKJofMOIeQRyQet/x4lwme1Q20AwqcDX/dMFE2bglT68M/86W06ShiQTSFYQV2FlgFdIUJDT4d+tFWVAAm6ywf+cZXHVwqdAqZeAGDLIuvpiqRmx5gb2KJlUwPe4XSGxe/tGIYcuCzRhONY2AX/VNKKHxDltf1p5myKenVRgJrIi3PpwXe12jlmDNDVSI3SCyhf55wTXhYBD/OZsxLDevIsffXcejwVud97h6JyH10NveKQjVa2aewkj01H7OgGx573EKpXe9CnImVZX3KZGYF5X5kcewgr868xjgZ68XdjrPMZvFmKjydQ8jBWz0lv22CD1Mq9UANNrDNRbbTC2UpngOVkGR3Ww+8Kqoa9QxTvuer0pOhBy29O20bEUlNY0z8ili38kgZfLdQA2P8RauifITDULMCF3Sm/70O7HKgz4gGNJxDmps3QVbXEfxjuemPVgCoGrce2ERX8nR1FaULpKAHhTDaB0e8eDWaCi4vcZQXo9RbieGBbwoFaYFbyfeVfvyFyg6hO/bHiyBpOdX7ndEtoLsY5I+lLqGaPFpOfh+8b0OFjRj+O7+jUW0NZXcvAYHZ51dRGImq/e1UK+o4UUrRkjDVE/+6QQuSP4qn07bOY0EHXzFufRwrKPq14ViCwfGbUO1tX+UVEeuvfz1IrcEzaFrNFcUT+CxXwPF/In85eRBoMR6tzvbjDsyZ9fyGNkrjMw92VcOHzBGgUKaMc1tRJZeWZGlwgMjhBKx1sf09Q/99LuqYeHwanRI+8PvjOaeE+gIRaIY9kRBeWbdGgYCj/jjmsjiXtxsEkZGWWiUnUGRMUU2UNIL2DvQ3ZcrM6/hB+QhOmotCM5Rmn2+U5sbvudvpTurpWGWOL7zoDOO5nJYQxEOCNrfPPCrcfdXKJyYhAZ90ibZBZ2DtNqlF56qWlUdQTJX0N6KUt+rWrmw6hVchVhwyjRf2LhYjrLfJvRvHow6jmmJ/5i8u2WcHWR9L30i0KqphNmNoxvB5u8GseTCdyVvHoYSsIzSH50d8pCAvP/GIQr6oAAfAGe3AAlJfwvAPyhKCEiy12ezOElj4i4UPTV7QBe2Jt6G0cYtdrfyPZYfuaoGh1+NCLBq5CaFoOWZxEc3NnX0gj7T040Ai+HMap4Jduure2r4+lSKY/hwe/EqcK7sErtzMvV2SsuE83pc+MEOtvMffN1DQrqLtiRd1tuwYAR5mhn6Gdylr+dNNlNuGzMX7+9salZ4nteChaHawBusSJBYSvQY5VdwxkeKz4QHOxnnv8scgmoqDsVkBKFvRPbLxklqqeN6BLcI4IFWJhX8HWb7VDyWFBxSxoPktyoD6FBrWwGO0d5zuZXieJm9/11ifVONA/PXKxWuPE833hG4wP7YrnXd0MptzEuA2lDDrufDpt9ZkfJBmht94jKAYiFMhT+qMn9lJnhj/7h8rb9Gx5FCsGRg9H2yblaffyVQHUT1zYJm4Nl+Krj8ovZ7oG+bQ0iXcTRmvxJwI6dZ2hLgf7WgdtH6P/MCFodOMFh6e695QB5g3S3frm5sAGPSg9fj7mtIEunrqPRul1RUMi1E89MdUroq1kD8GprQsvrBtOOmK3wsTvx5Iz8V+U6Ht+5wIPeXydfGEoDdREsso80yHCF9o";
    };

    # https://man.sr.ht/git.sr.ht/#ssh-host-keys
    "sr.ht".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMZvRd4EtM7R+IHVMWmDkVU3VLQTSwQDSAvW0t2Tkj60";
    "git.sr.ht".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMZvRd4EtM7R+IHVMWmDkVU3VLQTSwQDSAvW0t2Tkj60";

    "aur.archlinux.org".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEuBKrPzbawxA/k2g6NcyV5jmqwJ2s+zpgZGZ7tpLIcN";

    "gitlab.freedesktop.org".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOzdNH/aTnOOINO/iGupQ/rYnmKF40ESCrkRg+5JkLVN";

    # https://codeberg.org/Codeberg/org/src/branch/main/Imprint.md#ssh-fingerprints
    "codeberg.org".publicKey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIVIC02vnjFyL+I4RHfvIGNtOgJMe769VTF1VR4EB3ZB";

  };

}
