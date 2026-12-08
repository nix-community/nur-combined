{
  lib,
  callPackage,
  formats,
  vscode-utils,
}: let
  source = callPackage ../../../narra/source.nix {};
  jsonFormat = formats.json {};

  packageJson = jsonFormat.generate "narra-vscode-package.json" {
    name = "narra";
    displayName = "Narra";
    description = "Syntax highlighting and language configuration for Narra";
    publisher = "lxsmnsyc";
    inherit (source) version;
    license = "MIT";
    repository = {
      type = "git";
      url = "https://github.com/lxsmnsyc/narra.git";
    };
    engines.vscode = "^1.80.0";
    categories = ["Programming Languages"];
    contributes = {
      languages = [
        {
          id = "narra";
          aliases = [
            "Narra"
            "narra"
          ];
          extensions = [".nra"];
          configuration = "./language-configuration.json";
        }
      ];
      grammars = [
        {
          language = "narra";
          scopeName = "source.narra";
          path = "./narra.tmLanguage.json";
        }
      ];
    };
  };

  languageConfiguration = jsonFormat.generate "narra-language-configuration.json" {
    comments = {
      lineComment = "//";
      blockComment = [
        "/*"
        "*/"
      ];
    };
    brackets = [
      [
        "{"
        "}"
      ]
      [
        "["
        "]"
      ]
      [
        "("
        ")"
      ]
    ];
    autoClosingPairs = [
      {
        open = "{";
        close = "}";
      }
      {
        open = "[";
        close = "]";
      }
      {
        open = "(";
        close = ")";
      }
      {
        open = "\"";
        close = "\"";
        notIn = [
          "string"
          "comment"
        ];
      }
      {
        open = "'";
        close = "'";
        notIn = [
          "string"
          "comment"
        ];
      }
      {
        open = "`";
        close = "`";
        notIn = [
          "string"
          "comment"
        ];
      }
      {
        open = "/*";
        close = " */";
        notIn = ["string"];
      }
    ];
    surroundingPairs = [
      [
        "{"
        "}"
      ]
      [
        "["
        "]"
      ]
      [
        "("
        ")"
      ]
      [
        "\""
        "\""
      ]
      [
        "'"
        "'"
      ]
      [
        "`"
        "`"
      ]
    ];
    indentationRules = {
      increaseIndentPattern = "^((?!//).)*(\\{[^}\"'`]*|\\([^)\"'`]*|\\[[^\\]\"'`]*)$";
      decreaseIndentPattern = "^((?!.*?/\\*).*\\*/)?\\s*[\\}\\)\\]].*$";
    };
  };
in
  vscode-utils.buildVscodeExtension {
    pname = "lxsmnsyc-narra";
    inherit (source) version;

    dontUnpack = true;

    vscodeExtPublisher = "lxsmnsyc";
    vscodeExtName = "narra";
    vscodeExtUniqueId = "lxsmnsyc.narra";
    preferLocalBuild = true;

    # Unpublished grammar extension built from narra's source tree
    passthru.updateScript = null;

    installPhase = ''
      runHook preInstall

      install -Dm644 ${packageJson} "$out/$installPrefix/package.json"
      install -Dm644 ${languageConfiguration} "$out/$installPrefix/language-configuration.json"
      install -Dm644 ${source.src}/editors/textmate/narra.tmLanguage.json "$out/$installPrefix/narra.tmLanguage.json"
      install -Dm644 ${source.src}/LICENSE "$out/$installPrefix/LICENSE"

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      test -f "$out/$installPrefix/package.json"
      test -f "$out/$installPrefix/language-configuration.json"
      test -f "$out/$installPrefix/narra.tmLanguage.json"
      test -f "$out/$installPrefix/LICENSE"

      runHook postInstallCheck
    '';

    meta = {
      description = "Syntax highlighting and language configuration for Narra";
      homepage = "https://github.com/lxsmnsyc/narra";
      license = lib.licenses.mit;
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
