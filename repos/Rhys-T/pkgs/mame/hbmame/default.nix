{
    mame, lib, fetchFromGitHub, fetchpatch, iconConvTools, makeDesktopItem, stdenv,
    writeShellScript,
    common-updater-scripts,
    coreutils,
    qt6, sdl3, sdl3-ttf,
    gitMinimal,
    jq,
    nix-prefetch-git,
    maintainers,
    myLib,
}: let
    mameArgs = lib.functionArgs mame.override;
    mame' = mame.override (lib.intersectAttrs mameArgs {
            papirus-icon-theme = "DUMMY";
            
            # Upstream MAME and HBMAME have both been updated to use Qt6 instead:
            libsForQt5 = qt6;
            inherit (qt6) qtbase wrapQtAppsHook;
            
            # <https://github.com/NixOS/nixpkgs/pull/495586>
            SDL2 = sdl3;
            SDL2_ttf = sdl3-ttf;
    });
    # <https://github.com/NixOS/nixpkgs/pull/495586>
    needsSDL3Patch = !(mameArgs?sdl3);
    mame'' = mame'.overrideAttrs (old: lib.optionalAttrs needsSDL3Patch {
        makeFlags = (old.makeFlags or []) ++ ["OSD=sdl3"];
        postPatch = (old.postPatch or "") + lib.optionalString stdenv.hostPlatform.isDarwin ''
            substituteInPlace scripts/src/osd/sdl3.lua --replace-fail \
              'backtick("sw_vers -productVersion")' \
              "os.getenv('MACOSX_DEPLOYMENT_TARGET') or '$darwinMinVersion'"
        '';
    });
    hbmame' = mame''.overrideAttrs (old: rec {
        pname = "hbmame";
        version = "0.289.6";
        src = fetchFromGitHub {
            owner = "Robbbert";
            repo = "hbmame";
            tag = "tag${builtins.replaceStrings [ "." ] [ "" ] (lib.removePrefix "0." version)}";
            hash = "sha256-JoJKG/0qmsL9aZlmZoL2so1xKAdeDCbbcTpkkkfxhbM=";
            forceFetchGit = true; # Avoids unstable hash issues - see:
            # https://github.com/NixOS/nixpkgs/issues/84312
            # https://github.com/NixOS/nixpkgs/issues/259488
        };
        nativeBuildInputs = (old.nativeBuildInputs or []) ++ [iconConvTools];
        desktopItems = [
            (makeDesktopItem {
                name = "HBMAME";
                desktopName = "HBMAME";
                exec = "hbmame";
                icon = "hbmame";
                type = "Application";
                genericName = "Multi-purpose homebrew emulation framework";
                # comment = "Play vintage games using the MAME emulator";
                categories = [ "Game" "Emulator" ];
                keywords = [ "Game" "Emulator" "Arcade" ];
            })
        ];
        outputs = lib.lists.remove "tools" (old.outputs or ["out"]);
        patches = lib.pipe old.patches [
            (builtins.filter (patch: !(lib.hasSuffix "13890.patch" (""+patch))))
        ];
        postPatch = builtins.replaceStrings [''
            substituteInPlace src/emu/emuopts.cpp \
              --subst-var-by mamePath "$out/opt/mame"
        ''] [''
            for file in src/emu/emuopts.cpp src/osd/modules/lib/osdobj_common.cpp; do
              substituteInPlace "$file" \
                --subst-var-by mamePath "$out/opt/mame"
            done
        ''] old.postPatch;
        makeFlags = map (x: if x == "TOOLS=1" then "TOOLS=0" else x) (old.makeFlags or []) ++ ["TARGET=hbmame"];
        installPhase = let
            installPhaseParts = builtins.match "(.*)install -Dm644 [^ ]* [^ ]*/mame\\.svg(.*)" old.installPhase;
            installPhase' = ''
                ${builtins.elemAt installPhaseParts 0}
                icoFileToHiColorTheme src/osd/winui/res/hbmame.ico hbmame "$out"
                ${builtins.elemAt installPhaseParts 1}
            '';
            installPhaseParts' = builtins.match "(.*)# mame-tools.*mv \\$tools/bin/[{],mame-[}]split(.*)" installPhase';
            installPhase'' = lib.concatStrings installPhaseParts';
        in builtins.replaceStrings [
            "install -Dm755 mame -t $out/bin"
            "{artwork,bgfx,plugins,language,ctrlr,keymaps,hash}"
            "installManPage docs/man/*.1 docs/man/*.6"
        ] [
            "install -Dm755 hbmame -t $out/bin"
            "{artwork,bgfx,plugins,language,ctrlr,hash}" # no keymaps included with HBMAME
            "" # no man pages
        ] installPhase'';
        # Make <https://github.com/NixOS/nixpkgs/pull/594312> target the right executable name
        ${if old?preFixup then "preFixup" else null} = builtins.replaceStrings ["$out/bin/mame"] ["$out/bin/hbmame"] old.preFixup;
        postFixup = let
            postFixup = builtins.replaceStrings ["moveToOutput share/man/man1 $tools"] [""] (old.postFixup or "");
        in if postFixup == "\n" then null else postFixup;
        env = (old.env or {}) // {
            NIX_CFLAGS_COMPILE = (old.env.NIX_CFLAGS_COMPILE or "") + lib.optionalString stdenv.cc.isClang (
                " -Wno-error=unused-but-set-variable -Wno-error=unused-private-field"
                # https://github.com/llvm/llvm-project/issues/62254
                + lib.optionalString (stdenv.hostPlatform.isDarwin && lib.versionOlder stdenv.cc.version "18") " -fno-builtin-strrchr"
                # Work around HBMAME version of https://github.com/mamedev/mame/issues/13453
                + lib.optionalString (lib.versionAtLeast stdenv.cc.version "20") " -Wno-error=nontrivial-memcall"
            )
            # HBMAME is using snprintf as an ersatz strlcpy in src/devices/bus/nscsi/cd.h, but gcc is complaining about the potential truncation, so:
             + " -Wno-error=format-truncation";
        };
        passthru = (old.passthru or {}) // {
            tools = throw "HBMAME's copies of the MAME tools are not supported by the HBMAME developer, and have been removed. Please use the upstream `mame.tools` instead.";
            updateScript = writeShellScript "update-hbmame" ''
                PATH=${lib.makeBinPath [
                    common-updater-scripts
                    gitMinimal
                    jq
                ]}
                set -euo pipefail
                latestVersion="$(
                    git ls-remote -t --refs https://github.com/Robbbert/hbmame | \
                    jq -Rrn '
                        [
                            inputs |
                            match("tag(?<minor>[0-9]{3})(?<patch>[0-9]*)$")
                        ] | max_by(.string) |
                        .captures |
                        .[] |= {key: .name, value: .string} |
                        from_entries |
                        "0." + .minor + (if .patch == "" then "" else "."+.patch end)
                    '
                )"
                update-source-version ''${UPDATE_NIX_ATTR_PATH:-hbmame} "$latestVersion"
            '';
        };
        meta = (old.meta or {}) // {
            description = "Emulator of homebrew and hacked games for arcade hardware";
            longDescription = ''
                HBMAME (HomeBrew MAME) is a derivative of MAME ${builtins.concatStringsSep "." (lib.lists.take 2 (builtins.splitVersion version))}, and contains various hacks and homebrews.
                
                What's in it?
                
                - Homebrew games meant for arcade hardware, or emulators of arcade hardware
                - Hacks of arcade games
                - Test roms and similar that do not generate revenue
                - Selected bootlegs that are not in MAME
                - Games that are enhanced or improved but not suitable for MAME
                - Suitable games that MAME has rejected 
                
                Do NOT report any problems to Mametesters. Any issues can be reported at the 
                [HBMAME forum at MameWorld.info](https://www.mameworld.info/ubbthreads/postlist.php?Cat=&Board=misfitmame).
            '';
            homepage = "https://hbmame.1emulation.com/";
            mainProgram = "hbmame";
            maintainers = with maintainers; [ Rhys-T ];
        };
    });
in hbmame'
