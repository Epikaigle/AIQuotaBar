# AIQuotaBar

[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&logoColor=white)](https://swift.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A lightweight, native macOS menu bar app that displays live remaining quota percentages and reset countdowns for **Antigravity (Gemini)** and **OpenAI Codex**.

![AIQuotaBar in macOS Menu Bar](assets/screenshot.png)

---

## Features

- **Live reset countdowns** instead of static `5h` / `7d` labels — see at a glance how much time remains before each quota window resets, including **minutes whenever under 24 hours**.
- **One-click independent refresh**:
  - Left-click the **Codex** item (icon, percentage, or timer) to refresh **only Codex**.
  - Left-click the **Antigravity** item to refresh **only Antigravity**.
  - The clicked item dims briefly (`appearsDisabled`) while fetching so you get immediate visual feedback.
- **Right-click context menu** (`Right-click` or `Ctrl + Click`) with **Refresh**, **Sign in** (shown on Antigravity only when authentication is required, so background checks never open browser tabs unprompted), and **Quit**.
- **Native macOS vector icons**: custom CoreGraphics template paths parsed directly from SVG data, automatically adapting to macOS **Dark Mode** and **Light Mode** with monospaced digits (`NSFont.monospacedDigitSystemFont`).
- **Zero external Swift dependencies**: a single AppKit file compiled directly with `swiftc`.
- **Automatic background updates**: refreshes every 3 minutes, updates the local countdown every 15 seconds with zero subprocess overhead, refreshes on Mac wake, and retries quickly on startup if a CLI is still initializing.
- **Automatic EN / FR localization**: defaults to English and automatically switches labels/day units (`d` vs `j`) when your macOS primary language is French (or via `--lang en|fr`).

---

## Display Format

Each menu bar item shows `<5h-countdown> <remaining%> · <weekly-countdown> <remaining%>`:

| Remaining Time Until Reset | Rendered Prefix | Example |
| --- | --- | --- |
| 1 day or more (`>= 24h`) | `Xd Yh` or `Xd` | `3d 16h 65%` · `5d 80%` |
| Under 24 hours (`1h – 23h59`) | `XhYY` or `Xh` | `3h58 84%` · `18h25 48%` · `5h 100%` |
| Under 1 hour (`< 60m`) | `XXm` | `42m 91%` |
| No active reset / unused (`100%`) | `5h` / `7d` fallback | `5h 100% · 7d 100%` |
| Offline / unavailable | `--` | `--` |

---

## Interactions

| Action | Behavior |
| --- | --- |
| **Left-click** on Antigravity | Refreshes **Antigravity** only |
| **Left-click** on Codex | Refreshes **Codex** only |
| **Right-click** (or `Ctrl + Click`) | Opens menu (**Refresh** for that provider, **Sign in** when Antigravity needs auth, **Quit**) |

---

## Prerequisites

1. **macOS 14.0 (Sonoma) or later**
2. **Xcode Command Line Tools** (provides `swiftc`):
   ```bash
   xcode-select --install
   ```
3. **Provider CLIs** (install the ones you use):
   - **Codex CLI / CodexBar CLI** (for Codex):
     - If you are already signed into Codex CLI (`~/.codex/auth.json`), `AIQuotaBar` queries the OAuth usage endpoint directly via `URLSession` (~0.4s) without needing to spawn a subprocess.
     - **CodexBar CLI** is optional and used as a fallback (e.g. to refresh expired tokens or Keychain-stored credentials, and as a fallback for Antigravity):
     ```bash
     brew install steipete/tap/codexbar
     ```
     *(Or install the macOS app via `brew install --cask codexbar`, which bundles `CodexBarCLI` inside `/Applications/CodexBar.app/Contents/Helpers/CodexBarCLI`.)*
   - **Antigravity CLI (`agy`)** (primary source for Antigravity / Gemini quotas):
     ```bash
     brew install --cask antigravity-cli
     ```
     *(Or via the official installer: `curl -fsSL https://antigravity.google/cli/install.sh | bash`.)*
4. **Sign in** to your CLI tools at least once so quota endpoints are authorized:
   - For Antigravity: run `agy` in Terminal and complete login.
   - For Codex: authenticate Codex CLI / CodexBar (`codexbar usage --provider codex --source oauth --json`).

---

## Installation

### Quick Install (Recommended)

Clone the repository and run the install script. It compiles `AIQuotaBar`, installs the binary to `~/Library/Application Support/AIQuotaBar/aiquotabar`, registers a `LaunchAgent` (`com.epikaigle.aiquotabar`) so it starts automatically on login, and launches it immediately:

```bash
git clone https://github.com/Epikaigle/AIQuotaBar.git
cd AIQuotaBar
./scripts/install.sh
```

### Manual Build & LaunchAgent Setup

If you prefer to build and configure everything manually:

1. **Compile the binary**:
   ```bash
   mkdir -p "$HOME/Library/Application Support/AIQuotaBar"
   swiftc -O Sources/main.swift -o "$HOME/Library/Application Support/AIQuotaBar/aiquotabar"
   ```

2. **Test quota fetching**:
   ```bash
   "$HOME/Library/Application Support/AIQuotaBar/aiquotabar" --test-fetch
   ```

3. **Create a LaunchAgent** at `~/Library/LaunchAgents/com.epikaigle.aiquotabar.plist`:
   ```xml
   <?xml version="1.0" encoding="UTF-8"?>
   <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
   <plist version="1.0">
   <dict>
       <key>Label</key>
       <string>com.epikaigle.aiquotabar</string>
       <key>ProgramArguments</key>
       <array>
           <string>/Users/YOUR_USERNAME/Library/Application Support/AIQuotaBar/aiquotabar</string>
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
   ```
   *(Replace `YOUR_USERNAME` with your macOS username.)*

4. **Load and start the LaunchAgent**:
   ```bash
   launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/com.epikaigle.aiquotabar.plist"
   ```

---

## CLI Options & Troubleshooting

The binary supports a few utility flags:

```bash
# Fetch both providers once and print raw parsed values + formatted menu bar titles
"$HOME/Library/Application Support/AIQuotaBar/aiquotabar" --test-fetch

# Force English or French formatting during --test-fetch (or normal launch)
"$HOME/Library/Application Support/AIQuotaBar/aiquotabar" --test-fetch --lang en
"$HOME/Library/Application Support/AIQuotaBar/aiquotabar" --test-fetch --lang fr

# Export 64x64 preview PNGs of the vector icons to a folder
"$HOME/Library/Application Support/AIQuotaBar/aiquotabar" --dump-icons /tmp/aiquotabar-icons
```

### Troubleshooting

- **Menu bar shows `--` for Codex**:
  - Verify `codexbar` is reachable (`which codexbar` or `/Applications/CodexBar.app/Contents/Helpers/CodexBarCLI`).
  - Run `codexbar usage --provider codex --source oauth --no-credits --json` to confirm OAuth credentials are valid.
- **Menu bar shows `--` for Antigravity**:
  - Run `agy -p /usage --output-format json` in Terminal to confirm `agy` is installed and signed in.
  - If your session expired, right-click the Antigravity menu bar item and choose **Sign in** (or **Se connecter** in French).
- **Check if the LaunchAgent is running**:
  ```bash
  launchctl list | grep aiquotabar
  ```
- **Restart the app after changes**:
  ```bash
  launchctl kickstart -k "gui/$(id -u)/com.epikaigle.aiquotabar"
  ```

---

## Updating & Uninstalling

### Update

```bash
cd AIQuotaBar
git pull
./scripts/install.sh
```

### Uninstall

```bash
cd AIQuotaBar
./scripts/uninstall.sh
```

This unloads the `com.epikaigle.aiquotabar` LaunchAgent and removes both the `.plist` file and `~/Library/Application Support/AIQuotaBar`.

---

## Architecture

- **Single-file AppKit app** (`Sources/main.swift`): uses `NSApplication.shared` with `.accessory` activation policy (no Dock icon).
- **Isolated refresh pipelines**: `com.epikaigle.aiquotabar.codex` and `com.epikaigle.aiquotabar.antigravity` run independently on `.utility` dispatch queues with 35-second subprocess timeouts, 10-second fast startup retries (up to 6 attempts), a 5-second wake-up delay so Keychain/network settle first, and stale-data caching for up to 2 consecutive failures.
- **Codex fast path + fallback**: reads `~/.codex/auth.json` and calls `https://chatgpt.com/backend-api/wham/usage` directly over a shared ephemeral `URLSession` (~0.4s), falling back to `codexbar usage --provider codex --source oauth --no-credits --json` if the token is missing or expired.
- **Antigravity non-interactive subprocess + fallback**: runs `agy -p /usage --output-format json` inside an isolated empty working directory (`~/Library/Caches/AIQuotaBar/empty`) with `CI=true`, `NO_BROWSER=1`, `BROWSER=false`, `AGY_CLI_DISABLE_AUTO_UPDATE=true`, `NO_COLOR=1`, and a shadowed `open` shim (`~/Library/Caches/AIQuotaBar/nobrowser/open`) so background checks never auto-open OAuth browser tabs when Keychain times out or re-authentication is needed (instead surfacing the right-click **Sign in** button). Falls back to `codexbar usage --provider antigravity --source auto --json` only when `agy` returns no data and does not report an auth error.

---

## Credits & License

- Built on top of [CodexBar](https://github.com/steipete/CodexBar) by [@steipete](https://github.com/steipete) and Google's Antigravity CLI (`agy`).
- Licensed under the [MIT License](LICENSE).
