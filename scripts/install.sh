#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SOURCE_FILE="$REPO_DIR/Sources/main.swift"

INSTALL_DIR="$HOME/Library/Application Support/AIQuotaBar"
BINARY_PATH="$INSTALL_DIR/aiquotabar"
TMP_BINARY_PATH="$INSTALL_DIR/aiquotabar.new"

LAUNCH_AGENTS_DIR="$HOME/Library/LaunchAgents"
AGENT_LABEL="com.epikaigle.aiquotabar"
PLIST_PATH="$LAUNCH_AGENTS_DIR/$AGENT_LABEL.plist"
GUI_DOMAIN="gui/$(id -u)"

echo "==> Checking prerequisites..."
if ! command -v swiftc >/dev/null 2>&1; then
    echo "Error: 'swiftc' was not found." >&2
    echo "Install Xcode Command Line Tools first: xcode-select --install" >&2
    exit 1
fi

if [[ ! -f "$SOURCE_FILE" ]]; then
    echo "Error: Source file not found at $SOURCE_FILE" >&2
    exit 1
fi

mkdir -p "$INSTALL_DIR" "$LAUNCH_AGENTS_DIR"

echo "==> Compiling AIQuotaBar..."
swiftc -O "$SOURCE_FILE" -o "$TMP_BINARY_PATH"
mv "$TMP_BINARY_PATH" "$BINARY_PATH"
chmod +x "$BINARY_PATH"
echo "    Installed binary: $BINARY_PATH"

echo "==> Writing LaunchAgent ($PLIST_PATH)..."
cat > "$PLIST_PATH" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$AGENT_LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>$BINARY_PATH</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <dict>
        <key>SuccessfulExit</key>
        <false/>
    </dict>
    <key>ThrottleInterval</key>
    <integer>10</integer>
</dict>
</plist>
EOF

echo "==> Starting LaunchAgent..."
launchctl bootout "$GUI_DOMAIN/$AGENT_LABEL" >/dev/null 2>&1 || true
launchctl bootstrap "$GUI_DOMAIN" "$PLIST_PATH"
launchctl kickstart -k "$GUI_DOMAIN/$AGENT_LABEL" >/dev/null 2>&1 || true

echo "==> Checking provider CLIs..."
if command -v codexbar >/dev/null 2>&1 || [[ -x "$INSTALL_DIR/CodexBarCLI" ]] || [[ -x "/Applications/CodexBar.app/Contents/Helpers/CodexBarCLI" ]]; then
    echo "    [OK] CodexBar CLI detected."
else
    echo "    [!] CodexBar CLI not found. Install it with: brew install steipete/tap/codexbar"
fi

if command -v agy >/dev/null 2>&1 || [[ -x "$HOME/.local/bin/agy" ]] || [[ -x "/opt/homebrew/bin/agy" ]] || [[ -x "/usr/local/bin/agy" ]]; then
    echo "    [OK] Antigravity CLI (agy) detected."
else
    echo "    [!] Antigravity CLI (agy) not found. Install it with: brew install --cask antigravity-cli"
fi

echo "==> Running quick fetch check (--test-fetch)..."
"$BINARY_PATH" --test-fetch || true

echo ""
echo "AIQuotaBar is installed and running in your macOS menu bar."
echo "Left-click an item to refresh only that provider, or right-click for the menu."
