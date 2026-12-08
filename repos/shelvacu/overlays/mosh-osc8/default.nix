final: prev: {
  mosh =
    if prev.mosh.version == "1.4.0" then
      prev.mosh.overrideAttrs (oldAttrs: {
        patches = (oldAttrs.patches or [ ]) ++ [
          # backport of https://github.com/mobile-shell/mosh/pull/1360 and https://github.com/mobile-shell/mosh/pull/1440
          ./osc8-hyperlinks.patch
          # ST, BEL and charset designations no longer cancel a pending wrap; links are closed before cursor moves
          ./wrap-and-hyperlink-moves.patch
        ];
      })
    else
      prev.mosh;
}
