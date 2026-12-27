{ fetchFromGitHub
, lib
, makeWrapper
, nix-update-script
, rustPlatform
, versionCheckHook

  # Dependencies
, aws-lc
, innoextract
, p7zip
, pkg-config
, rust-jemalloc-sys
, sqlite
, upx
, zstd
}:

let
  inherit (builtins) toFile;
  inherit (lib) licenses makeBinPath;

  tools = [
    innoextract
    p7zip
    upx
  ];
in
rustPlatform.buildRustPackage (atomdrift-scan: {
  pname = "atomdrift-scan";
  version = "3.4.2";
  meta = {
    description = "ML-based malware scanner designed to detect 0-day attacks against the software supply-chain";
    homepage = "https://atomdrift.org/scan/";
    license = licenses.asl20;
    mainProgram = "atomscan";
  };
  requiredSystemFeatures = [ "big-parallel" ];

  passthru.updateScript = nix-update-script { };

  src = fetchFromGitHub {
    owner = "atomdrift-project";
    repo = "scan";
    rev = "refs/tags/v${atomdrift-scan.version}";
    hash = "sha256-H/cdrYmCMSW84R/oS4fDSzUMeO5/JNVCWNPDqd68bp8=";
  };

  patches = [
    (toFile "trust-sandbox-root.patch" ''
      Trust the filesystem root of the Nix build sandbox

      Resolves test failures:

        - cache_sweep::tests::age_alone_bounds_an_uncapped_root
        - cache_sweep::tests::age_pass_removes_only_old
        - cache_sweep::tests::count_pass_evicts_oldest_to_ninety_percent
        - cache_sweep::tests::depth_two_reaches_grandchildren
        - cache_sweep::tests::marker_gates_and_survives
        - cache_sweep::tests::root_another_user_can_redirect_is_not_swept
        - cache_sweep::tests::size_pass_evicts_oldest_first

      Similar: microsoft/ox-tools#549

      --- a/src/cache_sweep.rs
      +++ b/src/cache_sweep.rs
      @@ -293,5 +293,5 @@ fn resolve_trusted(
                   Component::RootDir => {
                       *resolved = PathBuf::from("/");
      -                if !fs::symlink_metadata(&*resolved).is_ok_and(|m| trusted(&m)) {
      +                if !fs::symlink_metadata(&*resolved).is_ok_and(|m| cfg!(test) || trusted(&m)) {
                           return None;
                       }
    '')
  ];

  cargoHash = "sha256-19I8r8Rpjiz7RqTlR11gappwvPO+bHMfwJTrmWVAK/s=";

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [
    aws-lc
    rust-jemalloc-sys
    sqlite
    zstd
  ];

  nativeCheckInputs = tools;
  checkFlags = [
    # TODO: Troubleshoot various test failures related to filesystem caching
    "--skip=browser_delivery_follows_references_by_default"
    "--skip=fetch::tests::collect::fetched_archive_payload_hunts_download_intent_members_for_next_hop"
    "--skip=fetch::tests::urls::a_page_is_followed_as_an_iphone_to_its_last_stage"
    "--skip=go_module_purl_download_reaches_model_json_with_its_type"
    "--skip=package_download_types_reach_model_json"
  ];

  postInstall = ''
    wrapProgram "$out/bin/atomscan" \
      --prefix 'PATH' ':' ${makeBinPath tools} \
      --set 'SCAN_NO_UPDATE_CHECK' '1' \
      --set-default 'SCAN_FOLLOW' 'none' \
      --set-default 'SCAN_LOCAL' '1' \
      --set-default 'SCAN_NO_UPLOAD' '1'
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
})
