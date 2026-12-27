{
  config,
  ...
}:
let
  gen_provider_models =
    provider: env:
    map (model: {
      model_name = "${provider}/${model}";
      litellm_params = {
        model = "${provider}/${model}";
        api_key = "os.environ/${env}";
      };
    });
in
{
  sops.secrets = {
    nvidia_api_key = { };
    zai_api_key = { };
  };
  sops.templates."litellm.env" = {
    content = ''
      NVIDIA_NIM_API_KEY=${config.sops.placeholder.nvidia_api_key}
      ZAI_API_KEY=${config.sops.placeholder.zai_api_key}
      HTTPS_PROXY=${config.networking.proxy.default}
    '';
  };
  services.litellm = {
    enable = true;
    port = 4000;
    environmentFile = config.sops.templates."litellm.env".path;
    settings = {
      model_list = [
        {
          model_name = "llama-cpp/Qwen/Qwen4-35B-A3B";
          litellm_params = {
            model = "openai/Qwen/Qwen4-35B-A3B";
            api_base =
              let
                cfg = config.services.llama-cpp.settings;
              in
              "http://${cfg.host}:${toString cfg.port}/v1";
          };
          model_info = {
            max_input_tokens = 131072;
            max_output_tokens = 131072;
          };
        }
      ]
      ++ (gen_provider_models "nvidia_nim" "NVIDIA_NIM_API_KEY" [
        "nvidia/nemotron-3.5-super-vl-120b-a12b"
        "z-ai/glm-5.3-flash"
      ])
      ++ (gen_provider_models "zai" "ZAI_API_KEY" [
        "glm-5.4"
        "glm-5.3-flash"
      ]);
      litellm_settings = {
        drop_params = true;
      };
      general_settings = {
        dangerously_permit_weak_or_unset_master_key = true;
      };
    };
  };
}
