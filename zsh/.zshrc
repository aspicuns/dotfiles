# History
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE

# Completion & keybinds
autoload -Uz compinit && compinit
zstyle ':completion:*' menu select
bindkey -e
bindkey '^[[3~' delete-char
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word

# Modern Rust CLI replacements
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --group-directories-first'
    alias ll='eza -la --group-directories-first --git'
    alias lt='eza --tree --level=2'
fi
command -v bat >/dev/null 2>&1 && alias cat='bat --paging=never'
command -v rg >/dev/null 2>&1 && alias grep='rg'
command -v trash-put >/dev/null 2>&1 && alias tp='trash-put'

# Zoxide & Starship
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init zsh)"
command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"

# Hyprland helper: `hyprctl quit`
hyprctl() {
    if [ "${1:-}" = "quit" ] && [ "$#" -eq 1 ]; then
        command hyprctl eval "hl.dispatch(hl.dsp.exit())"
    else
        command hyprctl "$@"
    fi
}
