{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  writeShellApplication,
  curl,
  jq,
  nix-update,
  playwright-driver,
  playwright-test,
}:
buildNpmPackage (finalAttrs: {
  pname = "playwright-cli";
  version = "0.1.22";

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "playwright-cli";
    tag = "v${finalAttrs.version}";
    hash = "sha256-80xzHvf7BHGvoKvMdkGeNUsUrpZrpw5eryuQM8NKT/E=";
  };

  npmDepsHash = "sha256-mGD7a/v1cx/xPGZo8nN3WA40mYGgF/KzMKiGbvUeX4E=";

  dontNpmBuild = true;

  # Resolve browsers from the Nix store and default to store chromium, since the
  # CLI otherwise falls back to the absent system "chrome" channel.
  # PLAYWRIGHT_MCP_BROWSER is shared config read by the CLI too; `--browser`
  # still overrides it.
  makeWrapperArgs = [
    "--set"
    "PLAYWRIGHT_BROWSERS_PATH"
    "${playwright-driver.browsers}"
    "--set-default"
    "PLAYWRIGHT_MCP_BROWSER"
    "chromium"
  ];

  # Use nixpkgs' playwright so it points at the store browsers wired up above.
  postInstall = ''
    pkg_dir="$out/lib/node_modules/@playwright/cli"
    rm -rf "$pkg_dir/node_modules/playwright"
    rm -rf "$pkg_dir/node_modules/playwright-core"
    ln -s ${playwright-test}/lib/node_modules/playwright "$pkg_dir/node_modules/playwright"
    ln -s ${playwright-test}/lib/node_modules/playwright-core "$pkg_dir/node_modules/playwright-core"
  '';

  doInstallCheck = true;

  # The swap above only builds cleanly; an upstream bump to a newer playwright
  # minor breaks the CLI at runtime against the older nixpkgs library.
  installCheckPhase = ''
    runHook preInstallCheck

    expected=$(node -p 'require(process.argv[1]).dependencies.playwright.split(".").slice(0, 2).join(".")' \
      "$out/lib/node_modules/@playwright/cli/package.json")
    actual=${lib.versions.majorMinor playwright-test.version}
    if [ "$expected" != "$actual" ]; then
      echo "playwright-cli expects playwright $expected, but nixpkgs provides $actual" >&2
      exit 1
    fi

    "$out/bin/playwright-cli" --version

    runHook postInstallCheck
  '';

  # The newest upstream release is not always usable: it must depend on the same
  # playwright minor as nixpkgs, or the library swap above breaks the CLI.
  passthru.updateScript = writeShellApplication {
    name = "playwright-cli-update";
    runtimeInputs = [
      curl
      jq
      nix-update
    ];
    text = ''
      version=$(
        curl -fsSL https://registry.npmjs.org/@playwright/cli \
          | jq -r --arg pw "${lib.versions.majorMinor playwright-test.version}." '
              .versions
              | to_entries[]
              | select(.key | test("^[0-9]+\\.[0-9]+\\.[0-9]+$"))
              | select((.value.dependencies.playwright // "") | startswith($pw))
              | .key' \
          | sort -V \
          | tail -n 1
      )
      if [ -z "$version" ]; then
        echo "no playwright-cli release depends on playwright ${lib.versions.majorMinor playwright-test.version}" >&2
        exit 1
      fi
      nix-update --flake --version "$version" playwright-cli
    '';
  };

  meta = {
    changelog = "https://github.com/microsoft/playwright-cli/releases/tag/v${finalAttrs.version}";
    description = "CLI for common Playwright actions designed for coding agents";
    homepage = "https://github.com/microsoft/playwright-cli";
    license = lib.licenses.asl20;
    mainProgram = "playwright-cli";
  };
})
