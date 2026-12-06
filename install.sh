#!/bin/bash

set -euo pipefail

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/ux8406ca-linux"
backup_dir="$state_dir/backups"
manifest_dir="$state_dir/manifest"
layout=0
brightness=0
keyboard_dock=0
fn_mode=0
rotation=0
battery_limit=0
noise_cancel=0
adaptive_lock=0
privilege_helper="${UX8406CA_PRIVILEGE_HELPER:-sudo}"

as_root() {
  "$privilege_helper" "$@"
}

usage() {
  cat <<'EOF'
Usage: ./install.sh [--layout] [--brightness] [--keyboard-dock] [--fn-mode] [--rotation] [--battery-limit] [--noise-cancel] [--adaptive-lock] [--all] [--list]

  --layout      Install the tested vertical monitor layout
  --brightness  Install independent Omarchy brightness selection
  --keyboard-dock
                Toggle eDP-2 when the pogo-pin keyboard is docked or removed
  --fn-mode     Install native Fn Lock and keyboard-backlight controls
  --rotation    Rotate and arrange both panels from the accelerometer
  --battery-limit
                Keep the battery charge limit (default 80%) across reboots
  --noise-cancel
                Add an RNNoise noise-cancelling microphone and make it default
  --adaptive-lock
                Lock when the camera sees nobody after 30 s idle (Super+Alt+A)
  --all         Install all workarounds
  --list        Show available workarounds
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --layout) layout=1 ;;
    --brightness) brightness=1 ;;
    --keyboard-dock) keyboard_dock=1 ;;
    --fn-mode) fn_mode=1 ;;
    --rotation) rotation=1 ;;
    --battery-limit) battery_limit=1 ;;
    --noise-cancel) noise_cancel=1 ;;
    --adaptive-lock) adaptive_lock=1 ;;
    --all) layout=1; brightness=1; keyboard_dock=1; fn_mode=1; rotation=1; battery_limit=1; noise_cancel=1; adaptive_lock=1 ;;
    --list) usage; exit 0 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if (( ! layout && ! brightness && ! keyboard_dock && ! fn_mode && ! rotation && ! battery_limit && ! noise_cancel && ! adaptive_lock )); then
  usage
  exit 2
fi

mkdir -p "$backup_dir" "$manifest_dir"

install_managed_file() {
  local component="$1" source="$2" destination="$3" key="$4"
  local backup="$backup_dir/$key" absent="$backup_dir/$key.absent"
  local checksum="$manifest_dir/$key.sha256"

  mkdir -p "$(dirname "$destination")" "$(dirname "$backup")" "$(dirname "$checksum")"

  if [[ ! -e "$checksum" && ! -e "$backup" && ! -e "$absent" ]]; then
    if [[ -e "$destination" ]]; then
      printf 'Backup: %s -> %s\n' "$destination" "$backup"
      cp -a -- "$destination" "$backup"
    else
      printf 'Record originally absent: %s\n' "$destination"
      : >"$absent"
    fi
  fi

  if [[ -f "$destination" ]] && cmp -s "$source" "$destination"; then
    printf 'Unchanged: %s\n' "$destination"
  else
    if [[ -f "$checksum" && -f "$destination" ]]; then
      local expected current
      expected="$(<"$checksum")"
      current="$(sha256sum "$destination" | awk '{print $1}')"
      if [[ "$current" != "$expected" ]]; then
        printf 'Refusing to overwrite a user-modified file: %s\n' "$destination" >&2
        exit 1
      fi
    fi
    printf 'Install %s: %s\n' "$component" "$destination"
    # Replace atomically so running helpers do not fail with "Text file busy".
    cp -- "$source" "$destination.new.$$"
    mv -f -- "$destination.new.$$" "$destination"
  fi

  sha256sum "$destination" | awk '{print $1}' >"$checksum"
}

ensure_path_block() {
  local destination="$HOME/.config/hypr/hyprland.lua"
  local snippet="$repo_dir/configs/omarchy/path-precedence.lua"
  local backup="$backup_dir/hyprland.lua"

  [[ -f "$destination" ]] || { printf 'Missing Hyprland config: %s\n' "$destination" >&2; exit 1; }
  if rg -q '^-- BEGIN ux8406ca-linux PATH override$' "$destination"; then
    printf 'Unchanged: managed PATH block already exists in %s\n' "$destination"
    return
  fi
  if rg -q '^local user_bin = os.getenv\("HOME"\) \.\. "/\.local/bin"$' "$destination" &&
     rg -q '^local omarchy_bin = "/usr/share/omarchy/bin"$' "$destination"; then
    printf 'Unchanged: equivalent PATH override already exists in %s\n' "$destination"
    return
  fi
  if [[ ! -e "$backup" ]]; then
    printf 'Backup: %s -> %s\n' "$destination" "$backup"
    cp -a -- "$destination" "$backup"
  fi
  printf 'Append brightness PATH block: %s\n' "$destination"
  printf '\n' >>"$destination"
  sed -n '/^-- BEGIN ux8406ca-linux PATH override$/,/^-- END ux8406ca-linux PATH override$/p' "$snippet" >>"$destination"
}

ensure_keyboard_dock_autostart() {
  local destination="$HOME/.config/hypr/autostart.lua"
  local snippet="$repo_dir/configs/omarchy/keyboard-dock-autostart.lua"
  local backup="$backup_dir/autostart.lua"

  [[ -f "$destination" ]] || { printf 'Missing Hyprland autostart config: %s\n' "$destination" >&2; exit 1; }
  if rg -q '^-- BEGIN ux8406ca-linux keyboard-dock$' "$destination"; then
    printf 'Unchanged: keyboard-dock autostart already exists in %s\n' "$destination"
    return
  fi
  if [[ ! -e "$backup" ]]; then
    printf 'Backup: %s -> %s\n' "$destination" "$backup"
    cp -a -- "$destination" "$backup"
  fi
  printf 'Append keyboard-dock autostart: %s\n' "$destination"
  printf '\n' >>"$destination"
  sed -n '/^-- BEGIN ux8406ca-linux keyboard-dock$/,/^-- END ux8406ca-linux keyboard-dock$/p' \
    "$snippet" >>"$destination"
}

ensure_marked_autostart() {
  local component="$1" marker="$2" snippet="$3"
  local destination="${4:-$HOME/.config/hypr/autostart.lua}"
  local backup="$backup_dir/$(basename -- "$destination")"

  [[ -f "$destination" ]] || { printf 'Missing Hyprland autostart config: %s\n' "$destination" >&2; exit 1; }
  if rg -q "^-- BEGIN ux8406ca-linux ${marker}$" "$destination"; then
    printf 'Unchanged: %s autostart already exists in %s\n' "$component" "$destination"
    return
  fi
  if [[ ! -e "$backup" ]]; then
    printf 'Backup: %s -> %s\n' "$destination" "$backup"
    cp -a -- "$destination" "$backup"
  fi
  printf 'Append %s autostart: %s\n' "$component" "$destination"
  printf '\n' >>"$destination"
  sed -n "/^-- BEGIN ux8406ca-linux ${marker}$/,/^-- END ux8406ca-linux ${marker}$/p" \
    "$snippet" >>"$destination"
}

install_fn_udev_rule() {
  local source="$repo_dir/configs/udev/70-ux8406ca-fn-mode.rules"
  local destination="/etc/udev/rules.d/70-ux8406ca-fn-mode.rules"
  local backup="$backup_dir/70-ux8406ca-fn-mode.rules"
  local absent="$backup_dir/70-ux8406ca-fn-mode.rules.absent"
  local checksum="$manifest_dir/70-ux8406ca-fn-mode.rules.sha256"
  local changed=0

  if [[ -f "$destination" ]] && cmp -s "$source" "$destination"; then
    printf 'Unchanged: %s\n' "$destination"
  else
    if [[ -e "$destination" && ! -e "$backup" && ! -e "$absent" && ! -e "$checksum" ]]; then
      printf 'Backup: %s -> %s\n' "$destination" "$backup"
      cat "$destination" >"$backup"
    elif [[ ! -e "$destination" ]]; then
      : >"$absent"
    fi
    printf 'Install fn-mode device permission rule: %s\n' "$destination"
    as_root install -Dm0644 "$source" "$destination"
    changed=1
  fi
  sha256sum "$source" | awk '{print $1}' >"$checksum"
  if (( changed )); then
    as_root udevadm control --reload
    as_root udevadm trigger --subsystem-match=hidraw --action=add
  fi
}

install_boot_backlight() {
  local helper_source="$state_dir/build/ux8406ca-fn-send"
  local helper_destination="/usr/local/libexec/ux8406ca-fn-send"
  local rule_source="$repo_dir/configs/udev/72-ux8406ca-keyboard-init.rules"
  local rule_destination="/etc/udev/rules.d/72-ux8406ca-keyboard-init.rules"
  local checksum="$manifest_dir/72-ux8406ca-keyboard-init.rules.sha256"

  printf 'Install pre-login backlight helper: %s\n' "$helper_destination"
  as_root install -Dm0755 "$helper_source" "$helper_destination"
  printf 'Install pre-login backlight rule: %s\n' "$rule_destination"
  as_root install -Dm0644 "$rule_source" "$rule_destination"
  sha256sum "$rule_source" | awk '{print $1}' >"$checksum"
  as_root udevadm control --reload
}

if (( layout )); then
  install_managed_file layout "$repo_dir/configs/omarchy/monitors.lua" \
    "$HOME/.config/hypr/monitors.lua" monitors.lua
fi

if (( brightness )); then
  install_managed_file brightness "$repo_dir/scripts/omarchy-brightness-display" \
    "$HOME/.local/bin/omarchy-brightness-display" omarchy-brightness-display
  chmod 0755 "$HOME/.local/bin/omarchy-brightness-display"

  printf 'Create per-monitor backlight mappings\n'
  mkdir -p "$HOME/.local/share/omarchy-backlights/eDP-1" \
    "$HOME/.local/share/omarchy-backlights/eDP-2"
  ln -sfn /sys/class/backlight/intel_backlight \
    "$HOME/.local/share/omarchy-backlights/eDP-1/intel_backlight"
  ln -sfn /sys/class/backlight/card1-eDP-2-backlight \
    "$HOME/.local/share/omarchy-backlights/eDP-2/card1-eDP-2-backlight"
  ensure_path_block
fi

if (( keyboard_dock )); then
  install_managed_file keyboard-dock "$repo_dir/scripts/ux8406ca-keyboard-dock" \
    "$HOME/.local/bin/ux8406ca-keyboard-dock" ux8406ca-keyboard-dock
  chmod 0755 "$HOME/.local/bin/ux8406ca-keyboard-dock"
  ensure_keyboard_dock_autostart
fi

if (( fn_mode )); then
  command -v gcc >/dev/null || { printf 'Missing build dependency: gcc\n' >&2; exit 1; }
  pkg-config --exists hidapi-hidraw || { printf 'Missing build dependency: hidapi\n' >&2; exit 1; }
  mkdir -p "$state_dir/build"
  printf 'Build fn-mode HID helper\n'
  # shellcheck disable=SC2046
  gcc -std=c11 -O2 -Wall -Wextra -Werror $(pkg-config --cflags hidapi-hidraw) \
    "$repo_dir/src/ux8406ca-fn-send.c" $(pkg-config --libs hidapi-hidraw) \
    -o "$state_dir/build/ux8406ca-fn-send"
  install_managed_file fn-mode "$state_dir/build/ux8406ca-fn-send" \
    "$HOME/.local/libexec/ux8406ca-fn-send" ux8406ca-fn-send
  install_managed_file fn-mode "$repo_dir/scripts/ux8406ca-fn-mode" \
    "$HOME/.local/bin/ux8406ca-fn-mode" ux8406ca-fn-mode
  install_managed_file fn-mode "$repo_dir/scripts/ux8406ca-keyboard-backlight" \
    "$HOME/.local/bin/ux8406ca-keyboard-backlight" ux8406ca-keyboard-backlight
  chmod 0755 "$HOME/.local/libexec/ux8406ca-fn-send" \
    "$HOME/.local/bin/ux8406ca-fn-mode" "$HOME/.local/bin/ux8406ca-keyboard-backlight"
  install_fn_udev_rule
  install_boot_backlight
  ensure_marked_autostart fn-mode fn-mode "$repo_dir/configs/omarchy/fn-mode-autostart.lua"
  "$HOME/.local/bin/ux8406ca-fn-mode" apply
  "$HOME/.local/bin/ux8406ca-keyboard-backlight" apply
fi

if (( rotation )); then
  install_managed_file rotation "$repo_dir/scripts/ux8406ca-rotation"     "$HOME/.local/bin/ux8406ca-rotation" ux8406ca-rotation
  chmod 0755 "$HOME/.local/bin/ux8406ca-rotation"
  ensure_marked_autostart rotation rotation "$repo_dir/configs/omarchy/rotation-autostart.lua"
fi

if (( battery_limit )); then
  install_managed_file battery-limit "$repo_dir/scripts/ux8406ca-battery-limit" \
    "$HOME/.local/bin/ux8406ca-battery-limit" ux8406ca-battery-limit
  chmod 0755 "$HOME/.local/bin/ux8406ca-battery-limit"
  destination="/etc/udev/rules.d/71-ux8406ca-battery-limit.rules"
  if ! cmp -s "$repo_dir/configs/udev/71-ux8406ca-battery-limit.rules" "$destination" 2>/dev/null; then
    printf 'Install battery-limit rule: %s\n' "$destination"
    as_root install -Dm0644 "$repo_dir/configs/udev/71-ux8406ca-battery-limit.rules" "$destination"
    as_root udevadm control --reload
  fi
  ensure_marked_autostart battery-limit battery-limit-binding \
    "$repo_dir/configs/omarchy/battery-limit-binding.lua" "$HOME/.config/hypr/bindings.lua"
  [[ -r /etc/ux8406ca-battery-limit ]] || "$HOME/.local/bin/ux8406ca-battery-limit" 80
  as_root udevadm trigger --subsystem-match=power_supply --sysname-match=BAT0 --action=add
  "$HOME/.local/bin/ux8406ca-battery-limit" status
fi

if (( noise_cancel )); then
  [[ -f /usr/lib/ladspa/librnnoise_ladspa.so ]] || {
    printf 'Missing dependency: noise-suppression-for-voice (pacman -S noise-suppression-for-voice)\n' >&2
    exit 1
  }
  install_managed_file noise-cancel "$repo_dir/configs/pipewire/99-noise-cancel-mic.conf" \
    "$HOME/.config/pipewire/pipewire.conf.d/99-noise-cancel-mic.conf" 99-noise-cancel-mic.conf
  # Restarting PipeWire drops streams of apps already playing audio, so only
  # do it when the filtered source does not exist yet.
  pactl list short sources 2>/dev/null | grep -q rnnoise_source ||
    systemctl --user restart pipewire pipewire-pulse wireplumber
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pactl list short sources 2>/dev/null | grep -q rnnoise_source && break
    sleep 0.5
  done
  install_managed_file noise-cancel "$repo_dir/scripts/ux8406ca-noise-cancel" \
    "$HOME/.local/bin/ux8406ca-noise-cancel" ux8406ca-noise-cancel
  chmod 0755 "$HOME/.local/bin/ux8406ca-noise-cancel"
  ensure_marked_autostart noise-cancel noise-cancel-binding \
    "$repo_dir/configs/omarchy/noise-cancel-binding.lua" "$HOME/.config/hypr/bindings.lua"
  pactl set-default-source rnnoise_source && printf 'Default microphone: Noise Cancelling Mic\n'
fi

if (( adaptive_lock )); then
  command -v swayidle >/dev/null || { printf 'Missing dependency: swayidle (pacman -S swayidle)\n' >&2; exit 1; }
  /usr/bin/python3 -c 'import cv2' 2>/dev/null || {
    printf 'Missing dependency: python-opencv (pacman -S python-opencv)\n' >&2
    exit 1
  }
  install_managed_file adaptive-lock "$repo_dir/scripts/ux8406ca-adaptive-lock" \
    "$HOME/.local/bin/ux8406ca-adaptive-lock" ux8406ca-adaptive-lock
  chmod 0755 "$HOME/.local/bin/ux8406ca-adaptive-lock"
  ensure_marked_autostart adaptive-lock adaptive-lock "$repo_dir/configs/omarchy/adaptive-lock-autostart.lua"
  ensure_marked_autostart adaptive-lock adaptive-lock-binding \
    "$repo_dir/configs/omarchy/adaptive-lock-binding.lua" "$HOME/.config/hypr/bindings.lua"
  pgrep -f 'ux8406ca-adaptive-lock --watch' >/dev/null ||
    setsid -f "$HOME/.local/bin/ux8406ca-adaptive-lock" --watch >/dev/null 2>&1 </dev/null
  printf 'Adaptive lock installed (off). Turn it on with Super+Alt+A.\n'
fi

printf 'Done. Apply and validate with: hyprctl reload && hyprctl configerrors\n'
