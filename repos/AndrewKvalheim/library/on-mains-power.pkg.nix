{ writeShellApplication }:

writeShellApplication {
  name = "on-mains-power";
  text = ''
    shopt -s nullglob

    supplies=('/sys/class/power_supply/'*)

    if (( "''${#supplies[@]}" == 0 )); then
      exit 0
    fi

    for supply in "''${supplies[@]}"; do
      if [[ "$(<"$supply/type")" == 'Mains' && "$(<"$supply/online")" == '1' ]]; then
        exit 0
      fi
    done

    exit 1
  '';
}
