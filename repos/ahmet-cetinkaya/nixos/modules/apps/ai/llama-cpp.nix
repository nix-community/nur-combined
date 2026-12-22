{cudaSupport ? false}: {
  lib,
  pkgs,
  ...
}: let
  modelDir = "/home/ac/models";
in {
  services.llama-cpp = {
    enable = true;
    package = pkgs.llama-cpp.override {inherit cudaSupport;};
    settings = {
      host = "127.0.0.1"; # Keep the model API local.
      port = 8089;
      # Router mode: the server lists every model in this directory and loads one on request.
      models-dir = modelDir;
      # --fit places MoE expert layers on the GPU as they fit and keeps the rest in RAM.
      fit = "on";
      ctx-size = 65536;
      # A q8_0 KV cache needs flash attention and roughly halves context memory.
      flash-attn = "on";
      cache-type-k = "q8_0";
      cache-type-v = "q8_0";
    };
  };

  # The service runs as a dynamic user. ProtectHome=true makes /home inaccessible, and systemd
  # drops any bind mount below an inaccessible path, so use an empty tmpfs /home instead and
  # bind only the model directory into it.
  systemd.services.llama-cpp.serviceConfig = {
    ProtectHome = lib.mkForce "tmpfs";
    BindReadOnlyPaths = [modelDir];
  };
}
