{pkgs, ...}: {
  imports = [
    ./agents.nix
  ];

  environment.systemPackages = [
    pkgs.codex # OpenAI Codex coding agent for the terminal.
    pkgs.antigravity-cli # Google Antigravity coding agent (`agy`), the successor to Gemini CLI.
    pkgs.huggingface-cli # Download and manage model weights from the Hugging Face Hub.
    pkgs.llmfit # Estimate local model hardware requirements before downloading weights.
    pkgs.rtk # Compact runtime helper used by the agent workflow.
  ];
}
