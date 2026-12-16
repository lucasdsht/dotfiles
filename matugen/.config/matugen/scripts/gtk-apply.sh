#!/usr/bin/env bash
# Run by matugen after it rewrites ~/.config/gtk-{3,4}.0/gtk.css (config.toml),
# with the theme's mode: gtk-apply.sh dark | light
#
# - prefers dark or light: the desktop portal passes this on to apps, so GTK 4
#   / libadwaita apps and Chromium browsers (mode "Device") follow
# - selects adw-gtk3, the GTK 3 theme that draws with the named colors in
#   gtk.css (the built-in Adwaita ignores them). Falls back to Adwaita if it
#   isn't installed (package: adw-gtk-theme).
# - GTK 3 has no dark preference setting in gsettings: its dark variant is
#   gtk-application-prefer-dark-theme in settings.ini
#
# Apps read gtk.css when they start: Brave / Chrome (theme "GTK") and GTK 3
# apps take new colors after a restart. (A running Brave ignores even a GTK
# theme change, so there's nothing to trigger live.)
set -u
iface=org.gnome.desktop.interface
command -v gsettings >/dev/null || exit 0

mode="${1:-dark}"
if [ "$mode" = light ]; then dark=0; scheme=prefer-light; adw=adw-gtk3
else                         dark=1; scheme=prefer-dark;  adw=adw-gtk3-dark
fi

theme=Adwaita   # ("Adwaita-dark" isn't a GTK 3 theme: it silently falls back to light)
for d in /usr/share/themes ~/.local/share/themes ~/.themes; do
  [ -d "$d/$adw" ] && theme=$adw && break
done

mkdir -p ~/.config/gtk-3.0
cat > ~/.config/gtk-3.0/settings.ini <<INI
# Written by ~/.config/matugen/scripts/gtk-apply.sh
[Settings]
gtk-theme-name=$theme
gtk-application-prefer-dark-theme=$dark
INI

gsettings set $iface color-scheme $scheme
gsettings set $iface gtk-theme "$theme"
