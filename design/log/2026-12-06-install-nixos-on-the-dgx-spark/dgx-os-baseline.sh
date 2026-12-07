#!/usr/bin/env bash
# Record the DGX OS state of the Spark before the NixOS install (plan task
# "Record the DGX OS state and update the firmware"). Run on the Spark, under
# DGX OS, once before and once after the firmware update:
#
#   bash dgx-os-baseline.sh before
#   bash dgx-os-baseline.sh after
#
# Shell, not Babashka: stock DGX OS has bash and no bb.
#
# The report goes to ~/spark-baseline/<label>-<timestamp>.txt, outside any
# repository. Copy only versions and sizes into the change-record: the report
# can hold addresses and identifiers that must stay out of the public
# repository. The script does not print IP or MAC addresses, and it drops
# lines that name a serial number.
set -uo pipefail

label="${1:?usage: dgx-os-baseline.sh before|after}"
outdir="$HOME/spark-baseline"
mkdir -p "$outdir"
out="$outdir/$label-$(date +%Y%m%dT%H%M%S).txt"

section() { printf '\n===== %s =====\n' "$1"; }
# Run one probe; record its exit status so that a failed probe is visible.
probe() {
  printf '$ %s\n' "$*"
  "$@" 2>&1 | grep -v -i 'serial' | sed -E 's/MAC\([0-9A-Fa-f]+/MAC(<redacted>/g'
  printf '[exit %s]\n' "${PIPESTATUS[0]}"
}

{
  section "date"
  probe date --iso-8601=seconds

  section "OS"
  probe cat /etc/os-release
  probe cat /etc/dgx-release
  probe uname -a
  probe cat /proc/cmdline

  section "Firmware (fwupd)"
  probe fwupdmgr --version
  probe fwupdmgr get-devices --no-unreported-check
  probe fwupdmgr get-updates --no-unreported-check
  probe fwupdmgr get-history --no-unreported-check
  probe cat /sys/class/dmi/id/bios_version
  probe cat /sys/class/dmi/id/bios_date
  probe cat /sys/class/dmi/id/product_name

  section "Secure Boot and EFI boot order (probe redacts the MAC in PXE paths)"
  probe mokutil --sb-state
  probe efibootmgr

  section "GPU"
  probe nvidia-smi --query-gpu=name,compute_cap,driver_version,vbios_version,memory.total --format=csv
  probe grep Coherent /proc/driver/nvidia/params

  section "Audio stack (run from the desktop session for the user-unit lines)"
  probe systemctl --user --no-pager status pipewire.service pipewire-pulse.service wireplumber.service pulseaudio.service
  probe pactl info
  probe aplay -l
  probe dpkg-query -W pipewire wireplumber pipewire-pulse pulseaudio nvidia-disable-bt-profiles

  section "Network interface drivers (for the installer kernel; no addresses)"
  for dev in /sys/class/net/*; do
    name=$(basename "$dev")
    [ "$name" = lo ] && continue
    driver=$(basename "$(readlink -f "$dev/device/driver" 2>/dev/null)" 2>/dev/null)
    printf '%s driver=%s operstate=%s\n' "$name" "${driver:-none}" "$(cat "$dev/operstate" 2>/dev/null)"
  done
  probe lspci -nnk -d ::0200

  section "Disks"
  probe lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL
  probe df -hT -x tmpfs -x devtmpfs -x squashfs -x overlay

  section "Data to rescue: candidate locations (sizes)"
  for d in \
    "$HOME/.cache/huggingface" \
    "$HOME/.cache/nim" \
    "$HOME/.cache/vllm" \
    "$HOME/.ollama" \
    /usr/share/ollama/.ollama \
    "$HOME/.nvwb" \
    "$HOME/workspace" \
    "$HOME/.ssh" \
    "$HOME/.config"; do
    [ -e "$d" ] && probe du -sh "$d"
  done
  # -n: fail at once over SSH, where sudo has no terminal for a password.
  probe sudo -n du -xsh /var/lib/docker
  probe du -xh --max-depth=1 "$HOME"
  probe sudo -n du -xh --max-depth=2 /home
  probe docker images --format '{{.Repository}}:{{.Tag}} {{.Size}}'
  probe docker ps -a --format '{{.Names}} {{.Image}} {{.Status}}'
  probe ls "$HOME/.cache/huggingface/hub"
} > "$out"

printf 'Wrote %s\n' "$out"
