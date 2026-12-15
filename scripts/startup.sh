#!/usr/bin/env bash

# Run at Hyprland startup by the setup's ~/.config/hypr/autoscroll.lua. Loads the
# plugin with hyprpm and restores its saved state. Omarchy updates do not
# rebuild hyprpm plugins, so after a Hyprland update the plugin stays unloaded
# until `hyprpm update` runs. That needs sudo, which a login hook cannot ask
# for, so the notification offers to run the fix in a terminal instead.

set -uo pipefail

readonly PLUGIN_NAME="hypr-autoscroll"
readonly SENSITIVITY="${1:-}"
readonly CONFIG_ROOT="${HOME}/.config/hypr"
readonly TUNING_FILE="${CONFIG_ROOT}/autoscroll-tuning"
readonly SENSITIVITY_FILE="${CONFIG_ROOT}/autoscroll-sensitivity"
readonly STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/hypr-autoscroll"
readonly LAST_MODE_FILE="${STATE_DIR}/last-mode"
readonly SCRIPT_DIR="$(cd -- "${BASH_SOURCE[0]%/*}" && pwd)"
readonly REBUILD_COMMAND="bash '${SCRIPT_DIR}/setup-omarchy.sh'"

read_setting() {
    local file="$1" key="$2" fallback="$3" value=""
    if [[ -r "$file" ]]; then
        value="$(awk -F= -v key="$key" '
            /^[[:space:]]*#/ { next }
            {
                name = $1
                gsub(/[[:space:]]/, "", name)
                if (name == key) {
                    value = $2
                    gsub(/[[:space:]]/, "", value)
                    print value
                    exit
                }
            }
        ' "$file")"
    fi
    printf '%s\n' "${value:-$fallback}"
}

saved_sensitivity() {
    [[ -r "$SENSITIVITY_FILE" ]] || return 0
    awk '/^[0-9]+([.][0-9]+)?$/ { print; exit }' "$SENSITIVITY_FILE"
}

saved_mode() {
    local mode=""
    [[ -r "$LAST_MODE_FILE" ]] && mode="$(head -n 1 "$LAST_MODE_FILE" 2>/dev/null || true)"
    case "$mode" in
        on | off) printf '%s\n' "$mode" ;;
        *) printf 'off\n' ;;
    esac
}

startup_mode() {
    case "$(read_setting "$TUNING_FILE" startup last)" in
        always-on) printf 'on\n' ;;
        always-off) printf 'off\n' ;;
        *) saved_mode ;;
    esac
}

# The managed Hyprland config reads the same file at login. Re-apply the
# values anyway so tuning survives even when the installed config template
# predates it. Older plugins reject these commands; that is harmless.
apply_tuning() {
    local dead_zone acceleration
    dead_zone="$(read_setting "$TUNING_FILE" dead_zone "")"
    acceleration="$(read_setting "$TUNING_FILE" acceleration "")"
    if [[ -n "$dead_zone" ]]; then
        hyprctl "$PLUGIN_NAME" dead-zone "$dead_zone" >/dev/null 2>&1 || true
    fi
    if [[ -n "$acceleration" ]]; then
        hyprctl "$PLUGIN_NAME" acceleration "$acceleration" >/dev/null 2>&1 || true
    fi
}

# Open a terminal that runs the fix, where sudo can ask for a password.
run_in_terminal() {
    local command="$1"

    if command -v omarchy-launch-floating-terminal-with-presentation >/dev/null 2>&1; then
        omarchy-launch-floating-terminal-with-presentation "$command"
    elif command -v xdg-terminal-exec >/dev/null 2>&1; then
        xdg-terminal-exec bash -c "${command}; printf '\nPress Enter to close.'; read -r"
    fi
}

# Show the problem; clicking the notification or its button runs the fix.
# The glyph is the bar widget's mouse icon (U+F037D), drawn by Omarchy's shell.
notify_with_fix() {
    local title="$1" body="$2" command="$3" action

    command -v notify-send >/dev/null 2>&1 || return 0
    action="$(notify-send --app-name="Hypr Autoscroll" --hint=string:omarchy-glyph:󰍽 --urgency=critical \
        --action=default="Rebuild now" --action=rebuild="Rebuild now" --wait \
        "$title" "${body} Click to run: ${command//&/&amp;}" 2>/dev/null)" || return 0

    case "$action" in
        default | rebuild) run_in_terminal "$command" ;;
    esac
}

plugin_loaded() {
    hyprctl plugin list 2>/dev/null | grep -Fq "Plugin ${PLUGIN_NAME} by"
}

if ! command -v hyprpm >/dev/null 2>&1; then
    notify_with_fix "Hypr Autoscroll is not loaded" "hyprpm is not installed." \
        "omarchy pkg add hyprpm && ${REBUILD_COMMAND}"
    exit 1
fi

reload_output="$(hyprpm reload 2>&1)"

if plugin_loaded; then
    hyprctl "$PLUGIN_NAME" "$(startup_mode)" >/dev/null
    apply_tuning

    sensitivity="${SENSITIVITY:-$(saved_sensitivity)}"
    if [[ -n "$sensitivity" ]]; then
        hyprctl "$PLUGIN_NAME" sensitivity "$sensitivity" >/dev/null
    fi
    exit 0
fi

if grep -Eqi 'not up-to-date|mismatch' <<<"$reload_output"; then
    notify_with_fix "Hypr Autoscroll needs a rebuild" \
        "Hyprland was updated, so the plugin has to be rebuilt for it." "$REBUILD_COMMAND"
else
    notify_with_fix "Hypr Autoscroll is not loaded" "hyprpm could not load the plugin." "$REBUILD_COMMAND"
fi
exit 1
