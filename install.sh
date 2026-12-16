#!/usr/bin/env bash
# Set up these dotfiles.
#   ./install.sh                 -> link every package into ~ (GNU stow)
#   ./install.sh nvim kitty      -> link only these
#   ./install.sh --deps          -> first install what packages.txt lists, then link
#   ./install.sh --adopt         -> first move existing ~/.config/<pkg> into the repo, then link
# Afterwards, private files that aren't in the repo (calendar links) are created
# from templates when missing; existing ones are never touched.
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
cd "$DOTFILES"

ADOPT=0
DEPS=0
PKGS=()
for a in "$@"; do
  case "$a" in
    --adopt) ADOPT=1 ;;
    --deps) DEPS=1 ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) PKGS+=("$a") ;;
  esac
done

# ---- dependencies ----
if [ "$DEPS" -eq 1 ]; then
  mapfile -t wanted < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' packages.txt)
  missing=()
  for p in "${wanted[@]}"; do pacman -Qq "$p" >/dev/null 2>&1 || missing+=("$p"); done

  if [ ${#missing[@]} -eq 0 ]; then
    echo "deps   all ${#wanted[@]} packages already installed"
  else
    repo=(); aur=()
    for p in "${missing[@]}"; do
      if pacman -Si "$p" >/dev/null 2>&1; then repo+=("$p"); else aur+=("$p"); fi
    done
    if [ ${#repo[@]} -gt 0 ]; then
      echo "deps   pacman: ${repo[*]}"
      sudo pacman -S --needed "${repo[@]}"
    fi
    if [ ${#aur[@]} -gt 0 ]; then
      helper="$(command -v yay || command -v paru || true)"
      if [ -n "$helper" ]; then
        echo "deps   AUR ($(basename "$helper")): ${aur[*]}"
        "$helper" -S --needed "${aur[@]}"
      else
        echo "deps   not found in the repos, and no yay/paru for the AUR: ${aur[*]}" >&2
      fi
    fi
  fi
fi

command -v stow >/dev/null || { echo "stow is not installed: ./install.sh --deps, or sudo pacman -S stow" >&2; exit 1; }

# ---- link packages ----
# Default: every top-level directory (each one is a stow package), except
# system/: files for outside your home (e.g. the SDDM theme), with their own
# install scripts run with sudo
if [ ${#PKGS[@]} -eq 0 ]; then
  for d in */; do [ "${d%/}" = system ] || PKGS+=("${d%/}"); done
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

# ---- private files from templates ----
# template in the repo -> private file outside it (created once, owner-only)
templates=(
  "quickshell/.config/quickshell/examples/calendars.conf:${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/calendars.conf"
)
for t in "${templates[@]}"; do
  src="$DOTFILES/${t%%:*}"; dst="${t#*:}"
  if [ ! -e "$dst" ]; then
    mkdir -p "$(dirname "$dst")"
    install -m 600 "$src" "$dst"
    echo "create ${dst/#$HOME/\~} (from template; add your private settings there)"
  fi
done
