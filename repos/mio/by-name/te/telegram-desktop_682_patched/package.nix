{ telegram-desktop_682 }:
telegram-desktop_682.overrideAttrs (old: {
  passthru = (old.passthru or { }) // {
    # This patched variant inherits a nixpkgs updater that targets its base
    # package through an src shape nix-update cannot resolve here.
    updateScript = null;
  };
  unwrapped = (
    old.unwrapped.overrideAttrs (_: {
      # see https://github.com/Layerex/telegram-desktop-patches
      patches = (telegram-desktop_682.unwrapped.patches or [ ]) ++ [
        ./0001-telegramPatches.patch
      ];
    })
  );
})
