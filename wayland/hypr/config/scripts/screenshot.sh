#!/usr/bin/env sh
# Usage: screenshot.sh output|area edit|upload
#   edit:   open the capture in swappy; notify when swappy copied it.
#   upload: upload the capture to x0.at, copy the URL and show it.
# Hyprland counterpart of the sway screenshot mode in definitions.conf.
set -eu

target=${1:?target: output or area}
action=${2:?action: edit or upload}

case $action in
edit)
    grimblast save "$target" - | swappy -f -
    if wl-paste -l 2>/dev/null | grep -qx 'image/png'; then
        notify-send "Screenshot copied to clipboard"
    fi
    ;;
upload)
    url=$(grimblast save "$target" - | curl -s -F "file=@-;filename=.png" https://x0.at/)
    printf '%s' "$url" | wl-copy
    notify-send "Screenshot uploaded" "$url"
    ;;
*)
    echo "unknown action: $action" >&2
    exit 2
    ;;
esac
