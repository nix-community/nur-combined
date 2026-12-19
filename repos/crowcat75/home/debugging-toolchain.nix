{ pkgs, ... }:

{
  home.packages = with pkgs; [
    # Debuggers
    gdb
    cgdb
    gdbgui
    rr

    # Runtime tracing
    bpftrace
    ltrace

    # Memory and performance analysis
    valgrind
    sysprof
  ];
}
