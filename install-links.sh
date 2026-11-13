#!/bin/bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$HOME/.config"

ln -sfn "$DOTFILES_DIR/bash/.bashrc" "$HOME/.bashrc"
ln -sfn "$DOTFILES_DIR/zsh/.zshrc" "$HOME/.zshrc"

for dir in "$DOTFILES_DIR/config"/*; do
    [ -e "$dir" ] || continue
    name="$(basename "$dir")"
    ln -sfn "$dir" "$HOME/.config/$name"
done
