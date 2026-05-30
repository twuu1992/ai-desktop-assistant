## TODO Task
- [ ] Desktop Assistant
    - [ ] Token Usage Tracker


### Token Usage Tracker
#### 1. Fetch & Validate Access Token

Read from macOS Keychain entry `Claude Code-credentials` using the Security framework.

**Keychain JSON structure:**
```json
{
  "claudeAiOauth": {
    "accessToken": "...",
    "refreshToken": "...",
    "expiresAt": <unix_timestamp>
  }
}
```

**Validation flow:**
- Read from TWO sources: Keychain (`Claude Code-credentials`) AND `~/.claude/.credentials.json`
- Both have same structure: `{ "claudeAiOauth": { "accessToken": "...", "expiresAt": <ms_timestamp> } }`
- Use whichever has the later `expiresAt`
- Note: `expiresAt` is in **milliseconds** not seconds — divide by 1000 to compare with `Date()`
- If both expired → show error prompting user to run `claude` in terminal (which re-authenticates automatically)

---

#### 2. Fetch Usage Data

```
GET https://api.anthropic.com/api/oauth/usage
```

**Required headers:**

| Header | Value |
|--------|-------|
| `Authorization` | `Bearer <accessToken>` |
| `anthropic-beta` | `oauth-2025-04-20` |
| `User-Agent` | `claude-code/2.0.31` |
| `Content-Type` | `application/json` |

**Key response fields:**

| Field | Description |
|-------|-------------|
| `five_hour.utilization` | % used in current 5-hour session (0–100) |
| `five_hour.resets_at` | ISO timestamp when session resets |
| `seven_day.utilization` | % used in current 7-day window (0–100) |
| `seven_day.resets_at` | ISO timestamp when weekly limit resets |

**Polling:** every 60 seconds; handle `401` by triggering token refresh.

---

#### 3. macOS UI (Swift/SwiftUI)

##### Usage Progress Indicator - Status Bar

***Layout & Icon Structure***
- Two icons in the menu bar separated by a `|` divider
- Left icon: `clock_loader_10` (5-hour session usage) — Right icon: `calendar_clock` (7-day weekly usage)
- No percentage text in the menu bar — icons alone convey the usage level
- Each icon has a rounded rectangle container/border (always visible, matches menu bar foreground color)
- SVG icon rendered as the top layer (always fully visible, white/monochrome)
- Color fill overlay rises from the bottom of the rounded rectangle like a liquid fill
- Fill height is proportional to usage percentage (0% = empty, 100% = fully filled)

***Color Thresholds (fill color with transparency)***
- 0%:       no fill (transparent)
- 1–69%:    green  — opacity 0.5 (fixed)
- 70–100%:  red    — opacity 0.5 (fixed)

***Technical Implementation Notes***
- Use `NSStatusItem` with a custom `NSView` for the menu bar rendering
- Each icon rendered as a layered view:
  1. Rounded rect border (stroke only)
  2. Color fill layer clipped to rounded rect, height animated proportionally
  3. SVG icon as top layer (template image, always white/monochrome)
- Fill height calculated as: `containerHeight * (utilization / 100)`
- Animate fill height changes smoothly when usage value updates
- Icon size: 20×20 pt per icon in menu bar
- Container corner radius: ~4pt to match the design
- `isTemplate = false` — custom colored rendering, not system template
- Both icons update independently based on their respective usage values
- Divider `|` is a simple static text or `NSBox` separator between the two icons

### Float window (`NSPopover` or borderless `NSPanel`, anchored to status item on click)
- 5-hour usage: progress bar + `utilization`% + time until `resets_at`
- 7-day usage: progress bar + `utilization`% + date of `resets_at`
- Last updated timestamp + manual refresh button
- Error state when token is invalid (prompt to run `claude auth login`)

### Desktop Assistant