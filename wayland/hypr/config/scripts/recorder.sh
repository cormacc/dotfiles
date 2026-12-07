#!/usr/bin/env sh
# Record a screen area with wf-recorder. A second call stops the recording.
# Usage: recorder.sh [-a]   (-a also records audio)
# Hyprland counterpart of ~/.config/sway/scripts/recorder.sh: slurp offers
# the visible windows as preset areas.

notify() {
    line=$1
    shift
    notify-send "Recording" "$line" -i camera-video "$@"
}

if pgrep -x wf-recorder >/dev/null; then
    pkill -x --signal SIGINT wf-recorder
    exit 0
fi

command -v wf-recorder >/dev/null || { notify "wf-recorder is not installed"; exit 1; }

target_path=$(xdg-user-dir VIDEOS)
timestamp=$(date +'recording_%Y%m%d-%H%M%S')

notify "Select a region to record" -t 1000
workspaces=$(hyprctl monitors -j | jq -r '[.[].activeWorkspace.id]')
area=$(hyprctl clients -j \
    | jq -r --argjson ws "$workspaces" \
        '.[] | select(.workspace.id as $id | $ws | index($id))
             | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"' \
    | slurp) || exit 0

for n in 3 2 1; do
    notify "Recording in $n seconds" -t 1000
    sleep 1
done

if [ "${1:-}" = "-a" ]; then
    file="$target_path/$timestamp.mp4"
    wf-recorder --audio -g "$area" --file="$file"
else
    file="$target_path/$timestamp.webm"
    wf-recorder -g "$area" -c libvpx --codec-param="qmin=0" --codec-param="qmax=25" \
        --codec-param="crf=4" --codec-param="b:v=1M" --file="$file"
fi

notify "Finished recording $file"
