#!/usr/bin/env sh
# Pick a window from all workspaces with fuzzel and focus it.
# Stands in for `swayr switch-window` in the sway configuration.
set -eu

address=$(hyprctl clients -j \
    | jq -r '.[] | select(.mapped and (.hidden | not))
             | "\(.address)\t[\(.workspace.name)] \(.class): \(.title)"' \
    | fuzzel --dmenu --with-nth=2 --accept-nth=1 --prompt 'window> ')

[ -n "$address" ] || exit 0
hyprctl dispatch "hl.dsp.focus({ window = \"address:$address\" })"
