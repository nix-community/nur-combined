{
  lib,
  autoAddDriverRunpath,
  cmake,
  cudaPackages,
  fetchFromGitHub,
  makeWrapper,
  ninja,
  python3,
  symlinkJoin,
}:

let
  version = "0.2.36.1";
  cudaCapabilities = cudaPackages.backendStdenv.cudaCapabilities;
  cudaArchitectures = lib.concatMapStringsSep ";" (lib.replaceStrings
    [ "." ]
    [ "" ]
  ) cudaCapabilities;
  experimentalSm60 = lib.any (capability: lib.versionOlder capability "7.5") cudaCapabilities;
  # the shape engine manifest lists what the build holds code for, in the sm_XX
  # spelling engine_component.py compares against nvidia-smi's compute capability
  cudaArchNames = map (
    capability: "sm_${lib.replaceStrings [ "." ] [ "" ] capability}"
  ) cudaCapabilities;
  # setup.py keeps the experimental CUDA 12 engine in its own folder (engine_dir(12));
  # 0.2.16 moves engine sources to engine/ and the run-time tree to terminal/
  engineSubdir = if experimentalSm60 then "engine-cuda12" else "engine";
  llamaRev = "3cf03257f219afbe7334045ff7c6a06ac68c627d";
  llamaSrc = fetchFromGitHub {
    owner = "ggml-org";
    repo = "llama.cpp";
    rev = llamaRev;
    hash = "sha256-SRGoXa+4ACBCB3eaG9XFYhMN1i0FyPEy9Rrer+dFGYI=";
  };
  pythonEnv = python3.withPackages (ps: [
    ps.numpy
    ps.jinja2
    ps.regex
    ps.pyyaml
    ps.tqdm
    ps.requests
    ps.pillow
    ps.psutil
    ps.packaging
  ]);
  runtimePython = python3.withPackages (ps: [
    ps.textual
    ps.truststore
    ps.zstandard
  ]);
  hydrateScript = ''
    dest="''${XDG_DATA_HOME:-''$HOME/.local/share}/strata"
    ${lib.getExe pythonEnv} "${placeholder "out"}/libexec/strata/hydrate.py" \
      "${placeholder "out"}/share/strata" "$dest"
  '';
  unwrapped = cudaPackages.backendStdenv.mkDerivation (finalAttrs: {
    pname = "strata";
    inherit version;
    src = fetchFromGitHub {
      owner = "Niko1221";
      repo = "Strata";
      tag = "v${finalAttrs.version}";
      hash = "sha256-Hrho+UCaM3iPFBPb19crrs5ZKXi9AE3piWLNpKGyWoI=";
    };

    __structuredAttrs = true;
    strictDeps = true;

    patches = [ ./pip-importable.patch ];

    nativeBuildInputs = [
      cmake
      ninja
      cudaPackages.cuda_nvcc
      pythonEnv
      autoAddDriverRunpath
      makeWrapper
    ];

    buildInputs = [
      cudaPackages.cccl
      cudaPackages.cuda_cudart
      cudaPackages.libcublas
    ];

    cmakeFlags = [
      (lib.cmakeBool "STRATA_ENABLE_CUDA" true)
      (lib.cmakeBool "STRATA_BUILD_TESTS" false)
      (lib.cmakeBool "STRATA_EXPERIMENTAL_SM60" experimentalSm60)
      (lib.cmakeBool "STRATA_PORTABLE" false)
      (lib.cmakeFeature "STRATA_GGML_DIR" "${llamaSrc}")
      (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" cudaArchitectures)
    ];

    env.cmakeDir = "../engine";

    ninjaFlags = [ "strata" ];

    postBuild = ''
      cmake -S "$cmakeDir/../terminal/tools/vision" -B "$cmakeDir/../build-vision" -G Ninja \
        ${lib.cmakeFeature "CMAKE_BUILD_TYPE" "Release"} \
        ${lib.cmakeBool "STRATA_VISION_CUDA" true} \
        ${lib.cmakeBool "STRATA_PORTABLE" false} \
        ${lib.escapeShellArg (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" cudaArchitectures)}
      cmake --build "$cmakeDir/../build-vision" --target strata-vision -j "$NIX_BUILD_CORES"

      # A model whose geometry is not Flash-Next runs on the same engine compiled
      # for its shape (cmake/strata_geometry.cmake): Qwen4-35B-A3B's Unsloth GGUF
      # build is q4_lite. Upstream ships that one as a downloaded component;
      # compiling it here keeps every engine on this machine free of an FHS
      # loader and of the feed's Ubuntu-built package.
      cmake -S "$cmakeDir" -B "$cmakeDir/../build-q4-lite" -G Ninja \
        ${lib.cmakeFeature "CMAKE_BUILD_TYPE" "Release"} \
        ${lib.cmakeBool "STRATA_ENABLE_CUDA" true} \
        ${lib.cmakeBool "STRATA_BUILD_TESTS" false} \
        ${lib.cmakeBool "STRATA_EXPERIMENTAL_SM60" experimentalSm60} \
        ${lib.cmakeBool "STRATA_PORTABLE" false} \
        ${lib.cmakeFeature "STRATA_GEOMETRY" "q4_lite"} \
        ${lib.cmakeFeature "STRATA_GGML_DIR" "${llamaSrc}"} \
        ${lib.escapeShellArg (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" cudaArchitectures)}
      cmake --build "$cmakeDir/../build-q4-lite" --target strata -j "$NIX_BUILD_CORES"
    '';

    installPhase = ''
      runHook preInstall

      cd "$cmakeDir/.."

      install -Dm755 build/strata "$out/share/strata/terminal/${engineSubdir}/strata"
      install -Dm755 build-vision/bin/strata-vision "$out/share/strata/terminal/${engineSubdir}/strata-vision"
      install -Dm644 ${./hydrate.py} "$out/libexec/strata/hydrate.py"

      cp -a . "$out/share/strata/"
      # file(COPY) carries the read-only permission bits of the nix store
      # source tree; make the copied build trees writable before removal
      chmod -R u+w "$out/share/strata/build" "$out/share/strata/build-vision" "$out/share/strata/build-q4-lite"
      rm -rf "$out/share/strata/build" "$out/share/strata/build-vision" "$out/share/strata/build-q4-lite"

      # The engine of a model shape is a component of its own
      # (strata_control/shape_engine.py): <components>/shapes/<shape>/engine/. The
      # hydrator copies share/strata into the data folder, so setup finds it
      # installed and starts no download.
      shapeEngine="$out/share/strata/components/shapes/q4_lite/engine/${version}-linux-x86_64-cuda"
      install -Dm755 build-q4-lite/strata "$shapeEngine/strata"
      install -Dm755 build-vision/bin/strata-vision "$shapeEngine/strata-vision"

      # the engine copy's BUILD.json must carry the same src hash setup.py
      # recomputes at run time, or it recompiles the engine instead of using it
      cd "$out/share/strata/terminal"
      python3 - <<'PYEOF'
      import json
      import setup

      meta = {
          "source": "local",
          "version": setup.source_version(),
          "archs": setup.arch_numbers("${cudaArchitectures}"),
          "vision": "gpu",
          "vision_src": setup.source_hash(setup.VISION_SOURCES),
          "src": setup.source_hash(setup.ENGINE_SOURCES),
          ${lib.optionalString experimentalSm60 "\"toolkit\": 12,"}
      }
      with open("${engineSubdir}/BUILD.json", "w", encoding="utf-8") as f:
          json.dump(meta, f, indent=1)
      PYEOF
      rm -rf "$out/share/strata/terminal/__pycache__"

      # makeWrapper --run content is pasted verbatim into the generated wrapper, so
      # $dest there is expanded each time the wrapper runs
      makeWrapper ${lib.getExe pythonEnv} "$out/bin/strata" \
        --run ${lib.escapeShellArg hydrateScript} \
        --set STRATA_EXECV 1 \
        --add-flags '"''$dest/terminal/setup.py"'

      makeWrapper ${lib.getExe pythonEnv} "$out/bin/strata-chat" \
        --run ${lib.escapeShellArg hydrateScript} \
        --set STRATA_EXECV 1 \
        --add-flags '"''$dest/terminal/tools/chat.py"'

      runHook postInstall
    '';

    # The manifest hashes the package's files as they are in the store, so it is
    # written in the check phase: fixupPhase patches the interpreter and runpath of
    # both binaries after every postFixup hook has run, and a manifest hashed
    # earlier names sizes the fixed-up files no longer have.
    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      ${lib.getExe pythonEnv} - \
        "$out/share/strata/components/shapes/q4_lite/engine/${version}-linux-x86_64-cuda" \
        ${lib.escapeShellArg version} ${lib.escapeShellArg (lib.concatStringsSep " " cudaArchNames)} <<'PYEOF'
      import hashlib
      import json
      import sys
      from pathlib import Path

      folder, version, archs = Path(sys.argv[1]), sys.argv[2], sys.argv[3].split()
      files = [
          {
              "path": path.name,
              "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
              "bytes": path.stat().st_size,
          }
          for path in sorted(folder.iterdir())
          if path.is_file()
      ]
      manifest = {
          "schema_version": 2,
          "id": "strata-q4-lite",
          "name": "strata-q4-lite",
          "shape": "q4_lite",
          "version": version,
          "platform": "linux-x86_64",
          "backend": "cuda",
          "archs": archs,
          "min_driver": {},
          "build_id": f"nix-{version}",
          "entrypoint": "strata",
          "files": files,
          "signature": None,
      }
      (folder / "engine-component.json").write_text(
          json.dumps(manifest, indent=1) + "\n", encoding="utf-8"
      )
      PYEOF
      ${lib.getExe pythonEnv} ${./test-hydrate.py} "$out/libexec/strata/hydrate.py"
      runHook postInstallCheck
    '';

    passthru.llamaSrc = llamaSrc;

    passthru.updateScript = [ (toString ./update.sh) ];

    meta = {
      description = "Local large language model inference stack with a CUDA engine and a self-managed data folder";
      homepage = "https://github.com/Niko1221/Strata";
      license = lib.licenses.mit;
      maintainers = [ lib.maintainers.xddxdd ];
      mainProgram = "strata";
      platforms = lib.platforms.linux;
    };
  });
in
symlinkJoin {
  pname = "strata-runtime";
  inherit version;
  __structuredAttrs = false;
  strictDeps = true;

  paths = [ unwrapped ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    for program in strata strata-chat; do
      wrapProgram "$out/bin/$program" \
        --prefix PYTHONPATH : "${runtimePython}/${python3.sitePackages}"
    done
    STRATA_NO_ACQUIRE=1 PYTHONPATH="${runtimePython}/${python3.sitePackages}:$out/share/strata/terminal" \
      ${lib.getExe pythonEnv} -c \
      'import setup; setup.pip_install(setup.runtime_packages(), "runtime dependencies"); import strata_cli.monitor'
  '';

  inherit (unwrapped) src meta;
  passthru = unwrapped.passthru // {
    inherit unwrapped;
  };
}
