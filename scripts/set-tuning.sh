#!/usr/bin/env bash

# Save one tuning value and apply it to the running plugin.
#
#   set-tuning.sh dead_zone 20
#   set-tuning.sh acceleration 0.8
#   set-tuning.sh startup last|always-on|always-off
#   set-tuning.sh theme_icon true|false
#
# Values are written to ~/.config/hypr/autoscroll-tuning, which the managed
# Hyprland config reads at login. Newer plugins accept the value through
# `hyprctl hypr-autoscroll dead-zone/acceleration` for an instant change;
# older plugins fall back to `hyprctl reload` after the file is updated.

set -euo pipefail

readonly CONFIG_ROOT="${HOME}/.config/hypr"
readonly TUNING_FILE="${CONFIG_ROOT}/autoscroll-tuning"
readonly MANAGED_MARKER="# Managed by hypr-autoscroll"
readonly STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/hypr-autoscroll"
readonly LAST_MODE_FILE="${STATE_DIR}/last-mode"

temporary_file=""
cleanup() {
    [[ -z "$temporary_file" || ! -e "$temporary_file" ]] || rm -f -- "$temporary_file"
}
trap cleanup EXIT

fail() {
    printf 'hypr-autoscroll tuning: %s\n' "$*" >&2
    exit 1
}

[[ $# -eq 2 ]] || fail "expected a setting name and a value"

key="$1"
raw="$2"

case "$key" in
    dead_zone | acceleration | startup | theme_icon) ;;
    *) fail "unknown setting: ${key} (expected dead_zone, acceleration, startup, or theme_icon)" ;;
esac

# The legacy plugin only accepts 0.5–3.0 acceleration. Ask the running plugin
# for its limits so the file never stores a value it would clamp away.
status="$(hyprctl -j hypr-autoscroll 2>/dev/null || true)"
if jq -e '.available == true and (.limits | type == "object")' >/dev/null 2>&1 <<<"$status"; then
    dead_zone_min="$(jq -r '.limits.deadZone[0] // 0' <<<"$status")"
    dead_zone_max="$(jq -r '.limits.deadZone[1] // 200' <<<"$status")"
    acceleration_min="$(jq -r '.limits.acceleration[0] // 0.5' <<<"$status")"
    acceleration_max="$(jq -r '.limits.acceleration[1] // 3' <<<"$status")"
else
    dead_zone_min="0"
    dead_zone_max="200"
    acceleration_min="0.5"
    acceleration_max="3"
fi

in_range() {
    awk -v v="$1" -v lo="$2" -v hi="$3" 'BEGIN { exit !(v + 0 >= lo && v + 0 <= hi) }'
}

case "$key" in
    dead_zone)
        [[ "$raw" =~ ^[0-9]+([.][0-9]+)?$ ]] || fail "dead_zone must be a number"
        in_range "$raw" "$dead_zone_min" "$dead_zone_max" ||
            fail "dead_zone must be between ${dead_zone_min} and ${dead_zone_max}"
        value="$(awk -v v="$raw" 'BEGIN { printf "%.1f", v }')"
        ;;
    acceleration)
        [[ "$raw" =~ ^[0-9]+([.][0-9]+)?$ ]] || fail "acceleration must be a number"
        in_range "$raw" "$acceleration_min" "$acceleration_max" ||
            fail "acceleration must be between ${acceleration_min} and ${acceleration_max}"
        value="$(awk -v v="$raw" 'BEGIN { printf "%.3f", v }')"
        ;;
    startup)
        case "$raw" in
            always-on | always-off | last) value="$raw" ;;
            *) fail "startup must be always-on, always-off, or last" ;;
        esac
        ;;
    theme_icon)
        case "$raw" in
            true | false) value="$raw" ;;
            *) fail "theme_icon must be true or false" ;;
        esac
        ;;
esac

mkdir -p -- "$CONFIG_ROOT"

if [[ -e "$TUNING_FILE" ]] && ! grep -Fxq "$MANAGED_MARKER" "$TUNING_FILE"; then
    fail "refusing to overwrite unmanaged file: ${TUNING_FILE}"
fi

temporary_file="$(mktemp "${TUNING_FILE}.tmp.XXXXXX")"
if [[ -e "$TUNING_FILE" ]]; then
    awk -v key="$key" -v value="$value" '
        BEGIN { written = 0 }
        /^[[:space:]]*#/ { print; next }
        {
            name = $0
            sub(/=.*/, "", name)
            gsub(/[[:space:]]/, "", name)
            if (name == key) {
                if (!written) {
                    print key "=" value
                    written = 1
                }
                next
            }
            print
        }
        END { if (!written) print key "=" value }
    ' "$TUNING_FILE" >"$temporary_file"
else
    printf '%s\n%s=%s\n' "$MANAGED_MARKER" "$key" "$value" >"$temporary_file"
fi
install -m 0644 "$temporary_file" "$TUNING_FILE"
rm -f -- "$temporary_file"
temporary_file=""

# The icon preference belongs to the bar widget only, so it does not touch the
# running plugin.
if [[ "$key" == "theme_icon" ]]; then
    exit 0
fi

if [[ "$key" == "startup" ]]; then
    # Switching to "last session" should start from whatever is on now.
    if [[ "$value" == "last" ]]; then
        current_mode="$(hyprctl -j hypr-autoscroll 2>/dev/null |
            jq -r 'if .middleModeEnabled then "on" else "off" end' 2>/dev/null || true)"
        if [[ "$current_mode" == "on" || "$current_mode" == "off" ]]; then
            mkdir -p -- "$STATE_DIR"
            printf '%s\n' "$current_mode" >"$LAST_MODE_FILE"
        fi
    fi
    exit 0
fi

# Try the instant runtime setter first. If the installed plugin predates it,
# reload Hyprland so the managed config re-reads the tuning file instead.
case "$key" in
    dead_zone) command_key="dead-zone" ;;
    *) command_key="$key" ;;
esac
apply_output="$(hyprctl -j hypr-autoscroll "$command_key" "$value" 2>&1)" || apply_output=""
if ! jq -e '.available == true' >/dev/null 2>&1 <<<"$apply_output"; then
    hyprctl reload >/dev/null 2>&1 || fail "could not apply ${key}; is Hyprland running?"
fi
