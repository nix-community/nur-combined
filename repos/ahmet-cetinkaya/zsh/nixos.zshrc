## ZSH Configuration for NixOS
## Environment variables, plugins, and startup are managed by Home Manager

# Loaded from the Home Manager generated .zshrc after its integrations.

# Source common configuration (keybindings, history, aliases)
source "$HOME/Configs/zsh/common.zshrc"

## Plugins (Managed by Home Manager)
# - zsh-autosuggestions
# - zsh-syntax-highlighting
# - Starship
# - Zoxide
# These are loaded via Home Manager programs.zsh.enable and related options

# zaw (vendored submodule, not provided by Home Manager)
[ -f "$HOME/Configs/zsh/zaw/zaw.zsh" ] && \
  source "$HOME/Configs/zsh/zaw/zaw.zsh"

## Plugin Keybindings
bindkey '^ ' autosuggest-accept    # Accept autosuggestion
bindkey '^r' zaw-history            # Zaw history search

## Startup
# Fastfetch (configured via Home Manager if desired)
if [[ "$LINES" -gt 20 ]]; then
  fastfetch --config "$HOME/Configs/fastfetch/mini-config.jsonc"
fi

# QODER_DISPATCHER_PATH v1
path=("$HOME/.qoder/entry" ${path:#"$HOME/.qoder/entry"})
export PATH
# END QODER_DISPATCHER_PATH v1

# Added by get-aspire-cli.sh
export PATH="$HOME/.aspire/bin:$PATH"
