{
  # keep-sorted start
  lib,
  package,
  runCommand,
  # keep-sorted end
}: let
  inherit
    (lib)
    # keep-sorted start
    concatMapStringsSep
    licenses
    # keep-sorted end
    ;

  components = [
    # keep-sorted start
    package
    package.client
    package.render
    package.server
    # keep-sorted end
  ];
in
  runCommand "albedo-license-notices" {} ''
    ${concatMapStringsSep "\n" (component: ''
        doc=${component}/share/doc/${component.pname}
        test "${
          if licenses ? toSPDX
          then licenses.toSPDX component.meta.license
          else component.meta.license.spdxId
        }" = "AGPL-3.0-only WITH Classpath-exception-2.0"
        grep -F 'GNU AFFERO GENERAL PUBLIC LICENSE' "$doc/LICENSE"
        grep -F '"CLASSPATH" EXCEPTION' "$doc/LICENSE"
        grep -F 'SPDX-License-Identifier: AGPL-3.0-only WITH Classpath-exception-2.0' "$doc/SOURCE.md"
        ! grep -F 'Mozilla Public License' "$doc/SOURCE.md"
        test "$(readlink "$doc/source")" = "${package.src}"
        test -f "$doc/source/apps/albedo/gleam.toml"
        test -f "$doc/source/cli/go.mod"
        test -f "$doc/source/native/render/Cargo.lock"
        cmp "$doc/LICENSE" "${package.src}/LICENSE"
        cmp "$doc/THIRD_PARTY_NOTICES.md" "${package.src}/THIRD_PARTY_NOTICES.md"
        cmp "$doc/JetBrainsMono-OFL.txt" "${package.src}/native/render/fonts/JetBrainsMono-OFL.txt"
        grep -F "${package.src.rev}" "$doc/SOURCE.md"
        grep -F "${package.src}" "$doc/SOURCE.md"
      '')
      components}
    ${concatMapStringsSep "\n" (component: ''
      test -d ${component}/share/doc/${component.pname}/dependencies
      test -n "$(find ${component}/share/doc/${component.pname}/dependencies -type f -print -quit)"
    '') [package.client package.render package.server]}
    touch $out
  ''
