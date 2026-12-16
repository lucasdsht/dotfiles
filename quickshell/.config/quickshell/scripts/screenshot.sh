#!/usr/bin/env bash
# Screenshot: capture, copy to the clipboard, optionally save, then notify
# with a preview and actions (Open / Show in Files).
#
#   screenshot.sh region|window|screen [--delay N] [--no-save]
#
# region: drag a rectangle (Esc cancels)
# window: click a window on the current workspace (Esc cancels)
# screen: the monitor under the mouse
# Needs: grim, slurp, wl-clipboard, libnotify (notify-send), python3.
set -euo pipefail

mode="${1:-region}"; shift || true
delay=0
save=1
while [ $# -gt 0 ]; do
  case "$1" in
    --delay) delay="${2:-0}"; shift 2 ;;
    --no-save) save=0; shift ;;
    *) shift ;;
  esac
done

dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
name="Screenshot_$(date +%Y-%m-%d_%H-%M-%S).png"
tmp="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/last-screenshot.png"
mkdir -p "$(dirname "$tmp")"

# Choose what to capture before any delay, so the delay counts down after
# the choice (useful to open a menu before the shot).
geometry=""
case "$mode" in
  region)
    geometry=$(slurp -d) || exit 0
    ;;
  window)
    # boxes of the visible windows on the focused workspace, for slurp to pick from
    boxes=$(hyprctl -j clients | python3 -c '
import json, subprocess, sys
ws = json.loads(subprocess.run(["hyprctl", "-j", "activeworkspace"], capture_output=True, text=True).stdout)["id"]
for c in json.load(sys.stdin):
    if c["workspace"]["id"] == ws and c["mapped"] and not c["hidden"]:
        x, y = c["at"]; w, h = c["size"]
        print(f"{x},{y} {w}x{h}")
')
    [ -n "$boxes" ] || exit 0
    geometry=$(printf '%s\n' "$boxes" | slurp -r) || exit 0
    ;;
  screen)
    monitor=$(hyprctl -j monitors | python3 -c '
import json, subprocess, sys
pos = subprocess.run(["hyprctl", "cursorpos"], capture_output=True, text=True).stdout.split(",")
cx, cy = int(pos[0]), int(pos[1])
mons = json.load(sys.stdin)
for m in mons:
    w, h = m["width"] / m["scale"], m["height"] / m["scale"]
    if m["x"] <= cx < m["x"] + w and m["y"] <= cy < m["y"] + h:
        print(m["name"]); break
else:
    print(mons[0]["name"])
')
    ;;
  *) echo "usage: $0 region|window|screen [--delay N] [--no-save]" >&2; exit 2 ;;
esac

[ "$delay" -gt 0 ] 2>/dev/null && sleep "$delay"
# let the pill / slurp overlay fade out of the frame
sleep 0.2

if [ "$mode" = screen ]; then
  grim -o "$monitor" "$tmp"
else
  grim -g "$geometry" "$tmp"
fi

wl-copy --type image/png < "$tmp"

file="$tmp"
if [ "$save" = 1 ]; then
  mkdir -p "$dir"
  file="$dir/$name"
  cp "$tmp" "$file"
fi

summary="Screenshot copied"
body="In your clipboard"
[ "$save" = 1 ] && body="Saved as $name"

actions=(-A "default=Open" -A "open=Open")
[ "$save" = 1 ] && actions+=(-A "files=Show in Files")

# Wait for the user's choice in the background so this script returns now
(
  action=$(notify-send -a "Screenshot" -i "$file" -h "string:image-path:$file" \
             "${actions[@]}" "$summary" "$body" 2>/dev/null) || true
  case "$action" in
    default|open) xdg-open "$file" ;;
    files) qs ipc call files openPath "$dir" ;;
  esac
) >/dev/null 2>&1 &
disown
