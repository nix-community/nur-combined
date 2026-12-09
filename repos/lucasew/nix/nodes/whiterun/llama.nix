{
  config,
  lib,
  pkgs,
  ...
}:
let
  dataDir = "/media/ssd1tb/llama";
  # Stock llama.cpp cannot run Bonsai 2 (PTQ1_0 / PQ2_0 unknown; Q2_0 is
  # gibberish). PrismML fork built from source on top of unstable llama-cpp.
  llamaCpp = pkgs.prismml-llama-cpp;
in
{
  networking.ports.llama-cpp.enable = true;

  environment.systemPackages = [ llamaCpp ];

  users.users.llama = {
    isSystemUser = true;
    group = "llama";
    home = dataDir;
  };
  users.groups.llama = { };

  # Parent disk is 0700 lucasew; llama/ is 0750 llama. Grant execute so the
  # service can reach its own tree. Do not pass --models-dir: that path was
  # never created and llama-server does not need it for an hf-repo preset.
  systemd.tmpfiles.rules = [
    "a /media/ssd1tb - - - - u:llama:--x"
    "d ${dataDir} 0750 llama llama -"
    "d ${dataDir}/cache 0750 llama llama -"
  ];

  services.llama-cpp = {
    enable = true;
    package = llamaCpp;
    settings = {
      # 0.0.0.0 so MagicDNS "whiterun" reaches this process on the tailnet.
      # LAN stays closed; tailscale0 is already a trusted interface.
      host = "0.0.0.0";
      inherit (config.networking.ports.llama-cpp) port;
      # Router: one model at a time. The 35B-A3B is ~23 GB plus KV; a 12 GB
      # 3060 cannot keep it and qwen3.5-9b resident together.
      models-max = 1;
      # llama-server takes presets as an INI; 26.11 dropped the attrset option.
      models-preset = pkgs.writeText "llama-models.ini" (
        lib.generators.toINI { } {
          # Shared by every preset; the router merges [*] into each child.
          # All four models below are hybrid linear-attention (3 linear : 1
          # full layer), so the recurrent state cannot be rewound by position:
          # a prompt that diverges needs a context checkpoint, otherwise
          # llama-server logs "forcing full prompt re-processing due to lack
          # of cache data" and redoes the whole prefill. Checkpoints store only
          # the recurrent part (~50 MiB; ~150 MiB on the 27B), the attention KV
          # is trimmed by position as usual.
          "*" = {
            # Two slots, one warm state per opencode session: switching between
            # two agents then costs nothing instead of a cache-ram round trip
            # plus a re-prefill of whatever diverged after the last checkpoint.
            # kv-unified keeps -c as ONE shared pool. Without it n_ctx_seq is
            # ctx-size / n_parallel (llama-context.cpp), so the 262144 and
            # 131072 advertised in modules/opencode/modot.cue would be halved
            # and long requests would be truncated silently.
            kv-unified = "on";
            # checkpoint inside long messages (tool output, diffs, logs) every
            # 4k prompt tokens; also lowers --checkpoint-min-step to 4096 so
            # these are not culled as too close to an earlier one.
            checkpoint-every-nt = "4096";
            ctx-checkpoints = "32";
            # host RAM for saved prompt states plus their checkpoints (MiB),
            # -1 = no limit. A state that does not fit is skipped entirely
            # ("prompt state size ... exceeds cache size limit"). ctx-checkpoints
            # is per slot, so two slots double the budget 8 GiB was sized for.
            cache-ram = "12288";
            metrics = "on";
          };
          # Qwen3.5-9B Q4_K_M + matching F16 projector from the same HF repo.
          # llama-server pulls both into LLAMA_CACHE. -ngl 99, no CPU offload.
          "qwen3.5-9b" = {
            hf-repo = "unsloth/Qwen3.5-9B-GGUF";
            hf-file = "Qwen3.5-9B-Q4_K_M.gguf";
            mmproj-url = "https://huggingface.co/unsloth/Qwen3.5-9B-GGUF/resolve/main/mmproj-F16.gguf";
            alias = "qwen3.5-9b";
            ngl = "99";
            ctx-size = "131072";
            flash-attn = "on";
            parallel = "2";
            cache-type-k = "q4_0";
            cache-type-v = "q4_0";
            jinja = "on";
          };
          # Cyber-Tiel 35B-A3B MTP UD-Q4_K_XL (~22.7 GB). 12 GB 3060: ngl 99 +
          # n-cpu-moe 27 (do not use 41 — that parks the MTP head on CPU).
          # draft-mtp is required or the grafted head is unused. mmproj stays
          # in RAM: at n-cpu-moe 25 the weights already fill the card, then
          # CLIP's 861 MiB cudaMalloc aborts the child.
          "cyber-tiel-coder-35b" = {
            hf-repo = "peculiar-ragdoll/Cyber-Tiel-Coder-35B-A3B-GGUF-MTP";
            hf-file = "Cyber-Tiel-Coder-35B-A3B-MTP-UD-Q4_K_XL.gguf";
            mmproj-url = "https://huggingface.co/peculiar-ragdoll/Cyber-Tiel-Coder-35B-A3B-GGUF-MTP/resolve/main/mmproj-BF16.gguf";
            no-mmproj-offload = "on";
            alias = "cyber-tiel-coder-35b";
            ngl = "99";
            n-cpu-moe = "27";
            ctx-size = "131072";
            flash-attn = "on";
            parallel = "2";
            cache-type-k = "q4_0";
            cache-type-v = "q4_0";
            jinja = "on";
            spec-type = "draft-mtp";
            spec-draft-n-max = "2";
            # MTP draft keeps only the last 8k rows, so the draft pass costs
            # the same at any depth instead of scaling with the conversation.
            spec-draft-window = "8192";
            temp = "0.6";
            top-p = "0.95";
            top-k = "20";
            min-p = "0";
          };
          # Qwen4 35B-A3B UD-IQ4_XS (~19 GB across two shards, vision). Qwen4
          # needs b12974+, the fork is pinned at b12997. 262k ctx on a 12 GB 3060:
          # lazy mmap keeps the 20B n-gram table on the SSD, per_layer_token_embd
          # and the blk.25 experts stay in CPU RAM, and the projector stays in RAM
          # too (--no-mmproj-offload).
          "qwen4-35b-a3b" = {
            hf-repo = "unsloth/Qwen4-35B-A3B-GGUF";
            hf-file = "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf";
            mmproj-url = "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/main/mmproj-F16.gguf";
            no-mmproj-offload = "on";
            alias = "qwen4-35b-a3b";
            ngl = "99";
            n-cpu-moe = "25";
            ctx-size = "262144";
            flash-attn = "on";
            parallel = "2";
            cache-type-k = "q4_0";
            cache-type-v = "q4_0";
            load-mode = "mmap";
            lazy-mode = "on";
            ot = "per_layer_token_embd=CPU,blk\\.25\\.ffn_(up|down)_exps\\.weight=CPU";
            batch-size = "2048";
            ubatch-size = "1024";
            jinja = "on";
            reasoning = "on";
            temp = "1.0";
            top-p = "0.95";
            top-k = "20";
            min-p = "0";
            presence-penalty = "0";
            repeat-penalty = "1";
          };
          # Bonsai 2 27B PTQ1_0 (~5.95 GB). --no-mmproj: hf-repo auto-pulls the
          # 0.63 GB projector and 262k + ngl 99 then OOMs the 12 GB 3060.
          "bonsai-2-27b" = {
            hf-repo = "prism-ml/Ternary-Bonsai-2-27B-gguf";
            hf-file = "Ternary-Bonsai-2-27B-PTQ1_0.gguf";
            no-mmproj = "on";
            alias = "bonsai-2-27b";
            ngl = "99";
            ctx-size = "262144";
            flash-attn = "on";
            parallel = "2";
            cache-type-k = "q4_0";
            cache-type-v = "q4_0";
            # This one's recurrent state is ~150 MiB per checkpoint (48 linear
            # layers), so cap it lower: 16 * 150 MiB plus a long state still
            # fits the 8 GiB prompt cache.
            ctx-checkpoints = "16";
            jinja = "on";
            temp = "1.0";
            top-p = "0.95";
            top-k = "20";
          };
        }
      );
    };
  };

  systemd.services.llama-cpp = {
    after = [
      "tailscaled.service"
      "tailscale-autoconnect.service"
    ];
    wants = [ "tailscaled.service" ];
    unitConfig.RequiresMountsFor = [ "/media/ssd1tb" ];
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = "llama";
      Group = "llama";
      ReadWritePaths = [ dataDir ];
      Environment = [ "LLAMA_CACHE=${dataDir}/cache" ];
      TimeoutStartSec = "infinity";
    };
  };
}
