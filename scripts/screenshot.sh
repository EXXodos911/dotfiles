#!/usr/bin/env bash
# Freeze the screen, select a region, save it, and copy it to the clipboard.
set -euo pipefail

pgrep -x slurp >/dev/null && exit 0 # a selection is already open

dir=${XDG_SCREENSHOTS_DIR:-$HOME/Pictures/Screenshots}
freeze_pid=

unfreeze() {
    if [[ -n $freeze_pid ]]; then
        kill "$freeze_pid" 2>/dev/null || true
        freeze_pid=
    fi
}
trap unfreeze EXIT

if command -v hyprpicker >/dev/null; then
    hyprpicker -r -z >/dev/null 2>&1 &
    freeze_pid=$!
    sleep 0.2 # let the frozen overlay appear before slurp draws above it
fi

region=$(slurp) || exit 0 # Escape cancels

mkdir -p "$dir"
file="$dir/$(date +'%Y-%m-%d-%H%M%S_%3N')_screenshot.png"
grim -g "$region" "$file"
unfreeze
wl-copy --type image/png < "$file"
notify-send -i "$file" "Screenshot copied & saved" "$file"
