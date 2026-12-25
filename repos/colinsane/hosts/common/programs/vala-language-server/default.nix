{ ... }:
{
  sane.programs.vala-language-server = {
    sandbox.whitelistPwd = true;
    suggestedPrograms = [
      # might someday support cmake, too: <https://github.com/vala-lang/vala-language-server/issues/73>
      "meson"
    ];
  };
}
