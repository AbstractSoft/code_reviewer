#!/bin/bash
# start_review.sh – works with existing llama-server.sh that backgrounds the server

set -euo pipefail

SERVER_SCRIPT="./llama-server.sh"
PID_FILE="/tmp/llama-server.pid"

# Cleanup function
cleanup() {
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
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

# Start the server and capture its PID
# We assume llama-server.sh prints the PID as the last line of its output.
# Example: your script might have: echo $! or echo $SERVER_PID
# If not, you'll need to modify llama-server.sh to write a PID file.
"$SERVER_SCRIPT" | tee /dev/tty | grep -Eo '[0-9]+' | tail -1 > "$PID_FILE"

# Wait for the server to be ready (adjust if your server prints a "listening" message)
echo "Waiting 15 seconds for llama-server to initialise..."
sleep 15

# Run the main application
opencode

# When opencode finishes, cleanup will be called automatically