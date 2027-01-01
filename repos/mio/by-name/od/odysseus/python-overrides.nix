{
  fetchFromGitHub,
  fetchPypi,
  ffmpeg_8-headless,
}:
self: super: {
  pydantic-settings = super.pydantic-settings.overridePythonAttrs (old: rec {
    version = "2.16.4";
    src = fetchPypi {
      pname = "pydantic_settings";
      inherit version;
      hash = "sha256-ZzrPkc2H5gi967n+RXlrpkNxQ1cpn5SEZC1WAbFFtQg=";
    };
    dependencies = old.dependencies ++ [
      self.typing-extensions
      self.typing-inspection
    ];
  });

  grpcio = super.grpcio.overridePythonAttrs (old: rec {
    version = "1.86.1";
    src = fetchPypi {
      inherit (old) pname;
      inherit version;
      hash = "sha256-RkWOtuseElUvFP1u8tacqxgpgoByVT1B/rC6TsASjOg=";
    };
  });

  fastembed = super.fastembed.overridePythonAttrs (old: rec {
    version = "0.9.1";
    src = fetchPypi {
      inherit (old) pname;
      inherit version;
      hash = "sha256-i0sogeqFpNNujyhEZmcUN7P+2GnDPNxx1vbEjd/xFcc=";
    };
    build-system = [ self.uv-build ];
    dependencies = with self; [
      huggingface-hub
      loguru
      mmh3
      numpy
      onnxruntime
      pillow
      py-rust-stemmers
      requests
      tokenizers
      tqdm
    ];
  });

  # Odysseus uses the v1 low-level MCP server API.
  mcp = self.buildPythonPackage (finalAttrs: {
    pname = "mcp";
    version = "1.30.0";
    pyproject = true;
    src = fetchPypi {
      inherit (finalAttrs) pname version;
      hash = "sha256-RFQUYl/OXClfqlBbsRus7OZhq29AKNV8k121eCC3o+Q=";
    };

    build-system = with self; [
      hatchling
      uv-dynamic-versioning
    ];
    dependencies =
      with self;
      [
        anyio
        httpx
        httpx-sse
        jsonschema
        pydantic
        pydantic-settings
        pyjwt
        python-multipart
        sse-starlette
        starlette
        typing-extensions
        typing-inspection
        uvicorn
      ]
      ++ self.pyjwt.optional-dependencies.crypto;
    pythonImportsCheck = [ "mcp.server.lowlevel" ];
  });

  rapidocr = super.rapidocr.overridePythonAttrs (old: rec {
    version = "3.10.1";
    src = fetchFromGitHub {
      inherit (old.src) owner repo;
      tag = "v${version}";
      hash = "sha256-NAvAFoWzvzN2ifCoJTpjDmA6V88k8BqLudEQSAdqI4U=";
    };
    dependencies = builtins.filter (dep: dep != self.opencv-python) old.dependencies ++ [
      self.opencv-python-headless
    ];
  });

  # faster-whisper 1.2.1 passes metadata_errors to av.open, removed in PyAV 19.
  av = super.av.overridePythonAttrs (old: rec {
    version = "18.1.1";
    src = fetchPypi {
      inherit (old) pname;
      inherit version;
      hash = "sha256-LjZMOVIeEKFZnDz/rT8QOZmf5yf1a9hUV0a+sxGgYKI=";
    };
    patches = [ ];
    buildInputs = [ ffmpeg_8-headless ];
  });

  faster-whisper = super.faster-whisper.override { inherit (self) av; };

  markitdown = super.markitdown.overridePythonAttrs (old: rec {
    version = "0.1.9";
    src = fetchFromGitHub {
      inherit (old.src) owner repo;
      tag = "v${version}";
      hash = "sha256-PS+LJiaRIctWPmBys0FRxc22PaciNEi8hpni7QHGRKM=";
    };
    dependencies = old.dependencies ++ [ self.certifi ];
    # The optional Azure Content Understanding SDK is absent from nixpkgs.
    disabledTestPaths = (old.disabledTestPaths or [ ]) ++ [ "tests/test_cu.py" ];
    disabledTests = old.disabledTests ++ [ "test_cu_file_types" ];
  });
}
