# Both SDKs contain OpenHarmony host tools next to cross-target libraries.
# Call after setting $sdk to the OpenHarmony component root.
{ lib, python312 }:
{
  install = ''
    llvm="$sdk/native/llvm"
    tools="$sdk/toolchains"
    # LLDB requires the ABI provided by python312. Taihe uses pure Python
    # modules. Both bundled interpreters depend on obsolete OpenSSL.
    mv "$llvm/python3" "$TMPDIR/llvm-python"
    ln -s ${python312} "$llvm/python3"
    taihe="$tools/taihe"
    mv "$taihe/lib/pyrt" "$TMPDIR/taihe-python"
    mv "$TMPDIR"/taihe-python/lib/python*/site-packages "$taihe/lib/python"
    makeWrapper ${lib.getExe python312} "$taihe/bin/taihec" \
      --set TAIHE_ROOT "$taihe" --prefix PYTHONPATH : "$taihe/lib/python" \
      --add-flags "$taihe/lib/python/taihe/cli/compiler.py"
    patchShebangs --host "$llvm/bin" "$llvm/libexec"

    # The public archive lacks the previewer's private TLS libraries.
    # Use nixpkgs libcurl and zlib, and the supplied Linux logging library.
    preview="$sdk/previewer/common/bin"
    mv "$preview/libcurl_shared.so" "$TMPDIR/"
    if [[ ! -e "$preview/libhilog.so" ]]; then
      ln -s libhilog_linux.so "$preview/libhilog.so"
    fi
    for file in "$preview"/*.so "$sdk"/ets/build-tools/*/bin/ark/build/bin/{ark_aot_compiler,profdump}; do
      if [[ ! -L "$file" ]]; then
        patchelf --replace-needed libcurl_shared.so libcurl.so.4 \
          --replace-needed libshared_libz.so libz.so.1 "$file"
      fi
    done
  '';

  postFixup = ''
    autoPatchelf --no-recurse "$llvm/bin" "$llvm/lib" "$llvm"/lib/*-linux-gnu \
      "$llvm"/bin/python/lib/python*/lldb "$sdk/native/build-tools/cmake/bin" \
      "$tools" "$tools/lib"
    autoPatchelf "$sdk/ets/build-tools" "$sdk/js/build-tools"
    autoPatchelf "$preview"
  '';
}
