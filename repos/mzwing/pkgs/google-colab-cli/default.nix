{
  lib,
  fetchurl,
  installShellFiles,
  openssh,
  python3Packages,
  source,
}: let
  pins = builtins.fromJSON (builtins.readFile ./pins.json);

  jupyter-mimetypes = python3Packages.buildPythonPackage {
    pname = "jupyter-mimetypes";
    inherit (pins.jupyterMimetypes) version;
    format = "wheel";
    src = fetchurl {
      inherit (pins.jupyterMimetypes) url hash;
    };
    dependencies = with python3Packages; [
      pyarrow
      typing-extensions
    ];
    pythonImportsCheck = ["jupyter_mimetypes"];
  };

  jupyter-kernel-client = python3Packages.buildPythonPackage {
    pname = "jupyter-kernel-client";
    inherit (pins.jupyterKernelClient) version;
    format = "wheel";
    src = fetchurl {
      inherit (pins.jupyterKernelClient) url hash;
    };
    dependencies =
      [jupyter-mimetypes]
      ++ (with python3Packages; [
        jupyter-client
        jupyter-core
        requests
        traitlets
        typing-extensions
        websocket-client
      ]);
    pythonImportsCheck = ["jupyter_kernel_client"];
  };
in
  python3Packages.buildPythonApplication {
    pname = "google-colab-cli";
    inherit (source) version src;
    pyproject = true;
    preferLocalBuild = true;

    # hatch-vcs cannot read tags from an unpacked archive
    env.SETUPTOOLS_SCM_PRETEND_VERSION = source.version;

    build-system = with python3Packages; [
      hatchling
      hatch-vcs
    ];

    nativeBuildInputs = [installShellFiles];

    dependencies =
      [jupyter-kernel-client]
      ++ (with python3Packages; [
        click
        filelock
        google-auth
        google-auth-oauthlib
        html2text
        keyring
        nbformat
        packaging
        prompt-toolkit
        pydantic
        pygments
        requests
        rich
        typer
        typing-extensions
        websocket-client
      ])
      ++ python3Packages.requests.optional-dependencies.socks;

    postPatch = ''
      substituteInPlace src/colab_cli/state.py \
        --replace-fail 'enable_update_check: bool = True' 'enable_update_check: bool = False'
    '';

    makeWrapperArgs = [
      "--suffix"
      "PATH"
      ":"
      (lib.makeBinPath [openssh])
    ];

    postInstall = ''
      HOME=$(mktemp -d)
      installShellCompletion --cmd colab \
        --bash <(_COLAB_COMPLETE=source_bash $out/bin/colab) \
        --zsh <(_COLAB_COMPLETE=source_zsh $out/bin/colab) \
        --fish <(_COLAB_COMPLETE=source_fish $out/bin/colab)

      install -Dm644 LICENSE README.md -t $out/share/doc/google-colab-cli
    '';

    doCheck = false;
    pythonImportsCheck = ["colab_cli.cli"];
    postInstallCheck = ''
      HOME=$(mktemp -d)
      $out/bin/colab version | grep -qF '${source.version}'
      $out/bin/colab --help >/dev/null
      $out/bin/colab skill | grep -qF 'name: colab-operator'

      test -f $out/share/bash-completion/completions/colab.bash
      test -f $out/share/zsh/site-functions/_colab
      test -f $out/share/fish/vendor_completions.d/colab.fish
      test -f $out/share/doc/google-colab-cli/LICENSE
      test -f $out/share/doc/google-colab-cli/README.md
    '';

    meta = {
      description = "Command-line interface for Google Colab";
      homepage = "https://github.com/googlecolab/google-colab-cli";
      changelog = "https://github.com/googlecolab/google-colab-cli/blob/v${source.version}/CHANGELOG.md";
      license = lib.licenses.asl20;
      mainProgram = "colab";
      maintainers = [
        {
          name = "mzwing";
        }
      ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
