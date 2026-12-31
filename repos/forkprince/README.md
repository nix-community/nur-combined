# NUR Packages

An [NUR](https://github.com/nix-community/NUR) repository for packages we need.

![Build/Populate Cache](https://github.com/ForkPrince/nur-packages/workflows/Build%2FPopulate%20Cache/badge.svg)
[![Cachix Cache](https://img.shields.io/badge/cachix-forkprince-blue.svg)](https://forkprince.cachix.org)

## Package Types

This repository contains three types of packages:

| Type       | Description                                                                         |
|------------|-------------------------------------------------------------------------------------|
| `custom`   | Packages we maintain outside nixpkgs (e.g., `moonplayer`, `yaagl`).                 |
| `modified` | Packages adjusted to our needs (e.g., `beeper-nightly`, `osu-tachyon`).             |
| `support`  | Packages patched for extra platforms/architectures (e.g., `gimp`, `heroic`).        |

## Packages

<!-- PACKAGES:START -->
| Package | Description |
|---|---|
| [`ab-download-manager`](pkgs/abdm/default.nix) | [ab-download-manager](https://abdownloadmanager.com/), a Download Manager that speeds up your downloads |
| [`achico`](pkgs/achico/default.nix) | [achico](https://github.com/nuance-dev/achico/), minimal free macOS local file compressor app |
| [`alloy`](pkgs/alloy/default.nix) | [alloy](https://flake.co.in/alloy/), run Windows games on your Mac |
| [`altersend`](pkgs/altersend/default.nix) | [altersend](https://altersend.com), send files directly between devices over the internet - no cloud storage, no size limits |
| [`anicraft`](pkgs/anicraft/default.nix) | [anicraft](https://getartcraft.com/apps/anicraft), 2D animation editor |
| [`app-librescore`](pkgs/app-librescore/default.nix) | [app-librescore](https://github.com/LibreScore/app-librescore), app to download sheet music |
| [`armsx2`](pkgs/armsx2/default.nix) | [armsx2](https://armsx2.net), playstation 2 Emulator for ARM64 Platforms |
| [`astris`](pkgs/astris/default.nix) | [astris](https://codeberg.org/V380-Ori/Astris.Binaries), nintendo Switch emulator for Apple silicon Macs |
| [`beeper-nightly`](pkgs/beeper-nightly/default.nix) | [beeper-nightly](https://beeper.com), universal chat app |
| [`beswitched`](pkgs/beswitched/default.nix) | [beswitched](https://gitlab.com/dubiusfafa/beswitched-releases), native macOS Switch emulation app with cross-core saves and cloud backup |
| [`betteraudio`](pkgs/betteraudio/default.nix) | [betteraudio](https://betteraudio.pro/), one menu bar app. Every audio control macOS forgot to ship. |
| [`blip`](pkgs/blip/default.nix) | [blip](https://blip.net/), send any size file between devices |
| [`blockintosh`](pkgs/blockintosh/default.nix) | [blockintosh](https://blockintosh.multision.dev/), native macOS launcher for Minecraft Bedrock Edition |
| [`bluebubbles-server`](pkgs/bluebubbles-server/default.nix) | [bluebubbles-server](https://github.com/BlueBubblesApp/bluebubbles-server), server for forwarding iMessages to clients within the BlueBubbles App ecosystem |
| [`boxtron-bin`](pkgs/boxtron-bin/default.nix) | [boxtron-bin](https://github.com/dreamer/boxtron), steam Play compatibility tool to run DOS games using native Linux DOSBox (This is intended for use in the `programs.steam.extraCompatPackages` option only.) |
| [`brisk`](pkgs/brisk/default.nix) | [brisk](https://github.com/BrisklyDev/brisk), ultra-fast, modern download manager for desktop |
| [`cadcraft`](pkgs/cadcraft/default.nix) | [cadcraft](https://getartcraft.com/apps/cadcraft), deprecated, use cadcraft from nixpkgs 26.11 or unstable instead |
| [`capture-studio`](pkgs/capture-studio/default.nix) | [capture-studio](https://tenzen.studio/capture/), screen recorder and video editor |
| [`clop`](pkgs/clop/default.nix) | [clop](https://lowtechguys.com/clop/), image, video and clipboard optimiser |
| [`compositor`](pkgs/compositor/default.nix) | [compositor](https://github.com/robbietilton/Compositor), the Photoshop alternative for Mac |
| [`compositor-meta`](pkgs/compositor-meta/default.nix) | compositor-meta |
| [`convierto`](pkgs/convierto/default.nix) | [convierto](https://github.com/nuance-dev/convierto/), native macOS file converter app |
| [`cordial`](pkgs/cordial/default.nix) | [cordial](https://github.com/luohoa97/cordial), run Roblox's Android client natively on Linux |
| [`cot-editor`](pkgs/cot-editor/default.nix) | [cot-editor](https://coteditor.com/), plain-text editor for web pages, program source codes and more |
| [`craft-anything`](pkgs/craft-anything/default.nix) | [craft-anything](https://getartcraft.com/apps/craft-anything), understand how software works, then craft your own |
| [`creality-print`](pkgs/creality-print/default.nix) | [creality-print](https://github.com/CrealityOfficial/CrealityPrint), slicer and cloud services for some Creality FDM 3D printers |
| [`crossover`](pkgs/crossover/default.nix) | [crossover](https://www.codeweavers.com/products/crossover-mac), deprecated, use crossover from nixpkgs 26.11 or unstable instead |
| [`deckcraft`](pkgs/deckcraft/default.nix) | [deckcraft](https://getartcraft.com/apps/deckcraft), deprecated, use deckcraft from nixpkgs 26.11 or unstable instead |
| [`designcraft`](pkgs/designcraft/default.nix) | [designcraft](https://getartcraft.com/apps/designcraft), page layout and publishing application |
| [`diffusionbee`](pkgs/diffusionbee/default.nix) | [diffusionbee](https://diffusionbee.com/), run Stable Diffusion locally |
| [`discord`](pkgs/discord/default.nix) | [discord](https://discordapp.com/), deprecated, use discord from nixpkgs 26.11 or unstable instead |
| [`discord-canary`](pkgs/discord/default.nix) | [discord](https://discordapp.com/), deprecated, use discord from nixpkgs 26.11 or unstable instead |
| [`discord-development`](pkgs/discord/default.nix) | [discord](https://discordapp.com/), deprecated, use discord from nixpkgs 26.11 or unstable instead |
| [`discord-ptb`](pkgs/discord/default.nix) | [discord](https://discordapp.com/), deprecated, use discord from nixpkgs 26.11 or unstable instead |
| [`dockdoor`](pkgs/dockdoor/default.nix) | [dockdoor](https://dockdoor.net/), window peeking utility app |
| [`dropshare`](pkgs/dropshare/default.nix) | [dropshare](https://dropshare.app/), file sharing solution |
| [`effectcraft`](pkgs/effectcraft/default.nix) | [effectcraft](https://getartcraft.com/apps/effectcraft), motion graphics and visual effects compositor |
| [`elixiroffice`](pkgs/elixiroffice/default.nix) | [elixiroffice](https://github.com/leag1234/ElixirOffice), open source office suite for users used to MS Office |
| [`emerald-launcher`](pkgs/emerald-launcher/default.nix) | [emerald-launcher](https://github.com/LCE-Hub/LCE-Emerald-Launcher), a FOSS, cross-platform launcher for Minecraft Legacy Edition |
| [`equibop`](pkgs/equibop/default.nix) | [equibop](https://github.com/Equicord/Equibop), custom Discord App aiming to give you better performance and improve linux support |
| [`equicord`](pkgs/equicord/default.nix) | equicord |
| [`figcraft`](pkgs/figcraft/default.nix) | [figcraft](https://getartcraft.com/apps/figcraft), interface design and prototyping |
| [`figura`](pkgs/figura/default.nix) | [figura](https://github.com/nuance-dev/figura/), free macOS native app to remove image backgrounds locally |
| [`filmcraft`](pkgs/filmcraft/default.nix) | [filmcraft](https://getartcraft.com/apps/filmcraft), deprecated, use filmcraft from nixpkgs 26.11 or unstable instead |
| [`finetune`](pkgs/finetune/default.nix) | [finetune](https://github.com/ronitsingh10/FineTune), deprecated, use finetune from nixpkgs 26.11 or unstable instead |
| [`flux-markdown`](pkgs/flux-markdown/default.nix) | [flux-markdown](https://github.com/xykong/flux-markdown), markdown Preview Enhanced for macOS QuickLook |
| [`fluxdown`](pkgs/fluxdown/default.nix) | [fluxdown](https://fluxdown.zerx.dev/), gPU-rendered download manager with a Rust engine |
| [`fluxer-canary-bin`](pkgs/fluxer-canary-bin/default.nix) | [fluxer-canary-bin](https://fluxer.app), fluxer desktop client (canary) |
| [`fluxer-stable-bin`](pkgs/fluxer-stable-bin/default.nix) | [fluxer-stable-bin](https://fluxer.app), fluxer desktop client |
| [`folder-preview-pro`](pkgs/folder-preview-pro/default.nix) | [folder-preview-pro](https://anybox.ltd/folder-preview-pro), quick Look extension for folders |
| [`folio-studio`](pkgs/folio-studio/default.nix) | [folio-studio](https://tenzen.studio/folio/), free InDesign alternative for page layout and publishing |
| [`freebuff`](pkgs/freebuff/default.nix) | [freebuff](https://freebuff.com/), the 100% free coding agent (terminal) |
| [`freesmlauncher`](pkgs/freesmlauncher/default.nix) | [freesmlauncher](https://freesmlauncher.org/), prism Launcher fork that removes offline account restrictions and adds custom auth servers |
| [`fresher`](pkgs/fresher/default.nix) | [fresher](https://getfresher.app/), disk cleaner for macOS that finds what a developer's Mac piles up and removes only what you confirm |
| [`frosty`](pkgs/frosty/default.nix) | [frosty](https://frostyapp.io), twitch client for Linux desktop (ForkPrince fork) |
| [`fx`](pkgs/fx/default.nix) | [fx](https://fx.sh), deprecated, use fx-sh from nixpkgs 26.11 or unstable instead |
| [`genoffice`](pkgs/genoffice/default.nix) | [genoffice](https://genoffice.ai/), free, open-source AI Office suite: Docs, Sheets, Slides, PDF, Markdown and HTML editors with a built-in AI agent |
| [`ghostty`](pkgs/ghostty/default.nix) | ghostty |
| [`gimp`](pkgs/gimp/default.nix) | [gimp](https://www.gimp.org/), gNU Image Manipulation Program |
| [`gitcraft`](pkgs/gitcraft/default.nix) | [gitcraft](https://github.com/MystifiedSky/GitCraft), desktop Git client for exploring repository history and managing everyday changes |
| [`github-desktop`](pkgs/github-desktop/default.nix) | [github-desktop](https://desktop.github.com/), gUI for managing Git and GitHub |
| [`gridcraft`](pkgs/gridcraft/default.nix) | [gridcraft](https://getartcraft.com/apps/gridcraft), deprecated, use gridcraft from nixpkgs 26.11 or unstable instead |
| [`helium-nightly`](pkgs/helium-nightly/default.nix) | [helium](https://github.com/imputnet/helium), private, fast, and honest web browser (nightly builds) |
| [`helixnotes`](pkgs/helixnotes/default.nix) | [helixnotes](https://helixnotes.com), a local, open-source Markdown note-taking app. |
| [`heroic`](pkgs/heroic/default.nix) | [heroic](https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher), native GOG, Epic, and Amazon Games Launcher for Linux, Windows and Mac |
| [`hex`](pkgs/hex/default.nix) | [hex](https://anoma.ly/hex/), local voice dictation that transcribes on your device and pastes at the cursor |
| [`highball`](pkgs/highball/default.nix) | [highball](https://gauthierpiarrette.github.io/highball/), run Windows games on Apple Silicon |
| [`horizon`](pkgs/horizon/default.nix) | [horizon-launcher](https://playhorizon.dev/), launcher for Horizon, a Rust rewrite of the Minecraft: Java Edition client |
| [`hyperkey`](pkgs/hyperkey/default.nix) | [hyperkey](https://hyperkey.app/), convert your caps lock key or any of your modifier keys to the hyper key |
| [`hyprcursor-bibata`](pkgs/hyprcursor-bibata/default.nix) | [hyprcursor-bibata](https://github.com/LOSEARDES77/Bibata-Cursor-hyprcursor), material Based Cursor Theme for Hyprland |
| [`hyprism`](pkgs/hyprism/default.nix) | [hyprism](https://github.com/hyprismteam/Hyprism), unofficial, cross-platform Hytale launcher with isolated instances, mod discovery, and profile management |
| [`hyprpanel`](pkgs/hyprpanel/default.nix) | [hyprpanel](https://github.com/pdf/hyprpanel), an opinionated panel/shell for the Hyprland compositor. |
| [`hytale`](pkgs/hytale/default.nix) | [hytale-launcher](https://hytale.com), official launcher for Hytale |
| [`irori`](pkgs/irori/default.nix) | [irori](https://irori.app), native game launcher that gathers your game libraries around one fire |
| [`keka-external-helper`](pkgs/keka-external-helper/default.nix) | [keka-external-helper](https://github.com/aonez/Keka/wiki/Default-application), helper application for the Keka file archiver |
| [`kryoto-desktop`](pkgs/kryoto-desktop/default.nix) | [kryoto-desktop](https://github.com/kyrotooooo/kryoto-desktop), find a game, download it and play it |
| [`kryoto-minecraft-launcher`](pkgs/kryoto-minecraft-launcher/default.nix) | [kryoto-minecraft-launcher](https://github.com/Kryoto-Dev/kryoto-minecraft-launcher), minecraft: Java Edition launcher with Fabric, Quilt, Forge, NeoForge and Modrinth/CurseForge mods |
| [`ladybird`](pkgs/ladybird/default.nix) | [ladybird](https://ladybird.org), deprecated, use ladybird from nixpkgs 26.11 or unstable instead |
| [`light-studio`](pkgs/light-studio/default.nix) | [light-studio](https://tenzen.studio/light/), lightroom alternative for photo library and RAW development |
| [`lightcraft`](pkgs/lightcraft/default.nix) | [lightcraft](https://getartcraft.com/apps/lightcraft), deprecated, use lightcraft from nixpkgs 26.11 or unstable instead |
| [`linearmouse`](pkgs/linearmouse/default.nix) | [linearmouse](https://linearmouse.org/), deprecated, use linearmouse from nixpkgs 26.11 or unstable instead |
| [`luxtorpeda-bin`](pkgs/luxtorpeda-bin/default.nix) | [luxtorpeda-bin](https://github.com/luxtorpeda-dev/luxtorpeda), deprecated, use luxtorpeda-bin from nixpkgs 26.11 or unstable instead |
| [`maclean`](pkgs/maclean/default.nix) | [maclean](https://github.com/Hasan72341/maclean), safe and open-source mac cleaner |
| [`macpacker`](pkgs/macpacker/default.nix) | [macpacker](https://github.com/sarensw/MacPacker), archive creator and extractor for macOS |
| [`macsai`](pkgs/macsai/default.nix) | [MacSai](https://github.com/iliyami/MacSai), open-source Mac cleaner, optimizer, and malware scanner |
| [`macusb`](pkgs/macusb/default.nix) | [macusb](https://macusb.app/), the all-in-one bootable USB creator for Mac |
| [`macxenos`](pkgs/macxenos/default.nix) | [macxenos](https://macxenos.com/), unofficial macOS port of Xenia Canary for Xbox 360 games |
| [`materialcraft`](pkgs/materialcraft/default.nix) | [materialcraft](https://getartcraft.com/apps/materialcraft), node-based material designer |
| [`mcman`](pkgs/mcman/default.nix) | [mcman](https://github.com/deniz-blue/mcman), powerful Minecraft Server Manager CLI |
| [`mcpelauncher-swift`](pkgs/mcpelauncher-swift/default.nix) | [mcpelauncher-swift](https://github.com/hugonote/mcpelauncher-swift), native SwiftUI launcher for Minecraft Bedrock on macOS |
| [`micro`](pkgs/micro/default.nix) | micro |
| [`mocktail`](pkgs/mocktail/default.nix) | [mocktail](https://github.com/komaruworld/mocktail), play Roblox on Linux |
| [`moonplayer`](pkgs/moonplayer/default.nix) | [moonplayer](https://github.com/coslyk/moonplayer), video player that can play online videos from YouTube, Bilibili etc |
| [`motrix`](pkgs/motrix/default.nix) | [motrix](https://motrix.app/), a full-featured download manager |
| [`multipath`](pkgs/multipath/default.nix) | [multipath](https://github.com/uditya-kumar/MultiPath), combine Wi-Fi, Ethernet and phone tethering into one faster connection |
| [`muxy`](pkgs/muxy/default.nix) | [muxy](https://muxy.app/), lightweight and Memory efficient terminal for Mac built with SwiftUI and libghostty |
| [`nexus-launcher`](pkgs/nexus-launcher/default.nix) | [nexus-launcher](https://github.com/domsvoboda/nexus-launcher), open-source Xbox-inspired launcher for Microsoft Store games on Linux |
| [`nightcap`](pkgs/nightcap/default.nix) | [nightcap](https://github.com/CoderDayton/nightcap), roblox on Linux, tuned for desktop play |
| [`nightcap-mac`](pkgs/nightcap-mac/default.nix) | [nightcap-mac](https://github.com/CoderDayton/nightcap-mac), runs Roblox's macOS client on Linux |
| [`nintoolbox`](pkgs/nintoolbox/default.nix) | [nintoolbox](https://github.com/quatric/nintoolbox), toolbox for Nintendo game file formats |
| [`nintoolbox-gui`](pkgs/nintoolbox-gui/default.nix) | [nintoolbox-gui](https://github.com/quatric/nintoolbox), graphical interface for the Nintoolbox command line tools |
| [`noisetorch`](pkgs/noisetorch/default.nix) | [noisetorch](https://github.com/ForkPrince/NoiseTorch), virtual microphone device with noise suppression for PulseAudio (ForkPrince fork) |
| [`noisetorch-next`](pkgs/noisetorch-next/default.nix) | [noisetorch-next](https://github.com/ForkPrince/NoiseTorch), virtual microphone device with noise suppression for PulseAudio (ForkPrince next fork) |
| [`note-block-studio`](pkgs/note-block-studio/default.nix) | [note-block-studio](https://github.com/OpenNBS/NoteBlockStudio), an open-source Minecraft music maker. |
| [`nuvio`](pkgs/nuvio/default.nix) | [nuvio](https://nuvio.tv/), watch your library, anywhere |
| [`oak-editor`](pkgs/oak-editor/default.nix) | [oak-editor](https://github.com/OakVideoEditorCommunity/oak), a free non-linear video editor for Linux, macOS, and Windows |
| [`obs-studio`](pkgs/obs-studio/default.nix) | [obs-studio](https://obsproject.com), free and open source software for video recording and live streaming |
| [`openchamber`](pkgs/openchamber/default.nix) | [openchamber](https://github.com/openchamber/openchamber), agentic development environment based on the OpenCode AI agent |
| [`opendisk`](pkgs/opendisk/default.nix) | [opendisk](https://github.com/137137137/OpenDisk), fast macOS disk-usage analyzer. |
| [`openemu`](pkgs/openemu/default.nix) | [openemu](https://openemu.org/), retro video game emulation |
| [`openemu-meta`](pkgs/openemu-meta/default.nix) | openemu-meta |
| [`openemu-silicon`](pkgs/openemu-silicon/default.nix) | [openemu-silicon](https://github.com/OpenEmu-Silicon/OpenEmu-Silicon), native ARM64 port of OpenEmu for Apple silicon MacBooks |
| [`openmtp`](pkgs/openmtp/default.nix) | [openmtp](https://openmtp.ganeshrvel.com/), advanced Android File Transfer Application |
| [`openrct2`](pkgs/openrct2/default.nix) | [openrct2](https://openrct2.io/), deprecated, use openrct2 from nixpkgs 26.11 or unstable instead |
| [`opensidian`](pkgs/opensidian/default.nix) | [opensidian](https://github.com/jpzk/opensidian), privacy-first, open-source markdown knowledge management app |
| [`opentubex`](pkgs/opentubex/default.nix) | [opentubex](https://opentubex.org), highly customizable, open-source YouTube client with privacy in mind |
| [`orb`](pkgs/orb/default.nix) | [orb](https://orb-tools.com), modern and powerful HTTP client for the command line, with HTTP/1.1, HTTP/2, HTTP/3 and WebSocket support |
| [`orbolay`](pkgs/orbolay/default.nix) | [orbolay](https://github.com/SpikeHD/Orbolay), quick, small, native, multi-platform Discord overlay alternative |
| [`orca`](pkgs/orca/default.nix) | [orca](https://onorca.dev/), the ADE for working with a fleet of parallel agents. |
| [`orca-slicer`](pkgs/orca-slicer/default.nix) | [orca-slicer](https://github.com/SoftFever/OrcaSlicer), g-code generator for 3D printers (Bambu, Prusa, Voron, VzBot, RatRig, Creality, etc.) |
| [`osu-tachyon`](pkgs/osu-tachyon/default.nix) | [osu-tachyon](https://osu.ppy.sh), rhythm is just a *click* away (AppImage version for score submission and multiplayer, and binary distribution for Darwin systems) |
| [`overlayed`](pkgs/overlayed/default.nix) | [overlayed](https://github.com/overlayeddev/overlayed), modern discord voice chat overlay |
| [`parabolic`](pkgs/parabolic/default.nix) | [parabolic](https://github.com/NickvisionApps/Parabolic), graphical frontend for yt-dlp to download video and audio |
| [`passepartout`](pkgs/passepartout/default.nix) | [passepartout](https://passepartoutvpn.app/), openVPN and WireGuard client |
| [`pcsx2`](pkgs/pcsx2/default.nix) | [pcsx2](https://pcsx2.net/), playstation 2 emulator (precompiled binary, repacked from official website) |
| [`pdfcraft`](pkgs/pdfcraft/default.nix) | [pdfcraft](https://getartcraft.com/apps/pdfcraft), deprecated, use pdfcraft from nixpkgs 26.11 or unstable instead |
| [`pearcleaner`](pkgs/pearcleaner/default.nix) | [pearcleaner](https://itsalin.com/appInfo/?id=pearcleaner), a free, source-available and fair-code licensed mac app cleaner |
| [`peazip`](pkgs/peazip/default.nix) | [peazip](https://peazip.github.io), file and archive manager |
| [`peel`](pkgs/peel/default.nix) | [peel](https://peel.tuguidragos.com/), mac uninstaller and cleaner that shows why each file belongs to an app |
| [`photocraft`](pkgs/photocraft/default.nix) | [photocraft](https://getartcraft.com/apps/photocraft), deprecated, use photocraft from nixpkgs 26.11 or unstable instead |
| [`photon-studio`](pkgs/photon-studio/default.nix) | [photon-studio](https://tenzen.studio/photon/), free Photoshop alternative for photo editing |
| [`pixelflasher`](pkgs/pixelflasher/default.nix) | [pixelflasher](https://github.com/badabing2005/PixelFlasher), pixel™ phone flashing GUI utility with features |
| [`playcover`](pkgs/playcover/default.nix) | [playcover](https://playcover.io/), sideload iOS apps and games |
| [`pokemon-fulldex`](pkgs/pokemon-fulldex/default.nix) | [pokemon-fulldex](https://github.com/mamesj/pokemon-fulldex), launcher for Pokémon DS and GBA games in widescreen at 60 fps |
| [`prism`](pkgs/prism/default.nix) | [prism](https://prismdl.site/), fast, free, open-source multi-connection download manager with browser integration and video downloads |
| [`proton-cachyos-arm-bin`](pkgs/proton-cachyos-arm-bin/default.nix) | [proton-cachyos-arm-bin](https://github.com/CachyOS/proton-cachyos), deprecated, use proton-cachyos-bin from nixpkgs 26.11 or unstable instead |
| [`proton-cachyos-v1-bin`](pkgs/proton-cachyos-v1-bin/default.nix) | [proton-cachyos-v1-bin](https://github.com/CachyOS/proton-cachyos), deprecated, use proton-cachyos-bin from nixpkgs 26.11 or unstable instead |
| [`proton-cachyos-v3-bin`](pkgs/proton-cachyos-v3-bin/default.nix) | [proton-cachyos-v3-bin](https://github.com/CachyOS/proton-cachyos), compatibility tool for Steam Play based on Wine and additional components (This is intended for use in the `programs.steam.extraCompatPackages` option only.) |
| [`proton-em-bin`](pkgs/proton-em-bin/default.nix) | [proton-em-bin](https://github.com/Etaash-mathamsetty/Proton), a Development Oriented Compatibility tool for Steam Play based on Wine and additional components (This is intended for use in the `programs.steam.extraCompatPackages` option only.) |
| [`proton-ge-rtsp-bin`](pkgs/proton-ge-rtsp-bin/default.nix) | [proton-ge-rtsp-bin](https://github.com/SpookySkeletons/proton-ge-rtsp), compatibility tool for Steam Play based on Wine and additional components (This is intended for use in the `programs.steam.extraCompatPackages` option only.) |
| [`proton-sarek-bin`](pkgs/proton-sarek-bin/default.nix) | [proton-sarek-bin](https://github.com/pythonlover02/Proton-Sarek), compatibility tool for Steam Play based on Wine and additional components, with a focus on older PCs (This is intended for use in the `programs.steam.extraCompatPackages` option only.) |
| [`punktfunk-client`](pkgs/punktfunk-client/default.nix) | [punktfunk-client](https://docs.punktfunk.unom.io), low-latency desktop and game streaming client |
| [`puremac`](pkgs/puremac/default.nix) | [puremac](https://www.moamenbasel.com/PureMac/), free, open-source macOS cleaner. CleanMyMac alternative with zero telemetry. |
| [`quiver-launcher`](pkgs/quiver-launcher/default.nix) | [quiver-launcher](https://github.com/tgeorgiadis/quiver-launcher), deprecated, use quiver-launcher from nixpkgs 26.11 or unstable instead |
| [`re-lunatic-player`](pkgs/re-lunatic-player/default.nix) | [re-lunatic-player](https://github.com/Prince527Github/Re-Lunatic-Player), music player for Gensokyo Radio |
| [`redream-dev`](pkgs/redream-dev/default.nix) | [redream-dev](https://redream.io), dreamcast emulator |
| [`removemacai`](pkgs/removemacai/default.nix) | [removemacai](https://github.com/omlahore/RemoveMacAI), turn off Apple Intelligence on macOS 27 and remove its models |
| [`retroarch`](pkgs/retroarch/default.nix) | [retroarch](https://libretro.com), multi-platform emulator frontend for libretro cores |
| [`rhythia`](pkgs/rhythia/default.nix) | [rhythia](https://github.com/Rhythia/Client), aim-based rhythm game client, built in Godot 4 |
| [`rhythm-typer`](pkgs/rhythm-typer/default.nix) | [rhythm-typer](https://github.com/andrewli336/RhythmTyper), free browser-based rhythm game that uses your whole keyboard |
| [`roblox`](pkgs/roblox/default.nix) | [roblox](https://www.roblox.com), online multiplayer game platform |
| [`rpcs3`](pkgs/rpcs3/default.nix) | [rpcs3](https://rpcs3.net/), pS3 emulator/debugger |
| [`rustdesk`](pkgs/rustdesk/default.nix) | [rustdesk](https://rustdesk.com), virtual / remote desktop infrastructure for everyone! Open source TeamViewer / Citrix alternative |
| [`screendrop`](pkgs/screendrop/default.nix) | [screendrop](https://github.com/fayazara/screendrop), deprecated, use screendrop from nixpkgs 26.11 or unstable instead |
| [`serein`](pkgs/serein/default.nix) | [serein](https://github.com/ViceVerse-cz/Serein), tiny, performant & 100% native client for Discord made in Rust |
| [`sfw`](pkgs/sfw/default.nix) | [sfw](https://github.com/SocketDev/sfw-free), wraps your package manager, preventing installation of malicious packages. |
| [`shelter`](pkgs/shelter/default.nix) | [shelter](https://shelter.uwu.network/), deprecated; # homepage = |
| [`skykeep`](pkgs/skykeep/default.nix) | [skykeep](https://github.com/YashwanthKamireddi/Skykeep), native iCloud client for Notes, Reminders, Calendar, Contacts, Drive and Photos |
| [`sm64plus`](pkgs/sm64plus/default.nix) | [sm64plus](https://github.com/MorsGames/sm64plus), a standalone fork of the Super Mario 64 PC port with quality of life improvements |
| [`sms-launcher`](pkgs/sms-launcher/default.nix) | [sms-launcher](https://github.com/chasem-dev/sms-launcher), setup, build, update, and play launcher for the Super Mario Sunshine PC port |
| [`sonixd`](pkgs/sonixd/default.nix) | [sonixd](https://github.com/jeffvli/sonixd), full-featured Subsonic/Jellyfin compatible desktop music player |
| [`sonora`](pkgs/sonora/default.nix) | [sonora](https://sonorahq.org/), a native, familiar music streaming client |
| [`soundcraft`](pkgs/soundcraft/default.nix) | [soundcraft](https://getartcraft.com/apps/soundcraft), deprecated, use soundcraft from nixpkgs 26.11 or unstable instead |
| [`spotifast`](pkgs/spotifast/default.nix) | [spotifast](https://spotifast.rocks/), deprecated, use spotifast from nixpkgs 26.11 or unstable instead |
| [`steam`](pkgs/steam/default.nix) | [steam](https://store.steampowered.com/), digital distribution platform |
| [`steamac`](pkgs/steamac/default.nix) | [steamac](https://github.com/fxgl/steamac), valve's official ARM64 SteamOS in a lightweight VM on Apple Silicon |
| [`streamnook`](pkgs/streamnook/default.nix) | [streamnook](https://streamnook.app), a native desktop client for Twitch, Kick and YouTube multi-streaming |
| [`stud`](pkgs/stud/default.nix) | [stud](https://github.com/CatPieLeaf/Stud), an Unofficial Open-Source Roblox Launcher for Linux |
| [`sublime-text`](pkgs/sublime-text/default.nix) | [sublime-text](https://www.sublimetext.com/), sophisticated text editor for code, markup and prose |
| [`supercharge`](pkgs/supercharge/default.nix) | [supercharge](https://sindresorhus.com/supercharge), elevate your Mac experience |
| [`sysbar`](pkgs/sysbar/default.nix) | [sysbar](https://github.com/System64fumo/sysbar), modular status bar for Wayland written in gtkmm4 |
| [`syslock`](pkgs/syslock/default.nix) | [syslock](https://github.com/System64fumo/syslock), simple screen locker for Wayland written in gtkmm4 |
| [`tenacity`](pkgs/tenacity/default.nix) | [tenacity](https://tenacityaudio.org/), deprecated, use tenacity from nixpkgs 26.11 or unstable instead |
| [`texturecraft`](pkgs/texturecraft/default.nix) | [texturecraft](https://getartcraft.com/apps/texturecraft), 3D texture painting workflow |
| [`tiny-rdm`](pkgs/tiny-rdm/default.nix) | [tiny-rdm](https://github.com/tiny-craft/tiny-rdm), modern, colorful, super lightweight Redis GUI client |
| [`tinywiibackupmanager`](pkgs/tinywiibackupmanager/default.nix) | [tinywiibackupmanager](https://github.com/mq1/TinyWiiBackupManager), a tiny game backup and homebrew app manager for the Wii |
| [`transit`](pkgs/transit/default.nix) | [transit](https://github.com/transit-audio/transit), a free, open-source digital audio workstation (DAW) written in Rust |
| [`twintaillauncher`](pkgs/twintaillauncher/default.nix) | [twintaillauncher](https://github.com/TwintailTeam/TwintailLauncher), a multi-platform launcher for your anime games |
| [`vboycolor`](pkgs/vboycolor/default.nix) | [vboycolor](https://github.com/yuk27/VBoyColor), free, open-source Virtual Boy emulator that plays games in color and 3D |
| [`vector-studio`](pkgs/vector-studio/default.nix) | [vector-studio](https://tenzen.studio/vector/), illustrator alternative for vector illustration and design |
| [`vectorcraft`](pkgs/vectorcraft/default.nix) | [vectorcraft](https://getartcraft.com/apps/vectorcraft), deprecated, use vectorcraft from nixpkgs 26.11 or unstable instead |
| [`venture`](pkgs/venture/default.nix) | [venture](https://venture-emu.org/), a Meta Quest emulator for PC VR |
| [`videre`](pkgs/videre/default.nix) | [videre](https://github.com/ForkPrince/Videre), invidious client for watching, listening to and downloading YouTube content (ForkPrince fork) |
| [`vmware-fusion`](pkgs/vmware-fusion/default.nix) | [vmware-fusion](https://www.vmware.com/products/desktop-hypervisor/workstation-and-fusion), create, manage, and run virtual machines |
| [`vorssaint`](pkgs/vorssaint/default.nix) | [vorssaint](https://vorssaint.com), free and open-source macOS menu bar toolkit. |
| [`vscode`](pkgs/vscode/default.nix) | vscode |
| [`waterfox-bin`](pkgs/waterfox-bin/default.nix) | [waterfox](https://www.waterfox.net/), fast and Private Web Browser |
| [`wg-nord`](pkgs/wg-nord/default.nix) | [wg-nord](https://github.com/n-thumann/wg-nord), wireGuard configuration generator for NordVPN |
| [`whisky`](pkgs/whisky/default.nix) | [whisky](https://frankea.github.io/Whisky), wine wrapper built with SwiftUI (frankea fork) |
| [`wiicompiled`](pkgs/wiicompiled/default.nix) | [wiicompiled-setup](https://github.com/patchzyy/Wiicompiled), tool that statically recompiles your own Mario Kart Wii disc into a native PC port |
| [`wiiudownloader`](pkgs/wiiudownloader/default.nix) | [wiiudownloader](https://github.com/Xpl0itU/WiiUDownloader), cross-platform Wii U NUS downloader for Windows, macOS & Linux |
| [`wordcraft`](pkgs/wordcraft/default.nix) | [wordcraft](https://getartcraft.com/apps/wordcraft), deprecated, use wordcraft from nixpkgs 26.11 or unstable instead |
| [`xuan`](pkgs/xuan/default.nix) | [xuan](https://github.com/silverling/xuan), an image editor for Linux, inspired by Compositor and ported from it. |
| [`yaagl`](pkgs/yaagl/default.nix) | [yaagl-gi-cn](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for GI (cn) |
| [`yaagl-hsr`](pkgs/yaagl/default.nix) | [yaagl-hsr-cn](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for HSR (cn) |
| [`yaagl-hsr-os`](pkgs/yaagl/default.nix) | [yaagl-hsr-os](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for HSR (os) |
| [`yaagl-os`](pkgs/yaagl/default.nix) | [yaagl-gi-os](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for GI (os) |
| [`yaagl-pp`](pkgs/yaagl/default.nix) | [yaagl-pp-cn](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for PP (cn) |
| [`yaagl-pp-os`](pkgs/yaagl/default.nix) | [yaagl-pp-os](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for PP (os) |
| [`yaagl-zzz`](pkgs/yaagl/default.nix) | [yaagl-zzz-cn](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for ZZZ (cn) |
| [`yaagl-zzz-os`](pkgs/yaagl/default.nix) | [yaagl-zzz-os](https://github.com/yaagl/yet-another-anime-game-launcher), yet another anime game launcher for ZZZ (os) |
| [`yapfast`](pkgs/yapfast/default.nix) | [yapfast](https://github.com/yapfast/yapfast), native Discord client that stays light on memory |
| [`zapfast`](pkgs/zapfast/default.nix) | [zapfast](https://zapfast.rocks/), deprecated, use zapfast from nixpkgs 26.11 or unstable instead |
| [`zed-editor`](pkgs/zed-editor/default.nix) | zed-editor |
| [`zeiger`](pkgs/zeiger/default.nix) | [zeiger](https://zeigerviewer.com/), fast, free, no-nonsense image viewer |
<!-- PACKAGES:END -->
