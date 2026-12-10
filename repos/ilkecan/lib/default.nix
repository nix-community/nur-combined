{
  lib',
  lib,
  ...
}:

let
  inherit (lib')
    INFINITY
    importTree
    mkAbsolutePath
    storePathName
    ;

  inherit (lib)
    assertMsg
    attrNames
    bitXor
    concatMapStrings
    concatStringsSep
    convertHash
    filterAttrs
    fixedWidthString
    foldl'
    fromHexString
    functionArgs
    genList
    hasSuffix
    hashString
    id
    intersectAttrs
    isFunction
    isPath
    isString
    isType
    length
    listToAttrs
    mapAttrs'
    mapAttrsToListRecursive
    nameValuePair
    pathExists
    readDir
    stringLength
    substring
    toHexString
    ;
in
{

  INFINITY = 1.0e308 * 2;

  _internal = import ./_internal.nix;

  callExpression =
    pkgs: fn:
    let
      f = if isFunction fn then fn else import fn;
      fargs = functionArgs f;
      args = intersectAttrs fargs pkgs;
    in
    f args;

  callFlake =
    {
      inputs,
      outPath,
      sourceInfo,
    }:
    let
      outputs = (import (outPath + "/flake.nix")).outputs (inputs // { inherit self; });
      self =
        outputs
        // sourceInfo
        // {
          inherit
            inputs
            outPath
            outputs
            sourceInfo
            ;
          _type = "flake";
        };
    in
    self;

  callPackage' = pkgs: fn: pkgs.callPackage fn { };

  flakeInputStorePath =
    let
      # Nix reduces a SHA-256 digest to the 160-bit hash used in store paths by
      # XOR-folding the final 12 bytes into the first 12 bytes.
      truncateSha256To160 =
        hash:
        assert stringLength hash == 64;
        concatMapStrings (
          index:
          # `toHexString` drops leading zeroes, so restore each 32-bit word
          fixedWidthString 8 "0" (
            toHexString (
              bitXor (fromHexString (substring (index * 8) 8 hash)) (
                if index < 3 then fromHexString (substring ((index + 5) * 8) 8 hash) else 0
              )
            )
          )
        ) (genList (x: x) 5);
      # Pure evaluation cannot obtain the configured store directory.
      storeDir = "/nix/store";
    in
    { narHash, ... }:
    let
      narHashHex = convertHash {
        hash = narHash;
        toHashFormat = "base16";
      };

      fingerprint = "source:sha256:${narHashHex}:${storeDir}:source";

      # `convertHash` needs an algorithm to infer the hash length. SHA-1 is
      # used only because it is also 160 bits.
      storeHash = convertHash {
        hash = truncateSha256To160 (hashString "sha256" fingerprint);
        hashAlgo = "sha1";
        toHashFormat = "nix32";
      };
    in
    "${storeDir}/${storeHash}-source";

  flattenAttrs =
    sep: attrs:
    listToAttrs (
      mapAttrsToListRecursive (path: value: nameValuePair (concatStringsSep sep path) value) attrs
    );

  importTree =
    {
      root,

      depth ? INFINITY,
      entryFilter ? (_: _: true),
      # NOTE: Prefer `importApply` over bare `import` when a module expression
      # is required. If there is no extra arguments to be passed, file path
      # (`importFn = id`) is also preferable to `import`.
      # https://noogle.dev/f/lib/modules/importApply
      importFn ? import,
      normalizeNameFn ? id,
    }:
    let
      importFile = path: importFn (mkAbsolutePath root path);
      importDir =
        path:
        let
          entries = filterAttrs entryFilter (readDir path);
          result = mapAttrs' (
            name: type:
            let
              name' = normalizeNameFn name;
              value =
                if type == "directory" then
                  importTree {
                    root = mkAbsolutePath root name;
                    depth = depth - 1;
                    inherit entryFilter importFn normalizeNameFn;
                  }
                else
                  importFile name;
            in
            nameValuePair name' value
          ) entries;
        in
        assert assertMsg (
          length (attrNames entries) == length (attrNames result)
        ) "importTree: normalized names collide in ${toString path}";
        result;
    in
    if depth <= 0 then importFile root else importDir root;

  importsFromDirectory =
    dir:
    let
      isImportable =
        name: type:
        if type == "directory" then
          pathExists (dir + "/${name}/default.nix")
        else
          hasSuffix ".nix" name && name != "default.nix";
    in
    map (name: dir + "/${name}") (attrNames (filterAttrs isImportable (readDir dir)));

  isFlake = isType "flake";

  isPatchedFlakeInput = x: storePathName x.outPath != "source";

  mkAbsolutePath =
    root: path:
    if isPath path then
      path
    else
      let
        path' = toString path;
        firstChar = substring 0 1 path';
      in
      if firstChar == "/" then path' else root + "/${path'}";

  mkNixosUtils = nixpkgs: import ./nixos-utils.nix { inherit lib nixpkgs; };

  resolveFlakeLockNodeName =
    lock:
    let
      resolveNodeName =
        inputSpec:
        if isString inputSpec then
          inputSpec
        else
          foldl' (
            nodeName: inputName: resolveNodeName lock.nodes.${nodeName}.inputs.${inputName}
          ) lock.root inputSpec;
    in
    resolveNodeName;

  nurPackage =
    pkgs: name: pkgs.nur.repos.ilkecan.${name} or (import ../packages.nix { inherit pkgs; }).${name};

  storePathName = path: substring 33 (-1) (baseNameOf path);

  writeNushellScript =
    pkgs:
    let
      shell = "${pkgs.nushell}/${pkgs.nushell.shellPath}";
    in
    name: text:
    pkgs.writeTextFile {
      inherit name;
      executable = true;

      text = ''
        #!${shell}
        ${text}
      '';

      checkPhase = ''
        target=$target ${shell} --no-config-file --no-std-lib --commands 'if not (nu-check --debug $env.target) { exit 1 }'
      '';
    };
}
