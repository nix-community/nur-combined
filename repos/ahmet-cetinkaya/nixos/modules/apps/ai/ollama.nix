{cudaSupport ? false}: {
  lib,
  pkgs,
  ...
}: let
  host = "127.0.0.1"; # Keep the model API local.
  port = 11434;
in {
  services.ollama = {
    enable = true;
    inherit host port;
    package =
      if cudaSupport
      then pkgs.ollama-cuda
      else pkgs.ollama;
    environmentVariables = {
      # Large models barely fit in 16 GB; a q8_0 KV cache needs flash attention and roughly halves context memory, so more layers stay on the GPU.
      OLLAMA_FLASH_ATTENTION = "1";
      OLLAMA_KV_CACHE_TYPE = "q8_0";
      # The GPU is shared with llama.cpp, so unload idle models quickly and keep only one resident.
      OLLAMA_KEEP_ALIVE = "1m";
      OLLAMA_MAX_LOADED_MODELS = "1";
      # One user means no parallel requests; this avoids reserving KV memory for them.
      OLLAMA_NUM_PARALLEL = "1";
    };
  };

  # Start on demand (`systemctl start ollama`) so an idle service does not hold GPU memory.
  systemd.services.ollama.wantedBy = lib.mkForce [];

  environment.sessionVariables.OLLAMA_HOST = "${host}:${toString port}";
}
