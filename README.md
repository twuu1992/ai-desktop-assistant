# Desktop Assistant

A macOS menu bar app built with Swift/AppKit. Currently ships one component: **Claude Plan Usage Tracker**.

## Claude Plan Usage Tracker

Displays your Anthropic Claude plan usage directly in the menu bar — no browser tab needed.

### Status Bar

Two icons sit in the menu bar, separated by a divider:

| Icon | Tracks |
|------|--------|
| Clock | 5-hour rolling session usage |
| Calendar | 7-day weekly usage |

Each icon is a 20×20 pt rounded square with a colour fill that rises from the bottom proportional to usage:

- **Green (50% opacity)** — 1–69% used
- **Red (50% opacity)** — 70–100% used
- **Empty** — 0% used

### Popover (click the icons)

Shows a detail panel with progress bars, exact percentages, reset times, and a manual refresh button.

## Requirements

- macOS 13+
- Xcode 26+
- [xcodegen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- Claude Code authenticated (`claude auth login`)

## Setup

```bash
# 1. Generate the Xcode project
xcodegen generate

# 2. Open and build
open DesktopAssistant.xcodeproj
```

Then hit `⌘B` in Xcode. On the very first build, two prompts will appear:

1. **Keychain password** — to install a local self-signed certificate that gives the app a stable identity (one-time only)
2. **Keychain access** — to allow the app to read your Claude credentials; click **Always Allow** (one-time only)

Neither prompt will appear again on future builds or launches.

## How It Works

The app reads your Claude OAuth token from the macOS Keychain (written there by Claude Code) and calls the Anthropic usage API every 60 seconds. No credentials are stored by this app — it only reads what Claude Code has already saved.
