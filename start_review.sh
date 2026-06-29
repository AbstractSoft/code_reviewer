#!/bin/bash
# start_review.sh – starts llama-server-mtp.sh, waits for it to be ready,
#                   then runs opencode. Handles stale server processes cleanly.

set -uo pipefail

LLAMA_SERVER_SCRIPT="/Volumes/Macintosh HD2/AI/llama-server-mtp.sh"
SERVER_HOST="127.0.0.1"
SERVER_PORT="8080"
PID_FILE="/tmp/llama-server.pid"
READY_TIMEOUT=120   # seconds to wait for the server to become reachable

# ── Sanity check ──────────────────────────────────────────────────────────
[[ -x "$LLAMA_SERVER_SCRIPT" ]] || {
    echo "❌ Server script not found or not executable: $LLAMA_SERVER_SCRIPT"
    exit 1
}

# ── Cleanup ───────────────────────────────────────────────────────────────
cleanup() {
    if [[ -f "$PID_FILE" ]]; then
        local pid
        pid=$(cat "$PID_FILE")
        echo ""
        echo "🛑 Shutting down llama-server (PID $pid)..."
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
        rm -f "$PID_FILE"
        echo "✅ Server stopped."
    fi
    exit 0
}
trap cleanup EXIT INT TERM HUP

# ── Check if server is already running and healthy ────────────────────────
# If a healthy server is already on the port, reuse it instead of launching
# a new one (avoids the double-bind error when re-running start_review.sh).
if curl -sf "http://${SERVER_HOST}:${SERVER_PORT}/health" | grep -q '"status":"ok"'; then
    echo "✅ llama-server already running and healthy on ${SERVER_HOST}:${SERVER_PORT} — reusing it."
    # Record its PID so cleanup can stop it on exit
    EXISTING_PID=$(lsof -ti :"$SERVER_PORT" 2>/dev/null | head -1)
    [[ -n "$EXISTING_PID" ]] && echo "$EXISTING_PID" > "$PID_FILE"
else
    # ── Start server ──────────────────────────────────────────────────────
    echo "🚀 Launching llama-server..."
    "$LLAMA_SERVER_SCRIPT" &
    SERVER_PID=$!
    echo "$SERVER_PID" > "$PID_FILE"

    # ── Wait until HTTP endpoint responds ─────────────────────────────────
    echo "⏳ Waiting for llama-server to become ready on ${SERVER_HOST}:${SERVER_PORT}..."
    elapsed=0
    until curl -sf "http://${SERVER_HOST}:${SERVER_PORT}/health" | grep -q '"status":"ok"'; do
        if ! kill -0 "$SERVER_PID" 2>/dev/null; then
            echo "❌ llama-server process exited unexpectedly."
            exit 1
        fi
        if (( elapsed >= READY_TIMEOUT )); then
            echo "❌ Timed out waiting for llama-server after ${READY_TIMEOUT}s."
            exit 1
        fi
        sleep 2
        (( elapsed += 2 ))
    done
    echo "✅ llama-server is ready (${elapsed}s)."
fi

# ── Run the main application ──────────────────────────────────────────────
opencode

# cleanup called automatically via EXIT trap