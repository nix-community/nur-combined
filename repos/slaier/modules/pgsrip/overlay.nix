final: prev: {
  pgsrip = prev.pgsrip.overridePythonAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
      prev.makeWrapper
    ];

    dependencies =
      old.dependencies
      ++ (with prev.python3Packages; [
        rapidocr
        onnxruntime
        python-bidi
      ]);

    disabledTests = (old.disabledTests or [ ]) ++ [
      # require the real RapidOCR ONNX model, which cannot be downloaded
      # in the sandboxed build (no network); the engine still works at runtime
      "test_the_real_model_reads_two_lines"
      "test_the_last_engine_of_a_chain_writes_its_doubtful_cues"
    ];

    preFixup = ''
      wrapProgram $out/bin/pgsrip \
        --prefix PATH : "${
          prev.lib.makeBinPath [
            prev.mkvtoolnix
          ]
        }"
    '';
  });
}
