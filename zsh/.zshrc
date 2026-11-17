# History
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE

# Completion & keybinds
autoload -Uz compinit && compinit
zstyle ':completion:*' menu select
bindkey -e

# ZLE shift-selection + standard navigation/delete
_zle_select() {
    (( REGION_ACTIVE )) || zle set-mark-command
    zle "${WIDGET#select-}"
}
_zle_move() {
    REGION_ACTIVE=0
    zle "${WIDGET#deselect-}"
}
_zle_del_or_kill() {
    if (( REGION_ACTIVE )); then
        zle kill-region
    else
        zle "${WIDGET#region-}"
    fi
}

for w in backward-char forward-char backward-word forward-word beginning-of-line end-of-line; do
    zle -N "select-$w" _zle_select
    zle -N "deselect-$w" _zle_move
done
for w in delete-char backward-delete-char; do
    zle -N "region-$w" _zle_del_or_kill
done

bindkey '^[[3~'   region-delete-char
bindkey '^?'      region-backward-delete-char
bindkey '^H'      region-backward-delete-char
bindkey '^[[D'    deselect-backward-char
bindkey '^[[C'    deselect-forward-char
bindkey '^[[H'    deselect-beginning-of-line
bindkey '^[[F'    deselect-end-of-line
bindkey '^[[1;5D' deselect-backward-word
bindkey '^[[1;5C' deselect-forward-word
bindkey '^[[1;2D' select-backward-char
bindkey '^[[1;2C' select-forward-char
bindkey '^[[1;2H' select-beginning-of-line
bindkey '^[[1;2F' select-end-of-line
bindkey '^[[1;6D' select-backward-word
bindkey '^[[1;6C' select-forward-word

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

# Lightweight plugins (installed via pacman, no Oh My Zsh overhead)
[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ] && source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
[ -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ] && source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
