{ ... }:
{
  sane.programs.alsa-utils = {
    # alsa-utils: alsactl, amixer, aplay, speaker-test, ...
    sandbox.whitelistAudio = true; # not strictly necessary?
    sandbox.extraPaths = [
      "/dev/snd"
      # /sys paths to fix: `alsactl init`: "alsactl: sysfs_init:53: sysfs path '/sys' is invalid"
      "/sys/kernel/uevent_seqnum"
    ];
    sandbox.autodetectCliPaths = "existingFile"; # for `aplay ./file.wav`
  };
}
