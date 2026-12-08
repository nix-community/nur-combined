{
  lib,
  stdenv,
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
  fetchurl,
  makeDesktopItem,
  copyDesktopItems,
  perl,
  tdlib,
  telegram-desktop,
  apiId ? null,
  apiHash ? null,
  nix-update,
  writeShellApplication,
  nix,
  git,
  coreutils,
  mpv,
  libpulseaudio,
  libx11,
  libxcb,
  libxcursor,
  libxext,
  libxfixes,
  libxi,
  libxrandr,
  libxtst,
  libglvnd,
  vulkan-loader,
  fontconfig,
  freetype,
  harfbuzz,
  openssl,
  zlib,
  glib,
  desktop-file-utils,
  shared-mime-info,
  xdg-utils,
  xvfb-run,
  icu,
  python3,
}:

let
  inherit (stdenv.hostPlatform) isLinux;

  tdApi = fetchurl {
    url = "https://raw.githubusercontent.com/tdlib/td/b29c8c09a51ca05c7e74b075be5a275c597a0e32/td/generate/scheme/td_api.tl";
    hash = "sha256-458TYFs9nEj1ZBqK5gFfFFulBv1YhNzk7lnqHiEwi6s=";
  };

  grammars = fetchurl {
    url = "https://raw.githubusercontent.com/FrayxRulez/libprisma/94640c63c20eacdf70e37e23198d9ab53c802ebd/libprisma/grammars.dat";
    hash = "sha256-pJ2CgNqG9c1GIFKwpvX/Vf6PZwhUlekfFRrCGgY49YM=";
  };

  # Reuse nixpkgs's telegram-desktop API credentials by default (strings only,
  # without adding telegram-desktop to the build or runtime closure).
  telegramCmakeFlag =
    name:
    let
      matches = builtins.filter (x: x != null) (
        map (builtins.match "-D${name}(:[A-Z]+)?=(.+)") telegram-desktop.unwrapped.cmakeFlags
      );
    in
    assert lib.assertMsg (matches != [ ]) "unigram: ${name} missing from telegram-desktop cmakeFlags";
    builtins.elemAt (builtins.head matches) 1;

  apiCreds =
    assert lib.assertMsg (
      (apiId == null) == (apiHash == null)
    ) "unigram: apiId and apiHash must either both be set or both be null";
    {
      id = if apiId != null then toString apiId else telegramCmakeFlag "TDESKTOP_API_ID";
      hash = if apiHash != null then apiHash else telegramCmakeFlag "TDESKTOP_API_HASH";
    };

  runtimeTools = [
    (lib.getBin glib)
    desktop-file-utils
    shared-mime-info
    xdg-utils
  ];
in
buildDotnetModule (finalAttrs: {
  pname = "unigram";
  # Unigram 13.3.1 is the source revision this Uno head is ported against.
  version = "13.3.1";

  src = fetchFromGitHub {
    owner = "TelegramMessenger";
    repo = "Unigram";
    tag = "v${finalAttrs.version}";
    hash = "sha256-aDw7XGJwfS9FvNBV/cMac4h3ZydOubwP0sCgoja1RyA=";
  };

  projectFile = "Telegram.Linux/Telegram.Linux.csproj";
  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  nugetDeps = ./deps.json;
  executables = [ "Unigram" ];

  patches = [
    ./port/shared.patch
    ./port/stock-tdjson.patch
    ./port/qr-code-rendering.patch
    ./port/navigation-transitions.patch
    ./port/uno-layout-and-expressions.patch
  ];

  postPatch = ''
    chmod -R u+w .
    cp -a ${./port/Telegram.Linux} Telegram.Linux
    cp -a ${./port/shared}/. .
    chmod -R u+w Telegram Telegram.Linux

    mkdir -p Libraries/tdjson Libraries/libprisma/libprisma
    cp ${tdApi} Libraries/tdjson/td_api.tl
    cp ${grammars} Libraries/libprisma/libprisma/grammars.dat
    cp ${./port/Constants.Secret.cs} Telegram/Constants.Secret.cs

    # Uno on desktop uses Microsoft.UI.* namespaces for XAML/composition/input
    # while keeping Windows.UI.Core and other Windows.UI.Text projection types.
    LC_ALL=C find Telegram -type f \( -name '*.cs' -o -name '*.xaml' \) -print0 \
      | xargs -0 perl -pi -e '
        s/Windows\.UI\.(Xaml|Composition|Colors|Dispatching|Input)/Microsoft.UI.$1/g;
        s/Windows\.UI\.Text\.(FontWeights|ITextCharacterFormat|ITextRange|TextGetOptions|TextRangeUnit|TextSetOptions|UnderlineType)/Microsoft.UI.Text.$1/g;
      '
  '';

  nativeBuildInputs = [
    copyDesktopItems
    perl
  ];

  # libxcursor is dlopen'd by libX11's XCreateFontCursor; without it Xlib falls
  # back to the unscaled legacy X11 bitmap cursor font (including right-pointing
  # XC_arrow instead of the desktop cursor theme).
  runtimeDeps = lib.optionals isLinux [
    mpv
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxext
    libxfixes
    libxi
    libxrandr
    libxtst
    libglvnd
    vulkan-loader
    fontconfig
    freetype
    harfbuzz
    openssl
    zlib
  ];

  makeWrapperArgs = [
    "--set"
    "TDJSON_PATH"
    "${lib.getLib tdlib}/lib/libtdjson${stdenv.hostPlatform.extensions.sharedLibrary}"
    "--set-default"
    "UNIGRAM_API_ID"
    apiCreds.id
    "--set-default"
    "UNIGRAM_API_HASH"
    apiCreds.hash
  ]
  ++ lib.optionals isLinux [
    "--suffix"
    "PATH"
    ":"
    (lib.makeBinPath runtimeTools)
    "--set-default"
    "UNIGRAM_NO_DESKTOP_ENTRY"
    "1"
  ];

  # Disable Uno.Resizetizer's native-runtime staging target after NuGet restore:
  # it tries to copy Skia/HarfBuzz into the read-only Nix store NuGet cache.
  preBuild = ''
    perl -0pi -e 's#</Project>#  <Import Project="${./port/NoResizetizer.targets}" />\n</Project>#' \
      Telegram.Linux/obj/Telegram.Linux.csproj.nuget.g.targets
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "org.unigram.linux";
      exec = "unigram %u";
      icon = "org.unigram.linux";
      desktopName = "Unigram";
      genericName = "Telegram client";
      categories = [
        "Network"
        "InstantMessaging"
        "Chat"
      ];
      mimeTypes = [
        "x-scheme-handler/tg"
        "x-scheme-handler/tonsite"
        "application/x-unigram-theme"
      ];
      startupWMClass = "Unigram";
    })
  ];

  postInstall = ''
    mkdir -p $out/bin
    ln -s Unigram $out/bin/${finalAttrs.pname}
    install -Dm644 Telegram/Assets/Logos/StoreLogo.scale-200.png \
      $out/share/icons/hicolor/96x96/apps/org.unigram.linux.png
    install -Dm644 /dev/stdin $out/share/mime/packages/org.unigram.linux.xml <<'EOF'
    <?xml version="1.0" encoding="UTF-8"?>
    <mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
      <mime-type type="application/x-unigram-theme">
        <comment>Unigram theme</comment>
        <glob pattern="*.unigram-theme"/>
        <sub-class-of type="text/plain"/>
      </mime-type>
    </mime-info>
    EOF
  '';

  doInstallCheck = isLinux;
  nativeInstallCheckInputs = lib.optionals isLinux [
    xvfb-run
    (python3.withPackages (p: [
      p.pillow
      p.zxing-cpp
    ]))
  ];
  installCheckPhase = lib.optionalString isLinux ''
    runHook preInstallCheck

    for font in \
      Uno.Fonts.Fluent/Fonts/uno-fluentui-assets.ttf \
      Uno.Fonts.OpenSans/Fonts/OpenSans.ttf \
      Assets/Fonts/Telegram.ttf; do
      test -f "$out/lib/${finalAttrs.pname}/$font"
    done
    grep -q "${lib.getLib libxcursor}/lib" "$out/bin/Unigram"

    tmp_home=$(mktemp -d)
    trap 'rm -rf "$tmp_home"' EXIT
    log="$tmp_home/startup.log"

    # Exercise QrCode.CreateGeometry through the built assembly, render the
    # resulting Skia paths onto a dark background with the 16px white quiet
    # zone and 48px center logo, and verify finder geometry + zxing decoding.
    cat > "$tmp_home/QrCheck.cs" <<'EOF'
    using System;
    using System.IO;
    using SkiaSharp;
    using Telegram.Controls;

    var token = "tg://login?token=AQHgeRdrov3g3jwHe8T7vwKQCUCEmfKiw9FxPIInbRh22w";
    var geo = QrCode.CreateGeometry(token);

    using var bmp = new SKBitmap(400, 400);
    using (var canvas = new SKCanvas(bmp))
    {
        canvas.Clear(new SKColor(0x19, 0x19, 0x19));
        using var white = new SKPaint { Color = SKColors.White, IsAntialias = true };
        canvas.DrawRoundRect(new SKRoundRect(SKRect.Create(73, 73, 254, 254), 16, 16), white);

        canvas.Save();
        canvas.Translate(89, 89);
        using var black = new SKPaint { Color = SKColors.Black, IsAntialias = true };
        canvas.DrawPath(geo.Position.Path, black);
        canvas.DrawPath(geo.Data.Path, black);
        canvas.Restore();

        using var logo = new SKPaint { Color = new SKColor(0x2A, 0xAB, 0xEE), IsAntialias = true };
        canvas.DrawCircle(200, 200, 24, logo);
    }

    int y = 89 + 21;
    int[] expected = { 6, 6, 18, 6, 6, 6 };
    int x = 89;
    for (int i = 0; i < expected.Length; i++)
    {
        bool wantDark = (i % 2 == 0);
        int run = 0;
        while (x < 400 && (bmp.GetPixel(x, y).Red < 128) == wantDark)
        {
            run++;
            x++;
        }

        if (run != expected[i])
        {
            throw new Exception($"Finder run {i} mismatch: got {run}, expected {expected[i]}");
        }
    }

    using var img = SKImage.FromBitmap(bmp);
    using var data = img.Encode(SKEncodedImageFormat.Png, 100);
    using var fs = File.OpenWrite(args[0]);
    data.SaveTo(fs);
    EOF

    csc=$(find -L "${finalAttrs.dotnet-sdk}/share/dotnet/sdk" -name csc.dll | head -n1)
    ref_dir=$(find -L "${finalAttrs.dotnet-sdk}/share/dotnet/packs/Microsoft.NETCore.App.Ref" -path '*/ref/net10.0' | head -n1)
    test -f "$csc"
    test -d "$ref_dir"

    app_dir="$out/lib/${finalAttrs.pname}"
    refs=()
    for dll in "$ref_dir"/*.dll; do
      refs+=("-r:$dll")
    done
    dotnet "$csc" -nologo -nowarn:CS1701 -target:exe -out:"$tmp_home/QrCheck.dll" \
      "''${refs[@]}" \
      -r:"$app_dir/Unigram.dll" \
      -r:"$app_dir/SkiaSharp.dll" \
      -r:"$app_dir/Uno.UI.dll" \
      -r:"$app_dir/Uno.dll" \
      -r:"$app_dir/Uno.UI.Composition.dll" \
      "$tmp_home/QrCheck.cs"

    LD_LIBRARY_PATH="$app_dir:${lib.getLib icu}/lib" \
      dotnet exec \
        --depsfile "$app_dir/Unigram.deps.json" \
        --runtimeconfig "$app_dir/Unigram.runtimeconfig.json" \
        --additionalprobingpath "$app_dir" \
        "$tmp_home/QrCheck.dll" "$tmp_home/qr.png"

    python3 - "$tmp_home/qr.png" <<'PYEOF'
    import sys, zxingcpp
    from PIL import Image

    img = Image.open(sys.argv[1])
    expected = "tg://login?token=AQHgeRdrov3g3jwHe8T7vwKQCUCEmfKiw9FxPIInbRh22w"
    for binarizer in (zxingcpp.Binarizer.LocalAverage, zxingcpp.Binarizer.GlobalHistogram):
        results = zxingcpp.read_barcodes(img, binarizer=binarizer, try_downscale=False)
        assert len(results) == 1 and results[0].text == expected, f"QR decode failed for {binarizer}: {results}"
    PYEOF

    # Exercise NavigationFrame.Navigate through the built assembly to verify
    # page transitions complete cleanly (outgoing page released and removed,
    # incoming page at Opacity=1 instead of stuck at 0).
    cat > "$tmp_home/NavCheck.cs" <<'EOF'
    using System;
    using System.Reflection;
    using Microsoft.UI.Xaml.Hosting;
    using Telegram.Navigation;
    using Windows.ApplicationModel;

    var dispType = Type.GetType("Uno.UI.Dispatching.NativeDispatcher, Uno.UI.Dispatching");
    dispType.GetField("HasThreadAccessOverride", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)
        .SetValue(null, (Func<bool>)(() => true));

    typeof(Package).GetMethod("SetEntryAssembly", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)
        ?.Invoke(null, new object[] { typeof(BootStrapper).Assembly });

    var bsType = typeof(BootStrapper);
    var bs = (BootStrapper)System.Runtime.CompilerServices.RuntimeHelpers.GetUninitializedObject(bsType.Assembly.GetType("Telegram.App"));
    bsType.GetField("<Current>k__BackingField", BindingFlags.NonPublic | BindingFlags.Static).SetValue(null, bs);

    var frame = new NavigationFrame();
    int releasedCount = 0;
    PageTransition? seenTransition = null;
    frame.Released += (s, e) => releasedCount++;
    frame.TransitionStarting += (s, e) => seenTransition = e.Transition;

    if (!frame.Navigate(typeof(TestPageA)))
    {
        throw new Exception("First NavigationFrame.Navigate returned false");
    }

    var first = frame.Content;
    if (!frame.Navigate(typeof(TestPageB), null, PageTransition.Default))
    {
        throw new Exception("Second NavigationFrame.Navigate returned false");
    }

    var second = frame.Content;
    var secondOpacity = ElementComposition.GetElementVisual(second).Opacity;
    if (frame.Children.Count != 1
        || frame.Children[0] != second
        || releasedCount != 1
        || seenTransition != PageTransition.None
        || secondOpacity != 1f
        || first.IsLeaving
        || !first.IsHitTestVisible)
    {
        throw new Exception($"NavigationFrame transition did not settle: children={frame.Children.Count}, released={releasedCount}, transition={seenTransition}, secondOpacity={secondOpacity}, first.IsLeaving={first.IsLeaving}, first.IsHitTestVisible={first.IsHitTestVisible}");
    }

    if (!frame.Navigate(typeof(TestPageA), null, PageTransition.Forward))
    {
        throw new Exception("Explicit Forward NavigationFrame.Navigate returned false");
    }

    var third = frame.Content;
    var thirdOpacity = ElementComposition.GetElementVisual(third).Opacity;
    if (frame.Children.Count != 1
        || frame.Children[0] != third
        || releasedCount != 2
        || seenTransition != PageTransition.None
        || thirdOpacity != 1f)
    {
        throw new Exception($"Explicit Forward transition did not settle: children={frame.Children.Count}, released={releasedCount}, transition={seenTransition}, thirdOpacity={thirdOpacity}");
    }

    public sealed class TestPageA : NavigationPage { }
    public sealed class TestPageB : NavigationPage { }
    EOF

    dotnet "$csc" -nologo -nowarn:CS1701 -target:exe -out:"$tmp_home/NavCheck.dll" \
      "''${refs[@]}" \
      -r:"$app_dir/Unigram.dll" \
      -r:"$app_dir/Uno.UI.dll" \
      -r:"$app_dir/Uno.dll" \
      -r:"$app_dir/Uno.Foundation.dll" \
      -r:"$app_dir/Uno.UI.Composition.dll" \
      -r:"$app_dir/Uno.UI.Dispatching.dll" \
      "$tmp_home/NavCheck.cs"

    HOME="$tmp_home" XDG_DATA_HOME="$tmp_home/.local/share" XDG_CONFIG_HOME="$tmp_home/.config" \
    LD_LIBRARY_PATH="$app_dir:${lib.getLib icu}/lib" \
      dotnet exec \
        --depsfile "$app_dir/Unigram.deps.json" \
        --runtimeconfig "$app_dir/Unigram.runtimeconfig.json" \
        --additionalprobingpath "$app_dir" \
        "$tmp_home/NavCheck.dll"

    # Exercise MessageBubblePanel with an unmaterialised ElementStub (x:Load="False"
    # ReactionsPanel) and the MasterDetailView / StickyHeader ExpressionAnimations
    # through the built assembly.
    cat > "$tmp_home/LayoutExprCheck.cs" <<'EOF'
    using System;
    using System.Reflection;
    using Microsoft.UI.Xaml;
    using Microsoft.UI.Xaml.Controls;
    using Microsoft.UI.Xaml.Hosting;
    using Telegram.Controls;
    using Telegram.Controls.Messages;
    using Telegram.Navigation;
    using Windows.ApplicationModel;
    using Windows.Foundation;

    var dispType = Type.GetType("Uno.UI.Dispatching.NativeDispatcher, Uno.UI.Dispatching");
    dispType.GetField("HasThreadAccessOverride", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)
        .SetValue(null, (Func<bool>)(() => true));

    typeof(Package).GetMethod("SetEntryAssembly", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)
        ?.Invoke(null, new object[] { typeof(BootStrapper).Assembly });

    // 1. MessageBubblePanel.Measure/Arrange with an ElementStub between Media and Footer.
    var bubblePanel = new MessageBubblePanel();
    var msgText = new MessageTextBlock();
    var msgMedia = new Border { Width = 120, Height = 40 };
    var reactionsStub = new ElementStub();
    var msgFooter = new MessageFooter { Width = 40, Height = 16 };
    Grid.SetRow(msgText, 2);
    Grid.SetRow(msgMedia, 3);
    Grid.SetRow(msgFooter, 4);
    bubblePanel.Children.Add(msgText);
    bubblePanel.Children.Add(msgMedia);
    bubblePanel.Children.Add(reactionsStub);
    bubblePanel.Children.Add(msgFooter);

    bubblePanel.Measure(new Size(300, 300));
    bubblePanel.Arrange(new Rect(0, 0, bubblePanel.DesiredSize.Width, bubblePanel.DesiredSize.Height));
    if (bubblePanel.DesiredSize.Width < 120 || bubblePanel.DesiredSize.Height < 56)
    {
        throw new Exception($"MessageBubblePanel layout unexpected with ElementStub: {bubblePanel.DesiredSize}");
    }

    // 2. MasterDetailView scrolling-host ExpressionAnimations (no `this.Target`, live Visual carrier).
    var mdv = new MasterDetailView();
    var mdvType = typeof(MasterDetailView);
    var bg = new Border { Width = 300, Height = 48 };
    var headerText = new TextBlock { Text = "Appearance" };
    var action = new ContentControl();
    var backBtn = new BackButton();
    ElementCompositionPreview.SetIsTranslationEnabled(action, true);
    ElementCompositionPreview.SetIsTranslationEnabled(backBtn, true);
    const BindingFlags PrivInst = BindingFlags.NonPublic | BindingFlags.Instance;
    mdvType.GetField("DetailHeaderBackground", PrivInst).SetValue(mdv, bg);
    mdvType.GetField("DetailHeaderPresenter", PrivInst).SetValue(mdv, headerText);
    mdvType.GetField("DetailAction", PrivInst).SetValue(mdv, action);
    mdvType.GetField("BackButton", PrivInst).SetValue(mdv, backBtn);

    var setScrollingHost = mdvType.GetMethod("SetScrollingHost", PrivInst, null, new[] { typeof(bool), typeof(double) }, null);
    setScrollingHost.Invoke(mdv, new object[] { true, 0.0 });
    var bgVisual = ElementCompositionPreview.GetElementVisual(bg);
    if (Math.Abs(bgVisual.Opacity) > 0.01f)
    {
        throw new Exception($"Expected DetailHeaderBackground Opacity=0 at offset 0, got {bgVisual.Opacity}");
    }

    setScrollingHost.Invoke(mdv, new object[] { true, 32.0 });
    if (Math.Abs(bgVisual.Opacity - 1f) > 0.01f)
    {
        throw new Exception($"Expected DetailHeaderBackground Opacity=1 at offset 32, got {bgVisual.Opacity}");
    }

    // 3. StickyHeader ExpressionAnimations (no `this.Target`).
    var sticky = new StickyHeader();
    sticky.Follow(new BackButton());
    typeof(StickyHeader).GetField("TextPart", PrivInst).SetValue(sticky, new TextBlock { Text = "Settings" });
    typeof(StickyHeader).GetMethod("UpdateTextCenterPoint", PrivInst).Invoke(sticky, null);
    EOF

    dotnet "$csc" -nologo -nowarn:CS1701 -target:exe -out:"$tmp_home/LayoutExprCheck.dll" \
      "''${refs[@]}" \
      -r:"$app_dir/Unigram.dll" \
      -r:"$app_dir/Uno.UI.dll" \
      -r:"$app_dir/Uno.dll" \
      -r:"$app_dir/Uno.Foundation.dll" \
      -r:"$app_dir/Uno.UI.Composition.dll" \
      -r:"$app_dir/Uno.UI.Dispatching.dll" \
      "$tmp_home/LayoutExprCheck.cs"

    HOME="$tmp_home" XDG_DATA_HOME="$tmp_home/.local/share" XDG_CONFIG_HOME="$tmp_home/.config" \
    LD_LIBRARY_PATH="$app_dir:${lib.getLib icu}/lib" \
      dotnet exec \
        --depsfile "$app_dir/Unigram.deps.json" \
        --runtimeconfig "$app_dir/Unigram.runtimeconfig.json" \
        --additionalprobingpath "$app_dir" \
        "$tmp_home/LayoutExprCheck.dll"

    xvfb-run -a bash -c '
      set -euo pipefail
      HOME="$1" XDG_DATA_HOME="$1/.local/share" XDG_CONFIG_HOME="$1/.config" \
        "$2" >"$3" 2>&1 &
      pid=$!
      for _ in $(seq 1 150); do
        if grep -q "CurrentState changed to Running" "$3" 2>/dev/null; then
          sleep 1
          kill "$pid" 2>/dev/null || true
          wait "$pid" 2>/dev/null || true
          exit 0
        fi
        kill -0 "$pid" 2>/dev/null || { wait "$pid" || true; cat "$3" >&2; exit 1; }
        sleep 0.2
      done
      kill "$pid" 2>/dev/null || true
      cat "$3" >&2
      exit 1
    ' _ "$tmp_home" "$out/bin/${finalAttrs.pname}" "$log"

    if ! grep -q "SingleInstance.cs" "$log" \
      || ! grep -q "Telegram.Views.Authorization.AuthorizationPage" "$log" \
      || grep -qE "setTdlibParameters failed|Unhandled exception|NullReferenceException|Failed to load FontEntry|No such file or directory|Couldn't statically resolve resource|Couldn't get OverlappedPresenterState|WindowContext\.get_Current" "$log"; then
      cat "$log" >&2
      exit 1
    fi

    runHook postInstallCheck
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-unigram";
    runtimeInputs = [
      coreutils
      git
      nix
      nix-update
    ];
    text = ''
      root=$(git rev-parse --show-toplevel)
      cd "$root"
      pkg="$root/by-name/un/unigram/package.nix"
      backup=$(mktemp)
      trap 'rm -f "$backup"' EXIT
      cp "$pkg" "$backup"

      if nix-update --flake --version=stable unigram "$@" \
        && nix build "$root#unigram" --no-link; then
        exit 0
      fi

      echo "unigram update failed to build; restoring previous pin" >&2
      cp "$backup" "$pkg"
      exit 1
    '';
  };

  meta = {
    description = "Uno Platform/Skia desktop port of Unigram for Linux and macOS";
    homepage = "https://github.com/TelegramMessenger/Unigram";
    license = lib.licenses.gpl3Only;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    mainProgram = "unigram";
  };
})
