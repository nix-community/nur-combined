{
  lib,
  fetchFromGitHub,
  nix-update-script,
  ocamlPackages,
  installAgentSkills,
  python3,
}:

ocamlPackages.buildDunePackage {
  pname = "wax-wasm";
  version = "0-unstable-2026-12-10";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "ocsigen";
    repo = "wax";
    rev = "f69639327b5a4b257e34d15db9253e8cbf9f4271";
    hash = "sha256-H+e1iIR1b2sbjeuSH0R5rhe3g+B6GwwylnwTupAWf7Q=";
  };

  # The tree holds two opam packages: the tool and the libraries it uses.
  # Building only the former leaves its wax_conversion library out of the build.
  dunePackages = [
    "wax"
    "wax-lib"
  ];

  # menhir runs the .mly rules; cmdliner generates the installed shell
  # completions and man page.
  nativeBuildInputs = [
    installAgentSkills
    python3
  ]
  ++ (with ocamlPackages; [
    menhir
    cmdliner
  ]);

  buildInputs = with ocamlPackages; [
    menhirLib
    # The vendored stele generator links against menhirSdk.
    menhirSdk
    sedlex
    cmdliner
    re
    yojson
    lsp
    jsonrpc
    dune-build-info
  ];

  doCheck = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };

  meta = {
    description = "Compiler toolchain for Wax, a Rust-like syntax for WebAssembly";
    homepage = "https://github.com/ocsigen/wax";
    license = lib.licenses.asl20;
    mainProgram = "wax";
    maintainers = with lib.maintainers; [ nagy ];
    platforms = lib.platforms.unix;
  };
}
