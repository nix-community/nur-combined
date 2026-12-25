{ ... }:
{
  sane.programs.typescript-language-server = {
    buildCost = 2;
    sandbox.whitelistPwd = true;
    persist.byStore.ephemeral = [
      ".cache/typescript"
      ".npm" # .npm/{_cacache,_logs}
    ];
  };
}
