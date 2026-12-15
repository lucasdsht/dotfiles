#!/usr/bin/env bash
# Link dotfiles packages into $HOME with GNU stow.
#   ./install.sh            -> stow every package
#   ./install.sh nvim kitty -> stow only these
#   ./install.sh --adopt    -> first move existing ~/.config/<pkg> into the repo, then stow
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
cd "$DOTFILES"

command -v stow >/dev/null || { echo "stow is not installed: sudo pacman -S stow" >&2; exit 1; }

ADOPT=0
PKGS=()
for a in "$@"; do
  case "$a" in
    --adopt) ADOPT=1 ;;
    *) PKGS+=("$a") ;;
  esac
done

# Default: every top-level directory that contains a .config/ folder
if [ ${#PKGS[@]} -eq 0 ]; then
  for d in */; do [ -d "$d/.config" ] && PKGS+=("${d%/}"); done
fi

for pkg in "${PKGS[@]}"; do
  if [ "$ADOPT" -eq 1 ]; then
    # Move each real (non-symlink) entry from ~/.config into the package
    src_names=("$pkg")
    [ "$pkg" = starship ] && src_names=("starship.toml")
    for name in "${src_names[@]}"; do
      src="$HOME/.config/$name"
      dst="$DOTFILES/$pkg/.config/$name"
      if [ -e "$src" ] && [ ! -L "$src" ] && [ ! -e "$dst" ]; then
        mkdir -p "$(dirname "$dst")"
        echo "adopt  ~/.config/$name -> $pkg/"
        mv "$src" "$dst"
      fi
    done
  fi
  echo "stow   $pkg"
  stow --restow "$pkg"
done
