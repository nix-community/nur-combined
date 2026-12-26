{
  lib,
  fetchpatch,
  fetchPypi,
  mupdf,
  python3Packages,
}:

let
  # Fix mupdfwrap under libclang 22+: parse.py cannot find struct members
  # anymore (Type.get_declaration() returns forward declarations, and
  # anonymous struct/union fields are nested under a "(unnamed ...)" cursor).
  # Raphaël Mélotte's upstream fix for these issues, taken from Debian's
  # mupdf package (Origin: https://bugs.ghostscript.com/show_bug.cgi?id=709448).
  mupdf' = mupdf.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (fetchpatch {
        name = "fix-ftbfs-with-libclang-22.patch";
        url = "https://salsa.debian.org/debian/mupdf/-/raw/fc99618b812d983f2ca7b4718798c98f77567604/debian/patches/0023-fix-ftbfs-with-llvm23.diff";
        hash = "sha256-sfWf+eBbJgaQBxv8AlulaMR6EOqVO4SNCx+odUTVT84=";
      })
    ];
  });

  pymupdf' =
    (python3Packages.pymupdf.override {
      mupdf = mupdf';
    }).overrideAttrs
      (old: {
        disabledTests = (old.disabledTests or [ ]) ++ [
          # Machine-dependent RSS-ratio checks: test_2791 fell to 0.278 (below
          # its 0.990 lower bound) and test_4090 jumped to 1.16 here. nixpkgs
          # skips test_4090 for the same reason on Darwin.
          "test_4090"
          "test_2791"
        ];
      });
in
python3Packages.buildPythonApplication rec {
  pname = "pdf2pptx";
  version = "1.0.5";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-DNYNF/4LDgZlcPCRVl7afMhxY97rN5mOw3H4NnZlmos=";
  };

  build-system = [ python3Packages.setuptools ];

  nativeBuildInputs = [ python3Packages.pythonRelaxDepsHook ];
  pythonRelaxDeps = [ "pymupdf" ];

  dependencies = with python3Packages; [
    click
    pymupdf'
    python-pptx
    tqdm
  ];

  pythonImportsCheck = [ "pdf2pptx" ];

  meta = {
    description = "Utility to convert a PDF slideshow to PowerPoint PPTX (patched pymupdf)";
    homepage = "https://github.com/kevinmcguinness/pdf2pptx";
    license = lib.licenses.mit;
    maintainers = [ ];
    mainProgram = "pdf2pptx";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
