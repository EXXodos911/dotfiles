#!/bin/bash

# If already recording, stop it
if pgrep -f "^gpu-screen-recorder" >/dev/null; then
  ~/.config/sway/scripts/screenrecord.sh --stop-recording
  exit 0
fi

choice=$(printf "  With no audio\n  With desktop audio\n  With desktop audio + microphone audio" \
  | fuzzel --dmenu --prompt "Screenrecord: " --lines 3 --width 40 2>/dev/null)

[[ -z $choice ]] && exit 0

case "$choice" in
  *"With no audio")                              ~/.config/sway/scripts/screenrecord.sh ;;
  *"With desktop audio")                         ~/.config/sway/scripts/screenrecord.sh --with-desktop-audio ;;
  *"With desktop audio + microphone audio")            ~/.config/sway/scripts/screenrecord.sh --with-desktop-audio --with-microphone-audio ;;
esac
