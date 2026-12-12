final: prev: {
  # qemu-user aborts in qemu_plugin_vcpu_init__async when a forked child of a multithreaded process creates a thread (e.g. nix-daemon)
  qemu-user = prev.qemu-user.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./fork-cpu-ht.patch ];
  });
}
