{ lib, fetchPypi, python3Packages }:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "csv-cleaner-lite";
  version = "0.1.2";
  pyproject = true;

  src = fetchPypi {
    pname = "csv_cleaner_lite";
    inherit (finalAttrs) version;
    hash = "sha256-m9mEc10IKxS1hKIstHQtRVaJpyIT6m1MTzRdJa0dNkQ=";
  };

  build-system = [ python3Packages.setuptools ];

  meta = {
    description = "Clean a CSV file: trim whitespace, drop empty rows/columns, remove exact duplicates (free lite tier, up to 50 data rows)";
    longDescription = ''
      csv-cleaner-lite is the free lite tier of CSV Cleaner Toolkit: it trims
      whitespace, drops empty rows and columns, and removes exact duplicate
      rows, for files with up to 50 data rows. The full version (unlimited
      rows) is available for USD 19 at https://payhip.com/b/QKy7D
    '';
    homepage = "https://bailey3039.github.io/csv-cleaner-toolkit/";
    license = lib.licenses.mit;
    mainProgram = "csv-cleaner-lite";
    platforms = lib.platforms.all;
  };
})
