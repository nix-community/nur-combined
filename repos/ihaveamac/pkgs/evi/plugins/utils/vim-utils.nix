# tests available at pkgs/test/vim
{
  lib,
  stdenv,
  evi,
  eviPlugins,
  neovim-unwrapped,
  buildEnv,
  symlinkJoin,
  writeText,
  runCommand,
  makeWrapper,
  python3,
  callPackage,
  makeSetupHook,
  linkFarm,
  config,
}:

/*
  USAGE EXAMPLE
  =============

  Install Vim like this eg using nixos option environment.systemPackages which will provide
  vim-with-plugins in PATH:

    vim-full.customize {
      name = "vim-with-plugins"; # optional

      # add custom .evirc lines like this:
      evircConfig.customRC = ''
        set hidden
      '';

      # store your plugins in Vim packages
      evircConfig.packages.myVimPackage = with pkgs.eviPlugins; {
        # loaded on launch
        start = [ youcompleteme fugitive ];
        # manually loadable by calling `:packadd $plugin-name`
        opt = [ phpCompletion elm-vim ];
        # To automatically load a plugin when opening a filetype, add evirc lines like:
        # autocmd FileType php :packadd phpCompletion
      };
    };

  WHAT IS A VIM PLUGIN?
  =====================
  Typical plugin files:

    plugin/P1.vim
    autoload/P1.vim
    ftplugin/xyz.vim
    doc/plugin-documentation.txt (traditional documentation)
    README(.md) (nowadays thanks to github)

  Vim offers the :h rtp setting which works for most plugins. Thus adding
  this to your .evirc should make most plugins work:

    set rtp+=~/.nix-profile/share/vim-plugins/youcompleteme
    " or for p in ["youcompleteme"] | exec 'set rtp+=~/.nix-profile/share/vim-plugins/'.p | endfor

  Learn about about plugin Vim plugin mm managers at
  http://vim-wiki.mawercer.de/wiki/topic/vim%20plugin%20managment.html.

  The documentation can be accessed by Vim's :help command if it was tagged.
  See vimHelpTags sample code below.

  CONTRIBUTING AND CUSTOMIZING
  ============================
  The example file pkgs/applications/editors/vim/plugins/default.nix provides
  both:
  * manually maintained plugins
  * plugins created by VAM's nix#ExportPluginsForNix implementation

  I highly recommend to lookup vim plugin attribute names at the [vim-pi] project
   which is a database containing all plugins from
  vim.org and quite a lot of found at github and similar sources. vim-pi's documented purpose
  is to associate vim.org script ids to human readable names so that dependencies
  can be describe easily.

  How to find a name?
    * http://vam.mawercer.de/ or VAM's
    * grep vim-pi
    * use VAM's completion or :AddonsInfo command

  It might happen than a plugin is not known by vim-pi yet. We encourage you to
  contribute to vim-pi so that plugins can be updated automatically.

  CREATING DERIVATIONS AUTOMATICALLY BY PLUGIN NAME
  ==================================================
  Most convenient is to use a ~/.vim-scripts file putting a plugin name into each line
  as documented by [VAM]'s README.md
  It is the same format you pass to evircConfig.vam.pluginDictionaries from the
  usage example above.

  Then create a temp vim file and insert:

    let opts = {}
    let opts.path_to_nixpkgs = '/etc/nixos/nixpkgs'
    let opts.cache_file = '/tmp/export-vim-plugin-for-nix-cache-file'
    let opts.plugin_dictionaries = map(readfile("vim-plugins"), 'eval(v:val)')
    " add more files
    " let opts.plugin_dictionaries += map(.. other file )
    call nix#ExportPluginsForNix(opts)

  Then ":source %" it.

  nix#ExportPluginsForNix is provided by ./vim2nix

  A buffer will open containing the plugin derivation lines as well list
  fitting the evircConfig.vam.pluginDictionaries option.

  Thus the most simple usage would be:

    vim_with_plugins =
      let vim = vim-full;
          inherit (vimUtil.override {inherit vim}) rtpPath addRtp buildVimPlugin vimHelpTags;
          eviPlugins = [
            # the derivation list from the buffer created by nix#ExportPluginsForNix
            # don't set which will default to pkgs.eviPlugins
          ];
      in vim.customize {
        name = "vim-with-plugins";

        evircConfig.customRC = '' .. '';

        evircConfig.vam.knownPlugins = eviPlugins;
        evircConfig.vam.pluginDictionaries = [
            # the plugin list form ~/.vim-scripts turned into nix format added to
            # the buffer created by the nix#ExportPluginsForNix
        ];
      }

  vim_with_plugins can be installed like any other application within Nix.

  [VAM]    https://github.com/MarcWeber/vim-addon-manager
  [vim-pi] https://bitbucket.org/vimcommunity/vim-pi
*/

let
  inherit lib;

  # make sure a plugin is a derivation and its dependencies are derivations. If
  # plugin already is a derivation, this is a no-op. If it is a string, it is
  # looked up in knownPlugins.
  pluginToDrv =
    knownPlugins: plugin:
    let
      drv =
        if builtins.isString plugin then
          # make sure `pname` is set to that we are able to convert the derivation
          # back to a string.
          (knownPlugins.${plugin} // { pname = plugin; })
        else
          plugin;
    in
    # make sure all the dependencies of the plugin are also derivations
    drv // { dependencies = map (pluginToDrv knownPlugins) (drv.dependencies or [ ]); };

  # transitive closure of plugin dependencies (plugin needs to be a derivation)
  transitiveClosure =
    plugin:
    [ plugin ]
    ++ (lib.unique (builtins.concatLists (map transitiveClosure plugin.dependencies or [ ])));

  findDependenciesRecursively = plugins: lib.concatMap transitiveClosure plugins;

  vamDictToNames =
    x: if builtins.isString x then [ x ] else (lib.optional (x ? name) x.name) ++ (x.names or [ ]);

  rtpPath = ".";

  eviFarm =
    prefix: name: drvs:
    let
      mkEntryFromDrv = drv: {
        name = "${prefix}/${lib.getName drv}";
        path = drv;
      };
    in
    linkFarm name (map mkEntryFromDrv drvs);

  /*
    Generates a packpath folder as expected by vim
      Example:
      packDir (myVimPackage.{ start = [ eviPlugins.vim-fugitive ]; opt = [] })
      => "/nix/store/xxxxx-pack-dir"
  */
  packDir =
    packages:
    let
      packageLinks =
        packageName:
        {
          start ? [ ],
          opt ? [ ],
        }:
        let
          # `nativeImpl` expects packages to be derivations, not strings (as
          # opposed to older implementations that have to maintain backwards
          # compatibility). Therefore we don't need to deal with "knownPlugins"
          # and can simply pass `null`.
          depsOfOptionalPlugins = lib.subtractLists opt (findDependenciesRecursively opt);
          startWithDeps = findDependenciesRecursively start;
          allPluginsAndGrammars = lib.unique (startWithDeps ++ depsOfOptionalPlugins);

          allPython3Dependencies =
            ps: lib.flatten (map (plugin: (plugin.python3Dependencies or (_: [ ])) ps) allPlugins);
          python3Env = python3.withPackages allPython3Dependencies;

          partitionGrammars = lib.partition (
            p: p.isTreesitterGrammar or false || p.isTreesitterQuery or false
          );
          allPluginsAndGrammarsPartitioned = partitionGrammars allPluginsAndGrammars;
          allPlugins = allPluginsAndGrammarsPartitioned.wrong;
          allGrammars = allPluginsAndGrammarsPartitioned.right;
          allGrammarsSymlinked = symlinkJoin {
            name = "nvim-treesitter-grammars";
            paths = allGrammars;
          };

          allAndOptPluginNames = map (plugin: plugin.pname or null) (allPlugins ++ opt);

          packdirStart = eviFarm "pack/${packageName}/start" "packdir-start" (
            if allGrammars != [ ] then allPlugins ++ [ allGrammarsSymlinked ] else allPlugins
          );
          packdirOpt = eviFarm "pack/${packageName}/opt" "packdir-opt" opt;
          # Assemble all python3 dependencies into a single `site-packages` to avoid doing recursive dependency collection
          # for each plugin.
          # This directory is only for python import search path, and will not slow down the startup time.
          # see :help python3-directory for more details
          python3link = runCommand "vim-python3-deps" { } ''
            mkdir -p $out/pack/${packageName}/start/__python3_dependencies
            ln -s ${python3Env}/${python3Env.sitePackages} $out/pack/${packageName}/start/__python3_dependencies/python3
          '';
        in

        assert
          (
            builtins.elem "nvim-treesitter" allAndOptPluginNames
            && builtins.elem "nvim-treesitter-legacy" allAndOptPluginNames
          )
          -> throw "You cannot include two different versions of nvim-treesitter, perhaps you included a legacy plugin together with a new one?";

        [
          packdirStart
          packdirOpt
        ]
        ++ lib.optional (allPython3Dependencies python3.pkgs != [ ]) python3link;
    in
    buildEnv {
      name = "vim-pack-dir";
      paths = (lib.flatten (lib.mapAttrsToList packageLinks packages));
    };

  nativeImpl = packages: ''
    set packpath^=${packDir packages}
    set runtimepath^=${packDir packages}
  '';

  /*
    Generates a evirc string

    packages is an attrset with {name: { start = [ vim derivations ]; opt = [ vim derivations ]; }
    Example:
      evircContent {

        packages = { home-manager = { start = [eviPlugins.vim-fugitive]; opt = [];};
        beforePlugins = '';
        customRC = ''let mapleader = " "'';

      };
  */
  evircContent =
    {
      packages ? null,
      vam ? null, # deprecated
      pathogen ? null, # deprecated
      plug ? null,
      beforePlugins ? ''
        " configuration generated by NIX
        set nocompatible
      '',
      customRC ? null,
    }:

    let
      # vim-plug is an extremely popular vim plugin manager.
      plugImpl = ''
        source ${eviPlugins.vim-plug}/plug.vim
        silent! call plug#begin('/dev/null')

      ''
      + (lib.concatMapStringsSep "\n" (pkg: "Plug '${pkg}'") plug.plugins)
      + ''

        call plug#end()
      '';

      # vim-addon-manager = VAM (deprecated)
      vamImpl =
        let
          knownPlugins = vam.knownPlugins or eviPlugins;

          # plugins specified by the user
          specifiedPlugins = map (pluginToDrv knownPlugins) (
            lib.concatMap vamDictToNames vam.pluginDictionaries
          );
          # plugins with dependencies
          plugins = findDependenciesRecursively specifiedPlugins;
          vamPackages.vam = {
            start = plugins;
          };
        in
        nativeImpl vamPackages;

      entries = [
        beforePlugins
      ]
      ++ lib.optional (vam != null) (
        lib.warn "'vam' attribute is deprecated. Use 'packages' instead in your vim configuration" vamImpl
      )
      ++ lib.optional (packages != null && packages != [ ]) (nativeImpl packages)
      ++ lib.optional (pathogen != null) (
        throw "pathogen is now unsupported, replace `pathogen = {}` with `packages.home = { start = []; }`"
      )
      ++ lib.optional (plug != null) plugImpl
      ++ [ customRC ];

    in
    lib.concatStringsSep "\n" (lib.filter (x: x != null && x != "") entries);

  evircFile = settings: writeText "evirc" (evircContent settings);

in

rec {
  inherit evircFile;
  inherit evircContent;
  inherit packDir;

  makeCustomizable =
    let
      mkEvircFile = evircFile; # avoid conflict with argument name
    in
    evi:
    evi
    // {
      # Returns a customized vim that uses the specified evirc configuration.
      customize =
        {
          # The name of the derivation.
          name ? "evi",
          # A shell word used to specify the names of the customized executables.
          # The shell variable $exe can be used to refer to the wrapped executable's name.
          # Examples: "my-$exe", "$exe-with-plugins", "\${exe/vim/v1m}"
          executableName ?
            if lib.hasInfix "evi" name then
              lib.replaceStrings [ "evi" ] [ "$exe" ] name
            else
              "\${exe/evi/${lib.escapeShellArg name}}",
          # A custom evirc configuration, treated as an argument to evircContent (see the documentation in this file).
          evircConfig ? null,
          # A custom evirc file.
          evircFile ? null,
          # A custom gevirc file.
          gevircFile ? null,
          # If set to true, return the *vim wrappers only.
          # If set to false, overlay the wrappers on top of the original vim derivation.
          # This ensures that things like man pages and .desktop files are available.
          standalone ? name != "evi" && wrapManual != true,

          # deprecated arguments (TODO: remove eventually)
          wrapManual ? null,
          wrapGui ? null,
          eviExecutableName ? null,
          geviExecutableName ? null,
        }:
        lib.warnIf (wrapManual != null)
          ''
            evi.customize: wrapManual is deprecated: the manual is now included by default if `name == "evi"`.
            ${
              if wrapManual == true && name != "evi" then
                "Set `standalone = false` to include the manual."
              else
                lib.optionalString (
                  wrapManual == false && name == "evi"
                ) "Set `standalone = true` to get the *evi wrappers only."
            }''
          lib.warnIf
          (wrapGui != null)
          "evi.customize: wrapGui is deprecated: gevi is now automatically included if present"
          lib.throwIfNot
          (eviExecutableName == null && geviExecutableName == null)
          "evi.customize: (g)eviExecutableName is deprecated: use executableName instead (see source code for examples)"
          (
            let
              evirc =
                if evircFile != null then
                  evircFile
                else if evircConfig != null then
                  mkEvircFile evircConfig
                else
                  throw "at least one of evircConfig and evircFile must be specified";
              bin = runCommand "${name}-bin" { nativeBuildInputs = [ makeWrapper ]; } ''
                evirc=${lib.escapeShellArg evirc}
                gevirc=${lib.optionalString (gevircFile != null) (lib.escapeShellArg gevircFile)}

                mkdir -p "$out/bin"
                for exe in ${
                  if standalone then "{,g,r,rg,e}evi {,g}evidiff vi" else "{,g,r,rg,e}{evi,view} {,g}evidiff ex vi"
                }; do
                  if [[ -e ${evi}/bin/$exe ]]; then
                    dest="$out/bin/${executableName}"
                    if [[ -e $dest ]]; then
                      echo "ambiguous executableName: ''${dest##*/} already exists"
                      continue
                    fi
                    makeWrapper ${evi}/bin/"$exe" "$dest" \
                      --add-flags "-u ''${evirc@Q} ''${gevirc:+-U ''${gevirc@Q}}"
                  fi
                done
              '';
            in
            if standalone then
              bin
            else
              buildEnv {
                inherit name;
                paths = [
                  (lib.lowPrio evi)
                  bin
                ];
              }
          );

      override = f: makeCustomizable (evi.override f);
      overrideAttrs = f: makeCustomizable (evi.overrideAttrs f);
    };

  eviGenDocHook = callPackage (
    { evi }:
    makeSetupHook {
      name = "evi-gen-doc-hook";
      propagatedBuildInputs = [ evi ];
      substitutions = {
        eviBinary = "${evi}/bin/evi";
        inherit rtpPath;
      };
      meta.license = lib.licenses.mit;
    } ../hooks/evi-gen-doc-hook.sh
  ) { };

  eviCommandCheckHook = callPackage (
    { neoevi-unwrapped }:
    makeSetupHook {
      name = "evi-command-check-hook";
      propagatedBuildInputs = [ neoevi-unwrapped ];
      substitutions = {
        eviBinary = "${neoevi-unwrapped}/bin/nevi";
        inherit rtpPath;
      };
      meta.license = lib.licenses.mit;
    } ../hooks/evi-command-check-hook.sh
  ) { };

  neovimRequireCheckHook = callPackage (
    { neovim-unwrapped }:
    makeSetupHook {
      name = "neovim-require-check-hook";
      propagatedBuildInputs = [ neovim-unwrapped ];
      substitutions = {
        nvimBinary = "${neovim-unwrapped}/bin/nvim";
        inherit rtpPath;
      };
      meta.license = lib.licenses.mit;
    } ../hooks/neovim-require-check-hook.sh
  ) { };

  inherit
    (import ./build-vim-plugin.nix {
      inherit
        lib
        stdenv
        rtpPath
        toVimPlugin
        ;
    })
    buildVimPlugin
    ;

  buildVimPluginFrom2Nix = lib.warn "buildVimPluginFrom2Nix is deprecated: use buildVimPlugin instead" buildVimPlugin;

  # used to figure out which python dependencies etc. neovim needs
  requiredPlugins =
    {
      packages ? { },
      plug ? null,
      ...
    }:
    let
      nativePluginsConfigs = lib.attrsets.attrValues packages;
      nonNativePlugins = (lib.optionals (plug != null) plug.plugins);
      nativePlugins = lib.concatMap requiredPluginsForPackage nativePluginsConfigs;
    in
    nativePlugins ++ nonNativePlugins;

  # figures out which python dependencies etc. is needed for one vim package
  requiredPluginsForPackage =
    {
      start ? [ ],
      opt ? [ ],
    }:
    start ++ opt;

  toVimPlugin =
    drv:
    let
      drv-name = drv.name or "${drv.pname}-${drv.version}";
      lua = neovim-unwrapped.lua;
    in
    drv.overrideAttrs (
      finalAttrs: oldAttrs:
      let
        getRequiredLuaModules = attrs: attrs.requiredLuaModules or attrs.passthru.requiredLuaModules or [ ];
        modules = getRequiredLuaModules finalAttrs;
        luaEnv = lua.withPackages (_: modules);
      in
      {
        name = "vimplugin-${drv-name}";
        # dont move the "doc" folder since vim expects it
        forceShare = [
          "man"
          "info"
        ];

        nativeBuildInputs =
          oldAttrs.nativeBuildInputs or [ ]
          ++ lib.optionals (stdenv.buildPlatform.canExecute stdenv.hostPlatform) [
            eviGenDocHook
          ];

        doCheck = oldAttrs.doCheck or true;

        nativeCheckInputs =
          oldAttrs.nativeCheckInputs or [ ]
          ++ lib.optionals (stdenv.buildPlatform.canExecute stdenv.hostPlatform) [
            eviCommandCheckHook
            # many neovim plugins keep using buildVimPlugin
            neovimRequireCheckHook
          ];

        nvimRequireCheckLuaPath = lib.optionalString (modules != [ ]) (lua.pkgs.getLuaPath luaEnv);
        nvimRequireCheckLuaCPath = lib.optionalString (modules != [ ]) (lua.pkgs.getLuaCPath luaEnv);

        passthru = (oldAttrs.passthru or { }) // {
          vimPlugin = true;
        };
      }
    );
}
