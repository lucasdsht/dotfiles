#!/usr/bin/env bash
# Install the "pill" SDDM login theme (run once, with sudo):
#   sudo ~/dotfiles/system/sddm/install.sh
#
# - copies the theme to /usr/share/sddm/themes/pill (SDDM runs as its own
#   user and can't read your home, so it can't be a symlink into the repo)
# - makes its colors file (theme.conf.user) and wallpaper (background) yours,
#   so every theme / wallpaper change in the shell updates the login screen
#   without sudo
# - copies ~/Pictures/avatar.png as your login picture
# - selects the theme in /etc/sddm.conf.d/10-theme.conf
#
# Run it again after changing the theme's QML in the repo.
# Preview without logging out:
#   sddm-greeter-qt6 --test-mode --theme ~/dotfiles/system/sddm/pill
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "run with sudo: sudo $0" >&2; exit 1; }
user="${SUDO_USER:-}"
[ -n "$user" ] && [ "$user" != root ] || { echo "run it with sudo from your own account" >&2; exit 1; }
home="$(getent passwd "$user" | cut -d: -f6)"
group="$(id -gn "$user")"

src="$(cd "$(dirname "$0")" && pwd)/pill"
dst=/usr/share/sddm/themes/pill

# theme files (keep the generated colors and wallpaper across reinstalls)
install -d -m 755 "$dst"
install -m 644 "$src"/Main.qml "$src"/metadata.desktop "$src"/theme.conf "$dst"/
echo "theme   $dst"

# colors + wallpaper, owned by you so the shell can update them
for f in theme.conf.user background; do
  [ -e "$dst/$f" ] || touch "$dst/$f"
  chown "$user:$group" "$dst/$f"
  chmod 644 "$dst/$f"
done
if [ -s "$home/.cache/matugen/sddm-theme.conf" ]; then
  cat "$home/.cache/matugen/sddm-theme.conf" > "$dst/theme.conf.user"
fi
wall="$(sudo -u "$user" XDG_RUNTIME_DIR="/run/user/$(id -u "$user")" awww query 2>/dev/null | sed -n 's/.*image: //p' | head -1 || true)"
if [ -n "$wall" ] && [ -r "$wall" ]; then
  cat "$wall" > "$dst/background"
  echo "wallpaper  $(basename "$wall")"
fi

# login picture
if [ -r "$home/Pictures/avatar.png" ]; then
  install -d -m 755 /usr/share/sddm/faces
  install -m 644 "$home/Pictures/avatar.png" "/usr/share/sddm/faces/$user.face.icon"
  echo "avatar  /usr/share/sddm/faces/$user.face.icon"
fi

# select the theme
install -d -m 755 /etc/sddm.conf.d
cat > /etc/sddm.conf.d/10-theme.conf <<EOF
# Written by ~/dotfiles/system/sddm/install.sh
[Theme]
Current=pill
EOF
echo "config  /etc/sddm.conf.d/10-theme.conf"
echo "done: you'll see it at the next login (or: sudo systemctl restart sddm, which ends this session)"
