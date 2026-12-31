{
  stdenvNoCC,
  iptables,
  patchelf,
}:

stdenvNoCC.mkDerivation {
  pname = "leigod-iptables";
  inherit (iptables) version;
  nativeBuildInputs = [ patchelf ];
  strictDeps = true;
  dontUnpack = true;
  # Preserve the private interpreter and RPATH, including the copied loader.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    # /bin is the service's private read-only tmpfs bind mount. Copy the
    # nft backend and startup libraries. Load xtables plugins from the store.
    ipt=$out/bin/iptables
    libs=$out/bin/.iptables
    mkdir -p "$libs"
    install -m755 ${iptables}/bin/iptables "$ipt"
    loader=$(patchelf --print-interpreter "$ipt")
    cp "$loader" "$libs/"
    "$loader" --list "$ipt" > deps
    while read -r soname arrow path rest; do
      if [ "$arrow" = "=>" ]; then
        cp "$path" "$libs/$soname"
      fi
    done < deps
    patchelf --set-interpreter "/bin/.iptables/$(basename "$loader")" \
      --set-rpath /bin/.iptables "$ipt"
    runHook postInstall
  '';
}
