#!@shell@
set -euo pipefail
umask 077
config="${XDG_CONFIG_HOME:-$HOME/.config}/ohpm-repo"
export HOME="${XDG_DATA_HOME:-$HOME/.local/share}/ohpm-repo"
export PATH="@path@${PATH:+:$PATH}"
unset OHPM_REPO_DEPLOY_ROOT
if [[ -s $HOME/deploy-root ]]; then
  OHPM_REPO_DEPLOY_ROOT=$(<"$HOME/deploy-root")
  export OHPM_REPO_DEPLOY_ROOT
fi

# The program writes runtime/.mode next to its code. Keep that directory
# writable while linking the program and dependencies to this Nix generation.
mkdir -p "$HOME/app"
for entry in '@app@'/{bin,libs,node_modules,package.json,plugins,public,schema.sql}; do
  ln -sfnT "$entry" "$HOME/app/${entry##*/}"
done
ln -sfnT "$config" "$HOME/app/conf"
if [[ ${1:-} == install && ! -e $config/config.yaml ]]; then
  mkdir -p "$config"
  install -m600 '@app@/conf/config.yaml' "$config/config.yaml"
fi
exec node --preserve-symlinks --preserve-symlinks-main "$HOME/app/bin/repo.js" "$@"
