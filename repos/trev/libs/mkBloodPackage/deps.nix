# The dependencies pinned in package.lock, laid out like blood's package cache
# (BLOOD_PKG_CACHE), so it doesn't fetch them.
#
# package.lock has a content hash for every dependency, but of blood's own
# format, which nix can't check. It also pins them to a git commit, which
# builtins.fetchGit can fetch in pure evaluation. Only that commit is fetched
# (`shallow`), not the whole repository. blood checks the content hashes when it
# copies the dependencies to the project.
#
# The cache also has a receipt for everything `blood pkg fetch` verified, named
# after a hash of what it's for. A build fails without them:
#
# - .git-*, that a tree is from a repository, commit and path
# - .tag-*, that a tag is on a commit
# - .ws-*, that a package is at a path in its repository's workspace
#
# The first is what fetchGit does. The others are taken from the lock, which
# `blood pkg lock` only writes after verifying them.
{
  b3sum,
  lib,
  runCommandLocal,
}:

{
  pname,
  lock,
}:
let
  # package.lock is written by blood in a canonical format, with a line for every
  # field. Strings with escapes aren't matched
  parseDep =
    text:
    let
      lines = lib.splitString "\n" text;
      fields = lib.listToAttrs (
        lib.concatMap (
          line:
          let
            field = builtins.match "[[:space:]]*([a-z_]+): \"([^\"\\$]*)\"" line;
          in
          lib.optional (field != null) (lib.nameValuePair (lib.elemAt field 0) (lib.elemAt field 1))
        ) lines
      );
      name = fields.name or "a dependency";
      need =
        field:
        fields.${field}
          or (throw "mkBloodPackage: ${name} has no ${field} in package.lock, regenerate it with `blood pkg lock`");
    in
    rec {
      inherit name;
      url = need "url";
      # `rev` is only written when it isn't the commit
      commit = fields.commit or (need "rev");
      rev = fields.rev or commit;
      hash = need "hash";
      ref = fields.ref or "";
      path = fields.path or "";
      dependsOn =
        dep:
        lib.any (
          line: builtins.match "[[:space:]]*deps: \\[.*\"${lib.escapeRegex dep.name}\".*" line != null
        ) lines;
    };

  deps = map parseDep (
    lib.tail (
      lib.splitString "LockedDep {" (builtins.unsafeDiscardStringContext (builtins.readFile lock))
    )
  );

  fetchDep =
    dep:
    let
      source = builtins.fetchGit {
        inherit (dep) url;
        rev = dep.commit;
        shallow = true;
        # blood hashes every file
        exportIgnore = false;
      };
    in
    assert lib.assertMsg (lib.hasPrefix "https://" dep.url)
      "mkBloodPackage: only https dependencies are supported, ${dep.name} is from ${dep.url}";
    if dep.path == "" then source else "${source}/${dep.path}";

  receipt =
    kind: domain: strings: contents:
    "receipt ${
      lib.escapeShellArgs (
        [
          kind
          "blood.pkg.${domain}"
          contents
        ]
        ++ strings
      )
    }\n";

  installDep =
    dep:
    ''
      cp -r ${lib.escapeShellArg (fetchDep dep)} $out/${lib.removePrefix "blake3:" dep.hash}
    ''
    +
      lib.concatMapStrings
        (
          rev:
          receipt "git" "git.v3" [
            dep.url
            rev
            dep.path
            dep.hash
          ] ""
        )
        (
          lib.unique [
            dep.rev
            dep.commit
          ]
        )
    + lib.optionalString (lib.hasPrefix "refs/tags/" dep.ref) (
      receipt "tag" "tag.v1" [
        dep.url
        dep.ref
        dep.commit
      ] ""
    )
    # packages from the same workspace depend on each other by name
    +
      lib.optionalString
        (
          dep.path != ""
          && lib.any (
            parent: parent.url == dep.url && parent.commit == dep.commit && parent.dependsOn dep
          ) deps
        )
        (
          receipt "ws" "ws-member.v2" [
            dep.url
            dep.commit
            dep.name
          ] dep.path
        );
in
runCommandLocal "${pname}-blood-deps"
  {
    nativeBuildInputs = [ b3sum ];
  }
  ''
    # a length as a LEB128 varint
    varint() {
      local n=$1
      while [ "$n" -ge 128 ]; do
        printf "\\x$(printf %x $((n & 127 | 128)))"
        n=$((n >> 7))
      done
      printf "\\x$(printf %x "$n")"
    }

    # writes .<kind>-<id>, with the id and the contents. The id is a hash of the
    # strings, each after its length, like blood's bind.Pack
    receipt() {
      local kind=$1 domain=$2 contents=$3 id string
      shift 3
      id=$(
        {
          varint $#
          for string in "$@"; do
            varint "''${#string}"
            printf %s "$string"
          done
        } | b3sum --derive-key "$domain" --no-names
      )
      printf %s "$id''${contents:+$'\n'$contents$'\n'}" > "$out/.$kind-$id"
    }

    export LC_ALL=C
    mkdir -p $out
    ${lib.concatMapStrings installDep deps}
  ''
