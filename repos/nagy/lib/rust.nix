{
  pkgs,
  lib ? pkgs.lib,
}:

rec {
  # The crates.io git index.  Pinned here: the tarball is 319 MiB and unpacks
  # to 6.4 GiB, so bump the rev rarely.
  cargoCratesIoRegistryGit = pkgs.fetchFromGitHub {
    owner = "rust-lang";
    repo = "crates.io-index";
    # updated 2026-12-22
    rev = "61585831ca030a7399a4f35f885a4535c0169c5c";
    hash = "sha256-Pgo3xSyy64N+6hjc4SPopntIjWSgqKywwCRhb4JLnnY=";
  };

  cargoConfigWithLocalRegistry = pkgs.linkFarm "cargo-home" {
    "config.toml" = pkgs.writers.writeTOML "config.toml" {
      source.crates-io = {
        replace-with = "local-copy";
      };
      source.local-copy = {
        local-registry = pkgs.linkFarm "crates.io-index" {
          index = cargoCratesIoRegistryGit;
        };
      };
    };
  };

  mkCargoLock =
    { file }:
    pkgs.runCommandLocal "Cargo.lock"
      {
        nativeBuildInputs = [ pkgs.cargo ];
        env = {
          CARGO_HOME = cargoConfigWithLocalRegistry;
          FILE = file;
        };
      }
      ''
        mkdir src
        ln -s -- "$FILE" Cargo.toml
        touch src/main.rs
        cargo generate-lockfile
        cp -- Cargo.lock $out
      '';

  mkCargoDoc =
    {
      name,
      version ? "*",
      extraNativeBuildInputs ? [ ],
    }:

    pkgs.stdenv.mkDerivation (finalAttrs: {
      name = "cargo-doc-${name}";

      src = pkgs.emptyDirectory;

      nativeBuildInputs = [
        pkgs.rustPlatform.cargoSetupHook
        pkgs.rustc
        pkgs.cargo
        pkgs.pkg-config # used by a lot of native library bindings
      ]
      ++ extraNativeBuildInputs;

      env = {
        CARGO_NET_OFFLINE = "1";
        __CARGO_TOML = pkgs.writers.writeTOML "Cargo.toml" {
          package = {
            name = "nix-build";
            version = "0.0.1";
            edition = "2024";
          };
          dependencies.${name} = {
            inherit version;
          };
        };
      };

      buildPhase = ''
        runHook preBuild

        ln -s -- $__CARGO_TOML Cargo.toml
        mkdir src
        touch src/main.rs
        cargo doc --package "${name}"

        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall

        mv target/doc $out

        runHook postInstall
      '';

      cargoDeps = pkgs.rustPlatform.importCargoLock {
        lockFile = mkCargoLock { file = "${finalAttrs.env.__CARGO_TOML}"; };
      };

      postPatch = ''
        ln -s $cargoDeps/Cargo.lock
      '';

      preferLocalBuild = true;
      allowSubstitutes = false;
    });

  mkRustScriptCargoToml =
    { file }:
    pkgs.runCommandLocal "Cargo.toml"
      {
        nativeBuildInputs = [
          pkgs.rustc
          pkgs.cargo
          pkgs.rust-script
          pkgs.writableTmpDirAsHomeHook
        ];
      }
      ''
        cp -- "${file}" script.rs
        rust-script --pkg-path . -p script.rs
        sed -i -e 's,/build/script.rs,${file},' Cargo.toml
        cp -- Cargo.toml $out
      '';

  mkRustScript =
    {
      file,
      withCompletions ? true,
    }:
    let
      name = lib.removeSuffix ".rs" (lib.baseNameOf file);
      scriptFile = "${name}.rs";

      # Program pinning, declared next to the constant it affects:
      #
      #   // NIX-RUST-PROGRAM: BWRAP bubblewrap bwrap
      #   const BWRAP: &str = "bwrap";
      #
      # The line names a `const ...: &str` and the nixpkgs attribute of the
      # program, then optionally the binary. Any other line carrying the marker
      # is an error, because a line the scan misses ships a bare program name.
      annotationMarker = "NIX-RUST-PROGRAM";
      annotationPattern = "[[:space:]]*//+[[:space:]]*NIX-RUST-PROGRAM:[[:space:]]+(.*)";

      sourceText = builtins.readFile file;

      programAnnotations =
        if lib.length (lib.splitString annotationMarker sourceText) < 2 then
          [ ]
        else
          lib.concatLists (
            lib.imap0 (
              index: line:
              let
                where = "${scriptFile}:${toString (index + 1)}";
                rest = builtins.match annotationPattern line;
                fields =
                  if rest == null then
                    [ ]
                  else
                    lib.filter (field: field != "") (
                      lib.splitString " " (builtins.replaceStrings [ "\t" ] [ " " ] (lib.trim (lib.head rest)))
                    );
                count = lib.length fields;
              in
              if rest == null then
                if builtins.match ".*${annotationMarker}.*" line != null then
                  throw "${where}: an annotation must read exactly `// NIX-RUST-PROGRAM: <const> <nixpkgs attribute> [<binary>]', got `${lib.trim line}'"
                else
                  [ ]
              else if count != 2 && count != 3 then
                throw "${where}: expected a constant name, a nixpkgs attribute and optionally a binary after `NIX-RUST-PROGRAM:', got `${lib.trim line}'"
              else if builtins.match "[A-Za-z_][A-Za-z0-9_]*" (lib.elemAt fields 0) == null then
                throw "${where}: expected a Rust constant name after `NIX-RUST-PROGRAM:', got `${lib.elemAt fields 0}'"
              else
                [
                  {
                    inherit where;
                    symbol = lib.elemAt fields 0;
                    package = lib.elemAt fields 1;
                    binary = if count == 3 then lib.elemAt fields 2 else null;
                  }
                ]
            ) (lib.splitString "\n" sourceText)
          );

      programPackage =
        {
          where,
          symbol,
          package,
          ...
        }:
        if pkgs ? ${package} then
          pkgs.${package}
        else
          throw "${where}: `NIX-RUST-PROGRAM: ${symbol}' names `${package}', which is not an attribute of pkgs";

      programPatch =
        {
          where,
          symbol,
          package,
          binary,
        }:
        let
          pkg = programPackage { inherit where symbol package; };

          exe =
            if binary != null then
              lib.getExe' pkg binary
            else if (pkg.meta.mainProgram or null) != null then
              lib.getExe pkg
            else
              throw "${where}: `${package}' declares no meta.mainProgram; name the binary as the third field of `NIX-RUST-PROGRAM: ${symbol}'";

          declaration = builtins.match ".*(const[[:space:]]+${lib.escapeRegex symbol}[[:space:]]*:[[:space:]]*&str[[:space:]]*=[[:space:]]*)\"([^\"]*)\"([[:space:]]*;).*" sourceText;
        in
        if declaration == null then
          throw "${where}: `NIX-RUST-PROGRAM: ${symbol}' needs a single-line `const ${symbol}: &str = \"...\";' whose default is a plain string literal"
        else
          let
            prefix = lib.elemAt declaration 0;
            literal = lib.elemAt declaration 1;
            suffix = lib.elemAt declaration 2;
          in
          if
            literal == ""
            || lib.hasInfix "\\" literal
            || lib.hasInfix "\n" prefix
            || lib.hasInfix "\n" literal
            || lib.hasInfix "\n" suffix
          then
            throw "${where}: `NIX-RUST-PROGRAM: ${symbol}' needs a single-line `const ${symbol}: &str = \"...\";' whose default is a plain string literal"
          else
            ''
              if [ ! -x ${lib.escapeShellArg exe} ]; then
                # No backticks: the shell would read them as command substitution.
                echo "${where}: ${exe} is not an executable; check the binary field of the NIX-RUST-PROGRAM annotation for ${symbol}" >&2
                exit 1
              fi
              substituteInPlace ${lib.escapeShellArg scriptFile} \
                --replace-fail ${lib.escapeShellArg "${prefix}\"${literal}\"${suffix}"} \
                ${lib.escapeShellArg "${prefix}\"${exe}\"${suffix}"}
            '';

      cargoDir =
        pkgs.runCommandLocal "rust-script-${name}"
          {
            nativeBuildInputs = [
              pkgs.rustc
              pkgs.cargo
              pkgs.rust-script
            ];
            env = {
              CARGO_HOME = cargoConfigWithLocalRegistry;
            };
          }
          ''
            mkdir -p "$out"
            cp -- "${file}" "$out/${scriptFile}"
            cd "$out"
            rust-script -p --pkg-path . "${scriptFile}"
            sed -i Cargo.toml \
              -e 's,^name = .*,name = "${name}",' \
              -e 's,^path = .*,path = "${scriptFile}",'
            cargo generate-lockfile
          '';
    in
    pkgs.rustPlatform.buildRustPackage {
      inherit name;
      src = cargoDir;
      cargoLock = {
        lockFile = "${cargoDir}/Cargo.lock";
      };
      nativeBuildInputs = [ pkgs.installShellFiles ];
      postPatch = lib.concatMapStrings programPatch programAnnotations;
      postInstall = lib.optionalString withCompletions ''
        installShellCompletion --cmd ${name} \
          --bash <($out/bin/${name} completions bash) \
          --zsh <($out/bin/${name} completions zsh)
      '';
      doCheck = false;
      meta = {
        description = "${name} (rust-script)";
        mainProgram = name;
      };
    };

  mkCratesIoSqlite =
    let
      buildSql = pkgs.writeText "build-crates-db.sql" ''
        PRAGMA journal_mode = OFF;
        PRAGMA synchronous = OFF;
        PRAGMA cache_size = -128000;

        --------------------------------------------------------------------
        -- Phase 1: Raw staging tables (all TEXT, for .import compatibility)
        --------------------------------------------------------------------

        CREATE TEMP TABLE raw_crates (
            created_at      TEXT,
            description     TEXT,
            documentation   TEXT,
            homepage        TEXT,
            id              TEXT,
            name            TEXT,
            repository      TEXT,
            trustpub_only   TEXT,
            updated_at      TEXT
        );
        CREATE TEMP TABLE raw_versions (
            id      TEXT,
            num     TEXT,
            license TEXT
        );
        CREATE TEMP TABLE raw_dv (
            crate_id    TEXT,
            version_id  TEXT
        );
        CREATE TEMP TABLE raw_deps (
            crate_id    TEXT,
            features    TEXT,
            id          TEXT,
            kind        TEXT,
            optional    TEXT,
            req         TEXT,
            target      TEXT,
            version_id  TEXT
        );
        CREATE TEMP TABLE raw_cd (
            crate_id    TEXT,
            downloads   TEXT
        );
        CREATE TEMP TABLE raw_categories (
            category    TEXT,
            description TEXT,
            id          TEXT,
            slug        TEXT
        );
        CREATE TEMP TABLE raw_keywords (
            id      TEXT,
            keyword TEXT
        );
        CREATE TEMP TABLE raw_cc (
            category_id TEXT,
            crate_id    TEXT
        );
        CREATE TEMP TABLE raw_ck (
            crate_id    TEXT,
            keyword_id  TEXT
        );

        --------------------------------------------------------------------
        -- Phase 2: Import CSVs via native sqlite3 .import (streaming C, fast)
        --------------------------------------------------------------------

        .import --csv --skip 1 csvs/crates.csv             raw_crates
        .import --csv --skip 1 csvs/versions.csv            raw_versions
        .import --csv --skip 1 csvs/default_versions.csv    raw_dv
        .import --csv --skip 1 csvs/dependencies.csv        raw_deps
        .import --csv --skip 1 csvs/crate_downloads.csv     raw_cd
        .import --csv --skip 1 csvs/categories.csv          raw_categories
        .import --csv --skip 1 csvs/keywords.csv            raw_keywords
        .import --csv --skip 1 csvs/crates_categories.csv   raw_cc
        .import --csv --skip 1 csvs/crates_keywords.csv     raw_ck

        --------------------------------------------------------------------
        -- Phase 3: Final STRICT tables
        --------------------------------------------------------------------

        CREATE TABLE crates (
            name            TEXT PRIMARY KEY,
            display_name    TEXT NOT NULL,
            description     TEXT,
            documentation   TEXT,
            homepage        TEXT,
            repository      TEXT,
            created_at      TEXT,
            updated_at      TEXT,
            latest_version  TEXT,
            license         TEXT,
            downloads       INTEGER NOT NULL DEFAULT 0,
            trustpub_only   INTEGER NOT NULL DEFAULT 0
        ) STRICT, WITHOUT ROWID;

        CREATE TABLE categories (
            id          INTEGER PRIMARY KEY,
            category    TEXT NOT NULL,
            slug        TEXT NOT NULL,
            description TEXT
        ) STRICT;

        CREATE TABLE keywords (
            id      INTEGER PRIMARY KEY,
            keyword TEXT NOT NULL
        ) STRICT;

        CREATE TABLE crate_categories (
            crate_name  TEXT NOT NULL,
            category_id INTEGER NOT NULL,
            PRIMARY KEY (crate_name, category_id)
        ) STRICT;

        CREATE TABLE crate_keywords (
            crate_name TEXT NOT NULL,
            keyword_id INTEGER NOT NULL,
            PRIMARY KEY (crate_name, keyword_id)
        ) STRICT;

        CREATE TABLE dependencies (
            id          INTEGER PRIMARY KEY,
            crate_name  TEXT NOT NULL,
            dep_name    TEXT NOT NULL,
            req         TEXT NOT NULL,
            kind        TEXT NOT NULL DEFAULT 'normal',
            optional    INTEGER NOT NULL DEFAULT 0,
            features    TEXT,
            target      TEXT
        ) STRICT;

        --------------------------------------------------------------------
        -- Phase 4: Build integer-keyed lookup maps
        --------------------------------------------------------------------

        CREATE TEMP TABLE crate_id_map (
            crate_id INTEGER PRIMARY KEY,
            name     TEXT NOT NULL
        ) STRICT;
        INSERT INTO crate_id_map (crate_id, name)
        SELECT CAST(rc.id AS INTEGER),
               lower(replace(rc.name, '-', '_'))
        FROM raw_crates rc
        WHERE rc.name IS NOT NULL AND rc.name != ''';

        -- Only default versions (so we can filter dependencies later)
        CREATE TEMP TABLE dv_lookup (
            version_id INTEGER PRIMARY KEY,
            crate_id   INTEGER NOT NULL
        ) STRICT;
        INSERT INTO dv_lookup (version_id, crate_id)
        SELECT CAST(rdv.version_id AS INTEGER),
               CAST(rdv.crate_id AS INTEGER)
        FROM raw_dv rdv;

        --------------------------------------------------------------------
        -- Phase 5: Populate final tables
        --------------------------------------------------------------------

        INSERT INTO crates (name, display_name, description, documentation,
                            homepage, repository, created_at, updated_at,
                            latest_version, license, downloads, trustpub_only)
        SELECT
            lower(replace(rc.name, '-', '_')),
            rc.name,
            NULLIF(rc.description, '''),
            NULLIF(rc.documentation, '''),
            NULLIF(rc.homepage, '''),
            NULLIF(rc.repository, '''),
            rc.created_at,
            rc.updated_at,
            rv.num,
            rv.license,
            COALESCE(CAST(rcd.downloads AS INTEGER), 0),
            CASE rc.trustpub_only WHEN 't' THEN 1 ELSE 0 END
        FROM raw_crates rc
        LEFT JOIN raw_dv rdv ON rc.id = rdv.crate_id
        LEFT JOIN raw_versions rv ON rdv.version_id = rv.id
        LEFT JOIN raw_cd rcd ON rc.id = rcd.crate_id
        WHERE rc.name IS NOT NULL AND rc.name != ''';

        INSERT INTO categories (id, category, slug, description)
        SELECT CAST(id AS INTEGER), category, slug,
               NULLIF(description, ''')
        FROM raw_categories;

        INSERT INTO keywords (id, keyword)
        SELECT CAST(id AS INTEGER), keyword
        FROM raw_keywords;

        INSERT INTO crate_categories (crate_name, category_id)
        SELECT cim.name, CAST(raw_cc.category_id AS INTEGER)
        FROM raw_cc
        JOIN crate_id_map cim ON CAST(raw_cc.crate_id AS INTEGER) = cim.crate_id;

        INSERT INTO crate_keywords (crate_name, keyword_id)
        SELECT cim.name, CAST(raw_ck.keyword_id AS INTEGER)
        FROM raw_ck
        JOIN crate_id_map cim ON CAST(raw_ck.crate_id AS INTEGER) = cim.crate_id;

        INSERT INTO dependencies (crate_name, dep_name, req, kind,
                                  optional, features, target)
        SELECT
            own.name,
            COALESCE(dep.name, rd.crate_id),
            rd.req,
            CASE rd.kind
                WHEN '0' THEN 'normal'
                WHEN '1' THEN 'build'
                WHEN '2' THEN 'dev'
                ELSE rd.kind
            END,
            CASE rd.optional WHEN 't' THEN 1 ELSE 0 END,
            NULLIF(TRIM(rd.features, '{}'), '''),
            NULLIF(rd.target, ''')
        FROM raw_deps rd
        JOIN dv_lookup dvl ON CAST(rd.version_id AS INTEGER) = dvl.version_id
        JOIN crate_id_map own ON dvl.crate_id = own.crate_id
        LEFT JOIN crate_id_map dep ON CAST(rd.crate_id AS INTEGER) = dep.crate_id;

        ---------------------------------------------------------------
        -- Phase 6: Indexes
        ---------------------------------------------------------------

        CREATE INDEX idx_deps_crate ON dependencies(crate_name);
        CREATE INDEX idx_deps_dep   ON dependencies(dep_name);
        CREATE INDEX idx_cc_cat     ON crate_categories(category_id);
        CREATE INDEX idx_ck_keyword ON crate_keywords(keyword_id);

        ---------------------------------------------------------------
        -- Phase 7: Compact
        ---------------------------------------------------------------

        VACUUM;
      '';
    in
    {
      /*
        This should point to a local copy of https://static.crates.io/db-dump.tar.gz .
        e.g.
        `toString /path/to/static.crates.io/db-dump.tar.gz`
      */
      file,
    }:
    pkgs.runCommandLocal "crates-io.db"
      {
        nativeBuildInputs = [
          pkgs.sqlite
          pkgs.csvkit
        ];
      }
      ''
        mkdir csvs

        tar -xOf "${file}" --wildcards '*/data/crates.csv' \
          | csvcut --maxfieldsize $((5*1024*1024)) \
              -c created_at,description,documentation,homepage,id,name,repository,trustpub_only,updated_at \
          > csvs/crates.csv

        tar -xOf "${file}" --wildcards '*/data/versions.csv' \
          | csvcut --maxfieldsize $((5*1024*1024)) \
              -c id,num,license \
          > csvs/versions.csv

        tar -xOf "${file}" --wildcards '*/data/default_versions.csv' \
          | csvcut -c crate_id,version_id \
          > csvs/default_versions.csv

        tar -xOf "${file}" --wildcards '*/data/dependencies.csv' \
          | csvcut -c crate_id,features,id,kind,optional,req,target,version_id \
          > csvs/dependencies.csv

        tar -xOf "${file}" --wildcards '*/data/crate_downloads.csv' \
          > csvs/crate_downloads.csv

        tar -xOf "${file}" --wildcards '*/data/categories.csv' \
          | csvcut -c category,description,id,slug \
          > csvs/categories.csv

        tar -xOf "${file}" --wildcards '*/data/keywords.csv' \
          | csvcut -c id,keyword \
          > csvs/keywords.csv

        tar -xOf "${file}" --wildcards '*/data/crates_categories.csv' \
          > csvs/crates_categories.csv

        tar -xOf "${file}" --wildcards '*/data/crates_keywords.csv' \
          > csvs/crates_keywords.csv

        sqlite3 $out < ${buildSql}
      '';

  importRust = {
    check = lib.hasSuffix ".rs";
    __functor =
      _self: file:
      let
        tomlString = lib.pipe file [
          (it: mkRustScriptCargoToml { file = it; })
          lib.readFile
          lib.unsafeDiscardStringContext
        ];
        selfTOML = lib.fromTOML tomlString;
      in
      selfTOML
      //
        # To repair the string context.
        {
          bin = [
            {
              name = selfTOML.package.name;
              path = "${file}";
            }
          ];
        };
  };

}
