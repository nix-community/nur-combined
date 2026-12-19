#!/usr/bin/env nu

export-env {
  $env.get_addr = { |map, per| $map | get $per | if ("addrs" in $in) { $in.addrs.0 } else { $in.identifiers.0.name }}
  $env.get_user = { |map, per| $map | get $per | $in.user }
  $env.map = open ./registry.toml | $in.node
}

export def br [
  nodes?: list<string>
  --builder (-b): string = "hastur"
] {

  let target_addr = do $env.get_addr ($env.map) $builder

  let h = hostname | str trim

  let job = if $h != $builder {
    ["--max-jobs" "0"]
  } else { [] }

  let machine_spec = "x86_64-linux - - - big-parallel"

  $nodes | par-each {|| 
    (nix build $'.#nixosConfigurations.($in).config.system.build.toplevel'
      --builders $"($target_addr) ($machine_spec)"
      ...($job) -vvv) 
  }

}

# build
export def b [
  nodes?: list<string>
] {

  $nodes | par-each {|| 
    (nom build $'.#nixosConfigurations.($in).config.system.build.toplevel')
  }

}

# deploy
# all op with hostname
export def d [
  nodes?: list<string>
  mode?: string = "switch"
  --builder: string
  --sod
] {

  let get_addr = {|x| do $env.get_addr ($env.map) ($x)}
  # let get_user = {|x| do $env.get_user ($env.map) ($x)}

  let machine_spec = "x86_64-linux - - - -"
  let extra_builder_args = if ($builder != null) { [--max-jobs 0 --builders $'($builder) ($machine_spec)'] } else {[]}
  print $extra_builder_args

  if ($nodes == null or $nodes == []) {
    (nh os $mode . -- ...($extra_builder_args))
  } else {
    use std log;

    $nodes | each {|per|
      # if ($per == "yidhra") {
      #   nix build .#nixosConfigurations.yidhra.config.system.build.toplevel
      #   nix build .#nixosConfigurations.yidhra.pkgs.nixStatic -o nix-static
    
      #   scp ./nix-static/bin/nix root@216.195.195.184:/tmp/nix
      #   ssh root@216.195.195.184 "chmod +x /tmp/nix && ln -sf /tmp/nix /tmp/nix-store && ln -sf /tmp/nix /tmp/nix-env"
    
      #   # Clean up old generations and garbage collect to free space before copying
      #   ssh root@216.195.195.184 "/tmp/nix-env -p /nix/var/nix/profiles/system --delete-generations old && /tmp/nix-store --gc"

      #   nix copy --to "ssh://root@216.195.195.184?remote-program=/tmp/nix-store" ./result
      #   let result_path = (readlink -f ./result | str trim)
      #   ssh root@216.195.195.184 $"/tmp/nix-env -p /nix/var/nix/profiles/system --set ($result_path)"
      #   ssh root@216.195.195.184 "systemctl stop caddy xray bird || true"
      #   ssh root@216.195.195.184 $"/nix/var/nix/profiles/system/bin/switch-to-configuration ($mode)"
      # } else
      if ($per == "nodens") {
        nixos-rebuild switch --flake .#nodens --build-host "elen@fdcc::8" --target-host "root@fdcc::8"
      } else {
        let per_node_addr = do $get_addr $per;
  
        nixos-rebuild $mode --flake $'.#($per)' --target-host $'root@($per_node_addr)' --sudo ...($extra_builder_args)
      }


    
    }
  }
}

export def encrypt [source: string, destination: string] {
  let extra = (nix eval --json .#vaultix.extraRecipients | from json)
  let recipients = ($extra | each {|key| ["-r" $key] } | flatten)
  let identity = (nix eval --raw .#vaultix.identity)
  let primary = (open --raw $identity | parse --regex 'Recipient: (?<key>age1tagpq1[a-z0-9]+)' | get 0.key)
  # Native PQ recipients require rage >= 0.13.
  nix shell nixpkgs#rage -c rage -e -r $primary ...$recipients -o $destination $source
}

const age_pub = "/run/vaultix/age"


# decrypt
export def de [path: string] {
  let tmp_path = (mktemp -t)
  rage -d $path -i $age_pub -i ./sec/age-yubikey-identity-7d5d5540.txt.pub -o $tmp_path
  let mime_type = (xdg-mime query filetype $tmp_path)
  if ($mime_type | str contains "image") {
    cat $tmp_path | img2sixel
  } else {
    cat $tmp_path
  }

  srm -C $tmp_path
}

export def dump [path?: string = "./sec/decrypted"] {
  srm -frC $path
  mkdir $path
  ls ./sec/*.age | par-each {|i| 
    de $i.name | save $'($path)/($i.name | path parse | $in.stem)' 
  }
}

export def chk [] {
  let allow = ["f" "age-yubikey-identity-7d5d5540.txt.pub" "rekeyed"]
  ls sec |
    where {|i|
      not ($in.name | path basename | str ends-with "age")
    } |
    where {|i|
      not ($i.name | path basename | $in in $allow)
    }
}
