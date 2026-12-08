final: prev: {
  kdePackages = prev.kdePackages.overrideScope (
    kfinal: kprev: {
      konsole =
        if kprev.konsole.version == "26.04.3" then
          kprev.konsole.overrideAttrs (oldAttrs: {
            patches = (oldAttrs.patches or [ ]) ++ [
              # 962f359cf, MRs !1329 !1330 !1331 (which include !1325) and fc6badcfb
              ./upstream-osc8.patch
              # fixes found by tests/osc8-links, plus its replay test
              ./osc8-fixes.patch
            ];
            # for tests/osc8-links, so the check runs against this very build
            cmakeFlags = (oldAttrs.cmakeFlags or [ ]) ++ [ "-DBUILD_TESTING=ON" ];
            outputs = oldAttrs.outputs ++ [ "osc8tests" ];
            postInstall = (oldAttrs.postInstall or "") + ''
              for t in Osc8StreamTest Osc8ReplayTest; do
                install -Dm755 bin/$t $osc8tests/bin/$t
                rpath=$(patchelf --print-rpath bin/$t | tr : '\n' | grep -v "^$NIX_BUILD_TOP" | paste -sd:)
                patchelf --set-rpath "$out/lib:$rpath" $osc8tests/bin/$t
              done
            '';
          })
        else
          kprev.konsole;
    }
  );
}
