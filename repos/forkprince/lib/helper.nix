{
  pkgs,
  lib,
}: rec {
  githubUrl = repo: tagPrefix: version: file: "https://github.com/${repo}/releases/download/${tagPrefix}${version}/${file}";

  forgejoUrl = instance: repo: tagPrefix: version: file: "${instance}/${repo}/releases/download/${tagPrefix}${version}/${file}";

  gitlabUrl = instance: repo: tagPrefix: version: file: "${instance}/${repo}/releases/download/${tagPrefix}${version}/${file}";

  sanitizeName = name: let
    allowed = lib.stringToCharacters "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+._?=-";
    decoded = builtins.replaceStrings [" " "%20"] ["-" "-"] name;
    sanitized = lib.concatMapStrings (c:
      if builtins.elem c allowed
      then c
      else "-")
    (lib.stringToCharacters decoded);
  in
    lib.concatStringsSep "-" (builtins.filter (s: builtins.isString s && s != "") (builtins.split "-" sanitized));

  urlEscapes = {
    " " = "%20";
    "\"" = "%22";
    "%" = "%25";
    "<" = "%3C";
    ">" = "%3E";
    "\\" = "%5C";
    "^" = "%5E";
    "`" = "%60";
    "{" = "%7B";
    "|" = "%7C";
    "}" = "%7D";
  };

  sanitizeUrl = url:
    lib.concatMapStrings (
      part:
        if builtins.isList part
        then lib.toUpper (builtins.head part)
        else builtins.replaceStrings (builtins.attrNames urlEscapes) (builtins.attrValues urlEscapes) part
    ) (builtins.split "(%[0-9a-fA-F]{2})" url);

  extractName = url: let
    name = sanitizeName (baseNameOf (builtins.elemAt (lib.splitString "?" url) 0));
  in
    if name == ""
    then "download"
    else name;

  substitute = {
    version,
    repo ? "",
    template,
  }: let
    parts = lib.splitString "." version;
    result = builtins.replaceStrings ["{version}" "{repo}"] [version repo] template;
  in
    builtins.foldl'
    (t: n:
      builtins.replaceStrings ["{version:${toString n}}"] [
        (builtins.concatStringsSep "." (lib.take n parts))
      ]
      t)
    result
    (lib.range 1 (builtins.length parts));

  applySubstitutions = subs: let
    applySubs = t: idx:
      if idx >= builtins.length subs
      then t
      else
        applySubs
        (builtins.replaceStrings ["{${toString idx}}"] [(builtins.elemAt subs idx)] t)
        (idx + 1);
  in
    applySubs;

  read = path: builtins.fromJSON (builtins.readFile path);

  waybackOptions = url:
    lib.optionalAttrs (lib.hasInfix "web.archive.org/web/" url) {
      curlOptsList = ["-A" "Mozilla/5.0 (compatible; nur-packages)"];
    };

  getSingle = ver: let
    sourceType = ver.source.type or "";
    tagPrefix = ver.source.tag_prefix or "";
  in
    # GitHub repository
    if sourceType == "github-repo"
    then let
      parts = lib.splitString "/" ver.source.repo;
    in {
      owner = builtins.elemAt parts 0;
      repo = builtins.elemAt parts 1;
      tag = "${tagPrefix}${ver.version}";
      inherit (ver) hash;
    }
    else let
      rawUrl =
        # GitHub release
        if sourceType == "github-release" && ver.asset ? file
        then
          githubUrl
          ver.source.repo
          tagPrefix
          ver.version
          (substitute {
            inherit (ver) version;
            template = ver.asset.file;
          })
        # Forgejo release
        else if sourceType == "forgejo-release" && ver.asset ? file
        then
          forgejoUrl
          ver.source.instance
          ver.source.repo
          tagPrefix
          ver.version
          (substitute {
            inherit (ver) version;
            template = ver.asset.file;
          })
        # GitLab release
        else if sourceType == "gitlab-release" && ver.asset ? file
        then
          gitlabUrl
          ver.source.instance
          ver.source.repo
          tagPrefix
          ver.version
          (substitute {
            inherit (ver) version;
            template = ver.asset.file;
          })
        # Custom URL
        else
          substitute {
            inherit (ver) version;
            repo = ver.source.repo or "";
            template = ver.asset.url;
          };

      url = sanitizeUrl rawUrl;
    in
      {
        inherit url;
        name = extractName url;
        hash = ver.asset.hash or ver.hash;
      }
      // waybackOptions url;

  getPlatform = platform: ver: let
    settings = lib.getAttr platform ver.platforms;
    version = settings.version or ver.version;
    sourceType = ver.source.type or "";

    rawUrl =
      # Custom URL
      if settings ? url
      then
        substitute {
          inherit version;
          repo = settings.repo or ver.source.repo or "";
          template = settings.url;
        }
      # Forgejo release
      else if sourceType == "forgejo-release"
      then
        forgejoUrl
        (settings.instance or ver.source.instance)
        (settings.repo or ver.source.repo)
        (settings.tag_prefix or ver.source.tag_prefix or "")
        version
        (substitute {
          inherit version;
          template = settings.file;
        })
      # GitLab release
      else if sourceType == "gitlab-release"
      then
        gitlabUrl
        (settings.instance or ver.source.instance)
        (settings.repo or ver.source.repo)
        (settings.tag_prefix or ver.source.tag_prefix or "")
        version
        (substitute {
          inherit version;
          template = settings.file;
        })
      # GitHub release
      else
        githubUrl
        (settings.repo or ver.source.repo)
        (settings.tag_prefix or ver.source.tag_prefix or "")
        version
        (substitute {
          inherit version;
          template = settings.file;
        });

    url = sanitizeUrl rawUrl;
  in
    {
      inherit url;
      name = extractName url;
      inherit (settings) hash;
    }
    // waybackOptions url;

  getVariant = variant: ver: let
    settings = lib.getAttr variant ver.variants;
    sourceType = ver.source.type or "";
    tagPrefix = ver.source.tag_prefix or "";

    baseUrl =
      # GitHub release
      if sourceType == "github-release" && ver.asset ? file
      then
        githubUrl
        ver.source.repo
        tagPrefix
        ver.version
        (substitute {
          inherit (ver) version;
          template = ver.asset.file;
        })
      # Forgejo release
      else if sourceType == "forgejo-release" && ver.asset ? file
      then
        forgejoUrl
        ver.source.instance
        ver.source.repo
        tagPrefix
        ver.version
        (substitute {
          inherit (ver) version;
          template = ver.asset.file;
        })
      # GitLab release
      else if sourceType == "gitlab-release" && ver.asset ? file
      then
        gitlabUrl
        ver.source.instance
        ver.source.repo
        tagPrefix
        ver.version
        (substitute {
          inherit (ver) version;
          template = ver.asset.file;
        })
      # Custom URL
      else
        substitute {
          inherit (ver) version;
          inherit (ver.source) repo;
          template = ver.asset.url;
        };

    url = sanitizeUrl (applySubstitutions settings.substitutions baseUrl 0);
  in
    {
      inherit url;
      name = extractName url;
      inherit (settings) hash;
    }
    // waybackOptions url;

  unpack = ver: ver.asset.unpack or false;

  unpackPlatform = platform: ver:
    (lib.getAttr platform ver.platforms).unpack or ver.asset.unpack or false;

  getVersion = platform: ver:
    if ver ? platforms
    then let
      plat = lib.getAttr platform ver.platforms;
    in
      plat.version or ver.version
    else ver.version;

  mkDarwin = {
    pname,
    version,
    src,
    meta,
    nativeBuildInputs ? [],
    unpackPhase ? null,
    postFixup ? null,
    extraInstall ? "",
  }:
    {
      inherit pname version src;

      sourceRoot = ".";

      dontBuild = true;
      dontFixup = postFixup == null;

      inherit nativeBuildInputs;
    }
    // lib.optionalAttrs (unpackPhase != null) {inherit unpackPhase;}
    // lib.optionalAttrs (postFixup != null) {inherit postFixup;}
    // {
      installPhase = ''
        runHook preInstall
        mkdir -p $out/Applications
        # AppleDouble metadata zips ship a decoy "__MACOSX/<name>.app"
        # directory that find may match before the real bundle. Pick the
        # shallowest remaining candidate so nested helper apps never win.
        app=$(find . -maxdepth 2 -name "*.app" -type d ! -path "*/__MACOSX/*" \
          | awk '{ print length($0) "\t" $0 }' | sort -n | head -n1 | cut -f2-)
        if [ -z "$app" ]; then
          echo "error: no .app bundle found in $PWD" >&2
          exit 1
        fi
        cp -R "$app" $out/Applications/

        ${extraInstall}

        runHook postInstall
      '';

      meta =
        {
          platforms = lib.platforms.darwin;
          sourceProvenance = [lib.sourceTypes.binaryNativeCode];
        }
        // meta;
    };

  extractAppImageDwarfs = {
    pname,
    version,
    src,
    ...
  }:
    pkgs.stdenvNoCC.mkDerivation {
      name = "${pname}-${version}-extracted";
      inherit src;
      dontUnpack = true;
      nativeBuildInputs = [pkgs.dwarfs];

      buildPhase = ''
        runHook preBuild
        mkdir -p contents
        dwarfsextract --skip-devices --skip-specials -i "$src" -o "$PWD/contents"
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        mkdir -p "$out"
        cp -a contents/. "$out/"
        runHook postInstall
      '';
    };

  mkAppImage = {
    pname,
    version,
    src,
    meta ? {},
    desktopName ? pname,
    desktopComment ? meta.description or "",
    desktopId ? pname,
    categories ? [],
    icon ? pname,
    startupWMClass ? null,
    exec ? "${pname} %U",
    terminal ? false,
    extraDesktopItem ? {},
    extraInstallCommands ? "",
    extraBwrapArgs ? [],
    profile ? "",
    passthru ? {},
    extraPkgs ? [],
    multiArch ? false,
    extractor ? pkgs.appimageTools.extract,
  }: let
    contents = extractor {inherit pname version src;};

    # TODO: Drop once 26.11 is more widely available.
    wrapSrc =
      if builtins.hasAttr "contents" (lib.functionArgs pkgs.appimageTools.wrapAppImage)
      then src
      else contents;

    desktopItem = pkgs.makeDesktopItem ({
        name = desktopId;
        inherit desktopName exec terminal categories icon;
        comment = desktopComment;
      }
      // lib.optionalAttrs (startupWMClass != null) {inherit startupWMClass;}
      // extraDesktopItem);
  in
    pkgs.appimageTools.wrapAppImage {
      inherit pname version meta extraBwrapArgs profile contents multiArch;

      src = wrapSrc;

      passthru = {inherit src;} // passthru;

      extraPkgs = _: extraPkgs;

      extraInstallCommands =
        ''
          install -Dm444 ${desktopItem}/share/applications/*.desktop $out/share/applications/${desktopId}.desktop

          for iconsDir in ${contents}/usr/share/icons ${contents}/share/icons; do
            if [ -d "$iconsDir" ]; then
              cp -r "$iconsDir" $out/share/
              chmod -R u+w $out/share/icons
            fi
          done

          installIcon() {
            iconSrc=$1
            [ -f "$iconSrc" ] || return 0

            case "$iconSrc" in
              *.svg) iconExt=svg ;;
              *.png) iconExt=png ;;
              *)
                if [ "$(od -An -tx1 -N8 "$iconSrc" | tr -d ' \n')" = "89504e470d0a1a0a" ]; then
                  iconExt=png
                elif grep -aq "<svg" "$iconSrc"; then
                  iconExt=svg
                else
                  return 0
                fi
                ;;
            esac

            case "$iconExt" in
              svg) iconSubdir=scalable ;;
              png) iconSubdir=512x512 ;;
            esac

            if [ -z "$(find $out/share/icons -path "*/apps/${icon}.*" -print -quit 2>/dev/null)" ]; then
              install -Dm444 "$iconSrc" "$out/share/icons/hicolor/$iconSubdir/apps/${icon}.$iconExt"
            fi
          }

          installIcon "$(readlink -f ${contents}/.DirIcon 2>/dev/null || true)"
          installIcon "$(find ${contents} -maxdepth 1 -xtype f \( -name "*.png" -o -name "*.svg" \) -print -quit)"
        ''
        + extraInstallCommands;
    };
}
