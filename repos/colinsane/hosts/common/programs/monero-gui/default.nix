{ ... }:
{
  sane.programs.monero-gui = {
    # actual monero blockchain (not wallet/etc; safe to delete, just slow to regenerate)
    buildCost = 1;
    # XXX: is it really safe to persist this? it doesn't have info that could de-anonymize if captured?
    persist.byStore.plaintext = [ ".bitmonero" ];
    sandbox.net = "all";
    sandbox.extraHomePaths = [
      "records/finance/cryptocurrencies/monero"
    ];
  };
}
