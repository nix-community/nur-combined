{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # Statistical benchmarking
    hyperfine

    # CPU performance analysis
    perf

    # Stack visualization
    inferno
  ];
}
