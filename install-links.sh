#!/bin/bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$HOME/.config"

ln -sfn "$DOTFILES_DIR/bash/.bashrc" "$HOME/.bashrc"

for dir in "$DOTFILES_DIR/config"/*; do
    [ -e "$dir" ] || continue
    name="$(basename "$dir")"
    ln -sfn "$dir" "$HOME/.config/$name"
done
