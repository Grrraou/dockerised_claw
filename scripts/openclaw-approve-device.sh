#!/usr/bin/env bash
# Approve a pending OpenClaw device by moving its entry from pending.json to paired.json.
# Use when "pairing required" blocks the CLI (chicken-and-egg). Requires jq.
# Usage: ./scripts/openclaw-approve-device.sh [requestId]
# With no args: list pending. With requestId: approve that device.

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_DIR="$(cd "$SCRIPT_DIR/../config/openclaw" && pwd)"
REQUEST_ID="${1:-}"

if [ -z "$REQUEST_ID" ]; then
  echo "Pending devices (use requestId with this script to approve):"
  jq -r 'to_entries[] | "  \(.value.requestId)  \(.value.clientId)  \(.value.platform)"' "$CONFIG_DIR/devices/pending.json" 2>/dev/null || true
  echo ""
  echo "Usage: $0 <requestId>"
  echo "Example: $0 44a5f9bc-e75f-420a-8948-129553d41c00"
  exit 0
fi

PENDING="$CONFIG_DIR/devices/pending.json"
PAIRED="$CONFIG_DIR/devices/paired.json"
[ -f "$PENDING" ] || { echo "Not found: $PENDING"; exit 1; }

ENTRY=$(jq -c --arg id "$REQUEST_ID" '.[$id] // empty' "$PENDING")
[ -n "$ENTRY" ] || { echo "RequestId not found in pending: $REQUEST_ID"; exit 1; }

DEVICE_ID=$(echo "$ENTRY" | jq -r '.deviceId')
# Add to paired (keyed by deviceId)
PAIRED_NEW=$(jq -n --argjson e "$ENTRY" --arg k "$DEVICE_ID" '.[$k] = $e')
CURRENT=$(cat "$PAIRED" 2>/dev/null || echo "{}")
echo "$CURRENT" | jq --argjson add "$PAIRED_NEW" '. * $add' > "${PAIRED}.tmp" && mv "${PAIRED}.tmp" "$PAIRED"
# Remove from pending
jq -c --arg id "$REQUEST_ID" 'del(.[$id])' "$PENDING" > "${PENDING}.tmp" && mv "${PENDING}.tmp" "$PENDING"
echo "Approved device $REQUEST_ID ($DEVICE_ID). Restart the gateway: make openclaw-restart"