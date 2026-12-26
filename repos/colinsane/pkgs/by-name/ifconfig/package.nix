# XXX(2026-12-25): there's also `unixtools.ifconfig`, but it has broken net counters;
# see <https://github.com/NixOS/nixpkgs/issues/432750>
{
  inetutils,
  linkBinIntoOwnPackage,
}:
linkBinIntoOwnPackage inetutils "ifconfig"
