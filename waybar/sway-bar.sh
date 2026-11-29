#!/bin/bash
# Start waybar for Sway. "sway-bar.sh toggle" cycles: current -> stock -> minimal.

dir=~/.config/waybar
state=~/.local/state/waybar-sway-style
style=$(cat "$state" 2>/dev/null || echo current)

if [[ $1 == toggle ]]; then
  case $style in
    current) style=stock ;;
    stock) style=minimal ;;
    *) style=current ;;
  esac
  mkdir -p "${state%/*}" && echo "$style" >"$state"
fi

pkill -x waybar && sleep 0.3

if [[ $style == minimal ]]; then
  exec uwsm app -- waybar -c "$dir/config-sway-minimal.jsonc" -s "$dir/style-sway-minimal.css"
elif [[ $style == stock ]]; then
  exec uwsm app -- waybar -c "$dir/config-sway-stock.jsonc" -s "$dir/style-sway-stock.css"
else
  exec uwsm app -- waybar -c "$dir/config-sway.jsonc" -s "$dir/style-sway.css"
fi
