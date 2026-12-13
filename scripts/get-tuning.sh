#!/usr/bin/env bash

# Print the persisted tuning values and the ranges the running plugin accepts,
# as one JSON object. The bar widget calls this when it opens so the sliders
# start at the user's settings even when the plugin predates the extended
# hyprctl status (deadZone/acceleration/limits).

set -euo pipefail

readonly CONFIG_ROOT="${HOME}/.config/hypr"
readonly TUNING_FILE="${CONFIG_ROOT}/autoscroll-tuning"
readonly DEFAULT_DEAD_ZONE="12.0"
readonly DEFAULT_ACCELERATION="1.075"
readonly DEFAULT_STARTUP="last"
readonly DEFAULT_THEME_ICON="true"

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

clamp_number() {
    awk -v v="$1" -v lo="$2" -v hi="$3" 'BEGIN {
        if (v !~ /^[0-9]+([.][0-9]+)?$/) v = lo
        if (v + 0 < lo) v = lo
        if (v + 0 > hi) v = hi
        printf "%.4f", v
    }'
}

status="$(hyprctl -j hypr-autoscroll 2>/dev/null || true)"

# Newer plugins report their runtime values and accepted ranges. Older ones
# only report sensitivity, so fall back to the tuning file and the old limits.
has_limits=false
if jq -e '.available == true and (.limits | type == "object")' >/dev/null 2>&1 <<<"$status"; then
    has_limits=true
fi

if [[ "$has_limits" == true ]]; then
    dead_zone_min="$(jq -r '.limits.deadZone[0] // 0' <<<"$status")"
    dead_zone_max="$(jq -r '.limits.deadZone[1] // 200' <<<"$status")"
    acceleration_min="$(jq -r '.limits.acceleration[0] // 0.5' <<<"$status")"
    acceleration_max="$(jq -r '.limits.acceleration[1] // 3' <<<"$status")"
    sensitivity_min="$(jq -r '.limits.sensitivity[0] // 0.1' <<<"$status")"
    sensitivity_max="$(jq -r '.limits.sensitivity[1] // 100' <<<"$status")"
    dead_zone="$(jq -r '.deadZone // empty' <<<"$status")"
    acceleration="$(jq -r '.acceleration // empty' <<<"$status")"
    [[ -n "$dead_zone" ]] || dead_zone="$(read_setting "$TUNING_FILE" dead_zone "$DEFAULT_DEAD_ZONE")"
    [[ -n "$acceleration" ]] || acceleration="$(read_setting "$TUNING_FILE" acceleration "$DEFAULT_ACCELERATION")"
else
    dead_zone_min="0"
    dead_zone_max="200"
    acceleration_min="0.5"
    acceleration_max="3"
    sensitivity_min="0.1"
    sensitivity_max="100"
    dead_zone="$(read_setting "$TUNING_FILE" dead_zone "$DEFAULT_DEAD_ZONE")"
    acceleration="$(read_setting "$TUNING_FILE" acceleration "$DEFAULT_ACCELERATION")"
fi

startup="$(read_setting "$TUNING_FILE" startup "$DEFAULT_STARTUP")"
case "$startup" in
    always-on | always-off | last) ;;
    *) startup="$DEFAULT_STARTUP" ;;
esac

theme_icon="$(read_setting "$TUNING_FILE" theme_icon "$DEFAULT_THEME_ICON")"
case "$theme_icon" in
    true | false) ;;
    *) theme_icon="$DEFAULT_THEME_ICON" ;;
esac

dead_zone="$(clamp_number "$dead_zone" "$dead_zone_min" "$dead_zone_max")"
acceleration="$(clamp_number "$acceleration" "$acceleration_min" "$acceleration_max")"
sensitivity_min="$(clamp_number "$sensitivity_min" 0.1 100)"
sensitivity_max="$(clamp_number "$sensitivity_max" 0.1 100)"

jq -n \
    --arg deadZone "$dead_zone" \
    --arg acceleration "$acceleration" \
    --arg startup "$startup" \
    --argjson themeIcon "$theme_icon" \
    --arg deadZoneMin "$dead_zone_min" \
    --arg deadZoneMax "$dead_zone_max" \
    --arg accelerationMin "$acceleration_min" \
    --arg accelerationMax "$acceleration_max" \
    --arg sensitivityMin "$sensitivity_min" \
    --arg sensitivityMax "$sensitivity_max" \
    '{
        deadZone: ($deadZone | tonumber),
        acceleration: ($acceleration | tonumber),
        startup: $startup,
        themeIcon: $themeIcon,
        limits: {
            deadZone: [($deadZoneMin | tonumber), ($deadZoneMax | tonumber)],
            acceleration: [($accelerationMin | tonumber), ($accelerationMax | tonumber)],
            sensitivity: [($sensitivityMin | tonumber), ($sensitivityMax | tonumber)]
        }
    }'
