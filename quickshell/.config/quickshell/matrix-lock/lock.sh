#!/usr/bin/env bash
# Lock the session with matrix-lock. If it hasn't confirmed the lock within
# 3s (QML error, crash, missing module), kill it and fall back to hyprlock —
# so pressing "lock" always ends up locked. Set MATRIX_LOCK=0 to always use hyprlock.
MATRIX_LOCK=1

if [ "$MATRIX_LOCK" != 1 ]; then
    pgrep -x hyprlock >/dev/null || exec hyprlock
    exit 0
fi

is_locked() { [ "$(qs -c matrix-lock ipc call lock isLocked 2>/dev/null)" = "true" ]; }

is_locked && exit 0                       # already locked
pgrep -f "qs -c matrix-lock( |$)" >/dev/null || qs -c matrix-lock -d >/dev/null 2>&1

for _ in $(seq 30); do
    sleep 0.1
    is_locked && exit 0
done

qs kill -c matrix-lock >/dev/null 2>&1
exec hyprlock
