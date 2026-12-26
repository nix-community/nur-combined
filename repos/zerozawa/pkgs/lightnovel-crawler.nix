{
  lib,
  python3Packages,
  fetchFromGitHub,
  fetchPypi,
  fetchurl,
  makeWrapper,
  calibre,
  autoPatchelfHook,
}:
let
  # calibre 只用来提供 ebook-convert。默认 speechSupport 会拖进 speechd 和
  # piper-tts，而 piper-tts 又拉 onnxruntime / pyopenjtalk-plus：closure 巨大，
  # 且这条链的测试很脆（nixpkgs master 上 calibre 的 test_speech_dispatcher
  # 就因缺 speechd 的 python 绑定直接报错）。朗读功能我们用不到，关掉
  calibre' = calibre.override {
    speechSupport = false;
  };
  # curl-cffi 0.17.1 — nixpkgs 停在 0.16.3，而 lncrawl-scraper/lightnovel-crawler
  # 要求 >=0.17.1。上游 wheel 自带来 impersonate 的 libcurl（只依赖 libc/libpthread），
  # 直接装 wheel。
  curl-cffi = python3Packages.buildPythonPackage rec {
    pname = "curl-cffi";
    version = "0.17.1";
    format = "wheel";
    src = fetchurl {
      url = "https://files.pythonhosted.org/packages/cc/08/e381c2b9883fa1416ef440a44b39f38363b7d2888311f95591394b2c61b5/curl_cffi-0.17.1-cp310-abi3-manylinux2014_x86_64.manylinux_2_17_x86_64.whl";
      hash = "sha256-F3KUM4P+7z6dMjTA95VaegPejM9LnXZaYdA/o5GL0jI=";
    };
    nativeBuildInputs = [ autoPatchelfHook ];
    dependencies = with python3Packages; [
      cffi
      certifi
    ];
    doCheck = false;
  };

  # lncrawl-sourcelib — declarative light-novel source definition interpreter
  lncrawl-sourcelib = python3Packages.buildPythonPackage rec {
    pname = "lncrawl-sourcelib";
    version = "0.5.9";
    pyproject = true;
    src = fetchPypi {
      pname = "lncrawl_sourcelib";
      inherit version;
      hash = "sha256-fUmyj+tsFIU3/v3XxSMygy4SKbJkaBXTsLdSqluzBdg=";
    };
    build-system = with python3Packages; [ hatchling ];
    # base deps + [fetch] extra
    propagatedBuildInputs = with python3Packages; [
      beautifulsoup4
      click
      idna
      lxml
      pydantic
      pyyaml
      soupsieve
      lncrawl-scraper
    ];
    doCheck = false;
  };

  # lncrawl-scraper — layered bot-detection bypass scraper (extracted from lightnovel-crawler)
  lncrawl-scraper = python3Packages.buildPythonPackage rec {
    pname = "lncrawl-scraper";
    version = "1.10.3";
    pyproject = true;
    src = fetchPypi {
      pname = "lncrawl_scraper";
      inherit version;
      hash = "sha256-b0nJbQ3/EpY8oi7KgyxFvIu393VDXWIRgXb7mWgIwns=";
    };
    build-system = with python3Packages; [ hatchling ];
    # base deps + [all] extra (cdp/botauth/image)
    propagatedBuildInputs = with python3Packages; [
      beautifulsoup4
      curl-cffi
      cryptography
      lxml
      pillow
      pysocks
      requests
      websockets
    ];
    doCheck = false;
  };

  # lncrawl-translator — Translation module for lightnovel-crawler
  lncrawl-translator = python3Packages.buildPythonPackage rec {
    pname = "lncrawl-translator";
    version = "0.3.0";
    pyproject = true;
    src = fetchPypi {
      pname = "lncrawl_translator";
      inherit version;
      hash = "sha256-eQjx4oX2M9DJZHPG6vIyetg26BmIATu+tBnTyOtU7UY=";
    };
    build-system = with python3Packages; [ hatchling ];
    propagatedBuildInputs = with python3Packages; [
      beautifulsoup4
      fastapi
      httpx
      pydantic
      pyyaml
    ];
    doCheck = false;
  };

  # Helper for missing packages not in nixpkgs (or pinned below nixpkgs' version)
  python-box = python3Packages.buildPythonPackage rec {
    pname = "python-box";
    version = "7.4.1";
    pyproject = true;
    src = fetchPypi {
      pname = "python_box";
      inherit version;
      hash = "sha256-5BLjbCX8qCI1YFFtU+9seZNZHDsOyLtOxYK/fe/defA=";
    };
    build-system = with python3Packages; [ setuptools ];
    doCheck = false;
  };
in
python3Packages.buildPythonApplication rec {
  pname = "lightnovel-crawler";
  version = "4.15.2";

  pyproject = true;

  src = fetchFromGitHub {
    owner = "lncrawl";
    repo = "lightnovel-crawler";
    rev = "v${version}";
    hash = "sha256-i/lmgRebLwahq3q56Ylt9ejRR5syK481lGJPoW3LwyM=";
  };

  build-system = with python3Packages; [
    setuptools
  ];

  nativeBuildInputs = [
    makeWrapper
  ];

  # Python dependencies from upstream pyproject.toml
  # Some packages not in nixpkgs are provided as local helpers above
  propagatedBuildInputs = with python3Packages; [
    alembic
    argon2-cffi
    beautifulsoup4
    brotli
    cryptography
    ebooklib
    email-validator
    fastapi
    imap-tools
    httpx
    jinja2
    lxml
    passlib
    pillow
    psycopg
    pycryptodome
    pyjwt
    python-dotenv
    python-multipart
    python-slugify
    questionary
    requests
    sqlmodel
    tqdm
    typer
    uvicorn
    zstd
    pyyaml
    # Local helper packages for missing deps
    curl-cffi
    lncrawl-scraper
    lncrawl-sourcelib
    lncrawl-translator
    python-box
  ];

  pythonImportsCheck = [ "lncrawl" ];

  doCheck = false;

  postFixup = ''
    # Wrap all entry points to inject Calibre PATH for ebook-convert
    for binary in $out/bin/lncrawl $out/bin/lightnovel-crawler $out/bin/lightnovel_crawler; do
      if [ -e "$binary" ]; then
        wrapProgram "$binary" --prefix PATH : "${calibre'}/bin"
      fi
    done
  '';

  meta = with lib; {
    description = "Download web novels as e-books, or run your own server to read, translate and update them in the browser.";
    homepage = "https://github.com/lncrawl/lightnovel-crawler";
    license = with licenses; [ gpl3Only ];
    platforms = platforms.linux;
    sourceProvenance = with sourceTypes; [ fromSource ];
    mainProgram = "lncrawl";
  };
}
