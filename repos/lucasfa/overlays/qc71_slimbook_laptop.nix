final: prev: {
  linuxKernel = prev.linuxKernel // {
    # don't update since most of these come from  nixpkgs
    updateWithSuper = false;

    packagesFor =
      kernel:
      (prev.linuxKernel.packagesFor kernel).extend (
        kFinal: _kPrev:
        (final.lib.filesystem.packagesFromDirectoryRecursive {
          inherit (kFinal) callPackage;
          directory = ../pkgs/linux-packages;
        })
      );
  };
}
