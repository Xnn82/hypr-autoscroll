#!/usr/bin/env bash

# Toggle (or set) middle-button autoscroll and remember the resulting state,
# so the "last session" startup option can restore it at the next login.
# Prints the plugin's status JSON, which is what the bar widget expects.

set -euo pipefail

readonly PLUGIN_NAME="hypr-autoscroll"
readonly STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/hypr-autoscroll"
readonly LAST_MODE_FILE="${STATE_DIR}/last-mode"

action="${1:-toggle}"
case "$action" in
    toggle | on | off) ;;
    *)
        printf 'hypr-autoscroll toggle: expected toggle, on, or off\n' >&2
        exit 1
        ;;
esac

status="$(hyprctl -j "$PLUGIN_NAME" "$action")"

if jq -e '.available == true' >/dev/null 2>&1 <<<"$status"; then
    mode="$(jq -r 'if .middleModeEnabled then "on" else "off" end' <<<"$status")"
    mkdir -p -- "$STATE_DIR"
    temporary_file="$(mktemp "${LAST_MODE_FILE}.tmp.XXXXXX")"
    printf '%s\n' "$mode" >"$temporary_file"
    install -m 0644 "$temporary_file" "$LAST_MODE_FILE"
    rm -f -- "$temporary_file"
fi

printf '%s\n' "$status"
