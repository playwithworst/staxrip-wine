#!/usr/bin/env bash
# Smoke test: fresh data dir, first-start setup (downloads for the web variant, .NET 4.8),
# StaxRip main window must appear.
#   tests/smoke-test.sh <StaxRip.AppDir | StaxRip-*.AppImage> [timeout seconds]
# Needs Xvfb + xdotool when no display is available.
set -euo pipefail
TARGET="$(readlink -f "$1")"; TIMEOUT="${2:-2400}"
[ -d "$TARGET" ] && RUN="$TARGET/AppRun" || RUN="$TARGET"

export STAXRIP_ACCEPT_LICENSES=1
export STAXRIP_DATA="$(mktemp -d "${TMPDIR:-/tmp}/staxrip-smoke.XXXXXX")"
XVFB_PID=""
if [ -z "${DISPLAY:-}" ]; then
    export DISPLAY=:87
    Xvfb "$DISPLAY" -screen 0 1600x1000x24 >/dev/null 2>&1 & XVFB_PID=$!
    sleep 1
fi
cleanup() {
    "$RUN" --kill >/dev/null 2>&1 || true
    [ -n "$XVFB_PID" ] && kill "$XVFB_PID" 2>/dev/null || true
    rm -rf "$STAXRIP_DATA" "$STAXRIP_DATA.log"
}
trap cleanup EXIT

"$RUN" >"$STAXRIP_DATA.log" 2>&1 &
RUN_PID=$!
end=$((SECONDS + TIMEOUT))
until xdotool search --name '^StaxRip v' >/dev/null 2>&1; do
    if [ $SECONDS -ge $end ] || ! kill -0 "$RUN_PID" 2>/dev/null || grep -q "ERROR:" "$STAXRIP_DATA/launcher.log" 2>/dev/null; then
        echo "FAIL: StaxRip window did not appear"; cat "$STAXRIP_DATA.log"
        pkill -f "zenity --error" 2>/dev/null; exit 1
    fi
    sleep 5
done
echo "OK: $(xdotool search --name '^StaxRip v' getwindowname | head -1) is running"
"$RUN" --wine taskkill /im StaxRip.exe >/dev/null 2>&1 || true
