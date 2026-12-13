#!/usr/bin/env bash

set -euo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly PROJECT_ROOT
TEST_ROOT="$(mktemp -d)"
readonly TEST_ROOT
readonly TEST_HOME="${TEST_ROOT}/home"
readonly MOCK_BIN="${TEST_ROOT}/bin"
readonly MOCK_LOG="${TEST_ROOT}/hyprctl.log"
readonly TUNING_FILE="${TEST_HOME}/.config/hypr/autoscroll-tuning"

cleanup() {
    rm -rf -- "$TEST_ROOT"
}
trap cleanup EXIT

fail() {
    printf 'tuning test failed: %s\n' "$*" >&2
    exit 1
}

mkdir -p "$MOCK_BIN" "$TEST_HOME/.config/hypr"

# hyprctl echoes the status in MOCK_STATUS and records the arguments.
cat >"$MOCK_BIN/hyprctl" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$MOCK_LOG"
if [[ -n "${MOCK_STATUS:-}" ]]; then
    printf '%s\n' "$MOCK_STATUS"
else
    printf '{}\n'
fi
MOCK
chmod +x "$MOCK_BIN/hyprctl"

export MOCK_LOG
old_status='{"available":true,"enabled":true,"middleModeEnabled":true,"active":false,"sensitivity":4.0}'
new_status='{"available":true,"enabled":true,"middleModeEnabled":true,"active":false,"sensitivity":4.0,"deadZone":33.0,"acceleration":1.5,"limits":{"sensitivity":[0.1,100],"deadZone":[0,200],"acceleration":[0.1,8]}}'

run_set() {
    env HOME="$TEST_HOME" PATH="${MOCK_BIN}:${PATH}" MOCK_LOG="$MOCK_LOG" MOCK_STATUS="${MOCK_STATUS:-$old_status}" \
        bash "$PROJECT_ROOT/scripts/set-tuning.sh" "$@"
}

run_get() {
    env HOME="$TEST_HOME" PATH="${MOCK_BIN}:${PATH}" MOCK_LOG="$MOCK_LOG" MOCK_STATUS="${MOCK_STATUS:-$old_status}" \
        bash "$PROJECT_ROOT/scripts/get-tuning.sh"
}

run_set dead_zone 20 >/dev/null

grep -Fxq '# Managed by hypr-autoscroll' "$TUNING_FILE" || fail "managed marker was not written"
grep -Fxq 'dead_zone=20.0' "$TUNING_FILE" || fail "dead zone was not stored"
grep -Fxq -- '-j hypr-autoscroll dead-zone 20.0' "$MOCK_LOG" || fail "dead zone was not applied to the plugin"

run_set acceleration 2.5 >/dev/null
grep -Fxq 'dead_zone=20.0' "$TUNING_FILE" || fail "updating acceleration dropped the dead zone"
grep -Fxq 'acceleration=2.500' "$TUNING_FILE" || fail "acceleration was not stored"
grep -Fxq -- '-j hypr-autoscroll acceleration 2.500' "$MOCK_LOG" || fail "acceleration was not applied"

run_set startup always-on >/dev/null
grep -Fxq 'startup=always-on' "$TUNING_FILE" || fail "startup mode was not stored"
! grep -Fq -- 'hypr-autoscroll startup' "$MOCK_LOG" || fail "startup was sent to the plugin"

run_set startup last >/dev/null
grep -Fxq 'startup=last' "$TUNING_FILE" || fail "startup last was not stored"

if run_set dead_zone 300 >/dev/null 2>&1; then
    fail "an out-of-range dead zone was accepted"
fi
if run_set acceleration 9 >/dev/null 2>&1; then
    fail "an out-of-range acceleration was accepted"
fi
if run_set startup sometimes >/dev/null 2>&1; then
    fail "an unknown startup mode was accepted"
fi
if run_set theme_icon maybe >/dev/null 2>&1; then
    fail "an unknown theme icon value was accepted"
fi

# Old plugins have no limits and reject the new commands, so the setter falls
# back to hyprctl reload and the reader uses the legacy ranges.
MOCK_STATUS="$old_status" run_set dead_zone 20 >/dev/null
: >"$MOCK_LOG"
cat >"$MOCK_BIN/hyprctl" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$MOCK_LOG"
if [[ "$*" == "-j hypr-autoscroll dead-zone "* ]]; then
    exit 1
fi
if [[ -n "${MOCK_STATUS:-}" ]]; then
    printf '%s\n' "$MOCK_STATUS"
else
    printf '{}\n'
fi
MOCK
chmod +x "$MOCK_BIN/hyprctl"

MOCK_STATUS="$old_status" run_set dead_zone 25 >/dev/null || fail "legacy fallback failed"
grep -Fxq 'reload' "$MOCK_LOG" || fail "legacy plugin did not trigger a reload"

legacy_tuning="$(MOCK_STATUS="$old_status" run_get)"
jq -e '.deadZone == 25' >/dev/null <<<"$legacy_tuning" || fail "legacy dead zone was not read from the file"
jq -e '.startup == "last"' >/dev/null <<<"$legacy_tuning" || fail "legacy startup default was not last"
jq -e '.themeIcon == true' >/dev/null <<<"$legacy_tuning" || fail "legacy theme icon default was not true"
jq -e '.limits.acceleration[1] == 3' >/dev/null <<<"$legacy_tuning" ||
    fail "legacy acceleration range was not reported"

modern_tuning="$(MOCK_STATUS="$new_status" run_get)"
jq -e '.deadZone == 33' >/dev/null <<<"$modern_tuning" || fail "runtime dead zone was not read"
jq -e '.acceleration == 1.5' >/dev/null <<<"$modern_tuning" || fail "runtime acceleration was not read"
jq -e '.limits.acceleration[1] == 8' >/dev/null <<<"$modern_tuning" ||
    fail "plugin acceleration range was not reported"

# The icon preference is a widget setting, so it is stored but never sent to
# the plugin and does not trigger a reload.
: >"$MOCK_LOG"
run_set theme_icon false >/dev/null
grep -Fxq 'theme_icon=false' "$TUNING_FILE" || fail "theme icon preference was not stored"
jq -e '.themeIcon == false' >/dev/null <<<"$(MOCK_STATUS="$new_status" run_get)" ||
    fail "theme icon preference was not read back"
! grep -Fxq 'reload' "$MOCK_LOG" || fail "theme icon preference triggered a reload"
! grep -Fq 'hypr-autoscroll theme_icon' "$MOCK_LOG" || fail "theme icon preference was sent to the plugin"

printf 'Tuning tests passed\n'
