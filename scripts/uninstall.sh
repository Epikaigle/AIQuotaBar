#!/usr/bin/env bash
set -euo pipefail

INSTALL_DIR="$HOME/Library/Application Support/AIQuotaBar"
AGENT_LABEL="com.epikaigle.aiquotabar"
PLIST_PATH="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
GUI_DOMAIN="gui/$(id -u)"

echo "==> Stopping LaunchAgent ($AGENT_LABEL)..."
launchctl bootout "$GUI_DOMAIN/$AGENT_LABEL" >/dev/null 2>&1 || true

if [[ -f "$PLIST_PATH" ]]; then
    rm -f "$PLIST_PATH"
    echo "    Removed $PLIST_PATH"
fi

if [[ -d "$INSTALL_DIR" ]]; then
    rm -rf "$INSTALL_DIR"
    echo "    Removed $INSTALL_DIR"
fi

echo "AIQuotaBar has been uninstalled."
