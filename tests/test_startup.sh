#!/usr/bin/env bash

set -euo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_ROOT
TEST_ROOT="$(mktemp -d)"
readonly TEST_ROOT
readonly TEST_HOME="${TEST_ROOT}/home"
readonly MOCK_BIN="${TEST_ROOT}/bin"
readonly NOTIFY_LOG="${TEST_ROOT}/notifications.log"
readonly HYPRCTL_LOG="${TEST_ROOT}/hyprctl.log"
readonly TERMINAL_LOG="${TEST_ROOT}/terminal.log"

cleanup() {
    rm -rf -- "$TEST_ROOT"
}

trap cleanup EXIT

fail() {
    printf 'startup test failed: %s\n' "$*" >&2
    exit 1
}

mkdir -p "$MOCK_BIN" "$TEST_HOME/.config/hypr"

# notify-send prints MOCK_ACTION, as if the person clicked that action.
cat >"$MOCK_BIN/notify-send" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$NOTIFY_LOG"
[[ -z "${MOCK_ACTION:-}" ]] || printf '%s\n' "$MOCK_ACTION"
MOCK

cat >"$MOCK_BIN/omarchy-launch-floating-terminal-with-presentation" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$TERMINAL_LOG"
MOCK

# hyprpm reload prints MOCK_RELOAD_OUTPUT and "loads" the plugin when MOCK_LOADS=1.
cat >"$MOCK_BIN/hyprpm" <<'MOCK'
#!/usr/bin/env bash
[[ "$1" == reload ]] || exit 2
printf '%s\n' "${MOCK_RELOAD_OUTPUT:-}"
[[ "${MOCK_LOADS:-0}" == 1 ]] && touch "$MOCK_STATE"
exit 0
MOCK

cat >"$MOCK_BIN/hyprctl" <<'MOCK'
#!/usr/bin/env bash
if [[ "$1 $2" == "plugin list" ]]; then
    printf 'Plugin hyprbars by Vaxry:\n'
    [[ -e "$MOCK_STATE" ]] && printf 'Plugin hypr-autoscroll by hypr-autoscroll contributors:\n'
    exit 0
fi
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
MOCK

chmod +x "$MOCK_BIN"/*

# run_startup PATH LOADS RELOAD_OUTPUT [CLICKED_ACTION]
run_startup() {
    rm -f -- "$TEST_ROOT/loaded"
    : >"$NOTIFY_LOG"
    : >"$HYPRCTL_LOG"
    : >"$TERMINAL_LOG"
    env -u XDG_STATE_HOME HOME="$TEST_HOME" PATH="$1" NOTIFY_LOG="$NOTIFY_LOG" HYPRCTL_LOG="$HYPRCTL_LOG" TERMINAL_LOG="$TERMINAL_LOG" \
        MOCK_STATE="$TEST_ROOT/loaded" MOCK_LOADS="$2" MOCK_RELOAD_OUTPUT="$3" MOCK_ACTION="${4:-}" \
        bash "$PROJECT_ROOT/scripts/startup.sh" 0.50
}

path="${MOCK_BIN}:${PATH}"

# Loads normally: restore state, no notification.
run_startup "$path" 1 "" || fail "exited with an error after a successful load"
[[ ! -s "$NOTIFY_LOG" ]] || fail "notified after a successful load"
grep -Fxq 'hypr-autoscroll off' "$HYPRCTL_LOG" || fail "did not reset middle-button mode"
grep -Fxq 'hypr-autoscroll sensitivity 0.50' "$HYPRCTL_LOG" || fail "did not restore the saved sensitivity"

# Startup mode and tuning come from the managed settings file.
tuning="$TEST_HOME/.config/hypr/autoscroll-tuning"
state_dir="$TEST_HOME/.local/state/hypr-autoscroll"
mkdir -p "$state_dir"

printf '# Managed by hypr-autoscroll\ndead_zone=20.0\nacceleration=0.8\nstartup=always-on\n' >"$tuning"
run_startup "$path" 1 "" || fail "exited after loading with tuning settings"
grep -Fxq 'hypr-autoscroll on' "$HYPRCTL_LOG" || fail "always-on did not enable middle mode"
grep -Fxq 'hypr-autoscroll dead-zone 20.0' "$HYPRCTL_LOG" || fail "dead zone was not applied"
grep -Fxq 'hypr-autoscroll acceleration 0.8' "$HYPRCTL_LOG" || fail "acceleration was not applied"

printf '# Managed by hypr-autoscroll\ndead_zone=20.0\nacceleration=0.8\nstartup=last\n' >"$tuning"
printf 'off\n' >"$state_dir/last-mode"
run_startup "$path" 1 "" || fail "exited after loading the last mode"
grep -Fxq 'hypr-autoscroll off' "$HYPRCTL_LOG" || fail "last mode did not restore the saved mode"
rm -f -- "$tuning"
rm -rf -- "$state_dir"

# Hyprland was updated: hyprpm refuses the stale build.
if run_startup "$path" 0 "✖ headers are not up-to-date, please run hyprpm update."; then
    fail "reported success when the plugin did not load"
fi
grep -Fq 'needs a rebuild' "$NOTIFY_LOG" || fail "did not explain that Hyprland was updated"
grep -Fq 'setup-omarchy.sh' "$NOTIFY_LOG" || fail "did not give the rebuild command"
grep -Fq -- '--action=default=' "$NOTIFY_LOG" || fail "clicking the notification does nothing"
[[ ! -s "$HYPRCTL_LOG" ]] || fail "sent plugin commands while it was unloaded"
[[ ! -s "$TERMINAL_LOG" ]] || fail "opened a terminal although the notification was dismissed"

# Clicking the notification, or its button, runs the rebuild in a terminal.
for action in default rebuild; do
    run_startup "$path" 0 "✖ headers are not up-to-date" "$action" || true
    grep -Fq 'setup-omarchy.sh' "$TERMINAL_LOG" ||
        fail "the ${action} action did not open a terminal running setup"
done

# Some other load failure.
if run_startup "$path" 0 "✖ something else went wrong"; then
    fail "reported success when the plugin did not load"
fi
grep -Fq 'could not load the plugin' "$NOTIFY_LOG" || fail "did not report a generic load failure"

# hyprpm is not installed.
restricted_bin="${TEST_ROOT}/restricted"
mkdir -p "$restricted_bin"
ln -s "$MOCK_BIN/notify-send" "$MOCK_BIN/hyprctl" \
    "$MOCK_BIN/omarchy-launch-floating-terminal-with-presentation" "$restricted_bin/"
ln -s "$(command -v grep)" "$restricted_bin/grep"
ln -s "$(command -v bash)" "$restricted_bin/bash"
if run_startup "$restricted_bin" 0 ""; then
    fail "reported success without hyprpm"
fi
grep -Fq 'omarchy pkg add hyprpm' "$NOTIFY_LOG" || fail "did not suggest installing hyprpm"
grep -Fq 'setup-omarchy.sh' "$NOTIFY_LOG" || fail "did not suggest running setup after install"
run_startup "$restricted_bin" 0 "" default || true
grep -Fq 'omarchy pkg add hyprpm &&' "$TERMINAL_LOG" ||
    fail "clicking did not install hyprpm and rebuild in a terminal"
grep -Fq 'setup-omarchy.sh' "$TERMINAL_LOG" ||
    fail "clicking did not run setup after installing hyprpm"

printf 'Startup tests passed\n'
