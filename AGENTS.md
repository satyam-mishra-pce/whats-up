# AGENTS.md — WhatsUp Design & Engineering Rules

Read this file before modifying any UI, styling, or layout in WhatsUp. Every rule below comes directly from product decisions to keep WhatsUp calm, native, fast, and completely free of "AI slop".

---

## 1. Anti-"AI Slop" Visual Rules (Strict)

1. **No nested outlined containers inside Liquid Glass sheets.**
   - Lay primary sections directly on the Liquid Glass surface separated by clean whitespace and subtle hairlines (matching the sidebar activity inspector).
   - When small stat tiles are grouped (e.g., Pressure, Swap, Disk, GPU), put each in its own **separate borderless box** (subtle translucent fill, **zero stroke/outline**) with **left-aligned** content.
   - Outlined cards (`strokeBorder`) stacked inside a glass sheet are banned.
2. **No colored outlined badge / pill tag soup.**
   - Never sprinkle colored outlined capsules (`Harness`, `IDE Harness`, `Agent`, `Session Log`, `Local`, etc.) across list rows or inspector headers.
   - Express role/type metadata with clean secondary typography in subtitles or minimal **borderless monochrome** inline labels (`Color.primary.opacity(0.07)` fill, secondary text, zero border).
3. **Restrained, monochrome-first color discipline.**
   - The app must feel premium and quiet, never colorful or circus-like.
   - **Allowed purposeful colors:**
     - **CPU:** `Palette.cpu` (`systemBlue`)
     - **RAM / Memory:** `Palette.memory` (`systemGreen`)
     - **Memory composition bar:** multi-segment breakdown (`AI`, `Active`, `Wired`, `Compressed`)
     - **Orphans & destructive actions:** `Palette.orphan` (`systemRed`)
     - **Icons:** harmonious, readable, slightly muted semantic colors with clear contrast in both Dark and Light modes (never unreadable dark indigo on dark backgrounds, never garish neon cyan/magenta).
   - **Disallowed:** rainbow-tinted Liquid Glass filter chips (e.g., neon cyan `MCP`, purple `GPU` numbers, rainbow pie slices in Overview, colored tag pills). Active filter chips and general UI controls stay calm monochrome/neutral.
4. **Minimize circular blips/dots.**
   - Do not place decorative colored dots next to section headings (`AI CPU`, `AI Memory`), normal vitals (`Normal`), port badges (`:8791`), chart legends, or action buttons (`Clean Orphan`).
   - Use typography, color on the metric value itself, or subtle short line segments when distinguishing chart series.

---

## 2. Layout, Window Chrome & Control Standards

1. **Titlebar & traffic lights:**
   - Measure actual `NSWindow.standardWindowButton(.closeButton)` and `.zoomButton` frames so the toolbar sits on the exact vertical centerline of the three traffic light buttons.
   - Center-align the tab switcher cleanly between the traffic lights and the right-side controls (`Filter…`, `Pause`, `Sidebar`, `•••`).
   - Do not place extra status labels (`Paused`, `Demo`) beside the tab switcher; reflect pause state through the Play/Pause button icon itself.
   - Suppress ugly default blue focus rings on the tab picker.
2. **Equal control sizing & Liquid Glass interactivity:**
   - All toolbar icon buttons (selection CTAs, `Pause`, `Sidebar`, `•••`) must share identical circular dimensions (`32×32pt`) and identical Liquid Glass styling, matching the Filter capsule height (`32pt`).
   - All clickable cards, drill-down process items, category buttons, lineage chips, back buttons, port chips, and the Overview timeframe switcher (`1m / 5m / 15m`) use interactive Liquid Glass (`.glassEffect(.regular.interactive(), ...)` or native `.pickerStyle(.tabs)`).
   - Paired bottom action dock buttons in the sidebar (`Freeze` / `Stop`, `Stop Spawned` / `Stop All`, `Freeze All` / `Stop All`) must share equal width and height (`32pt`), with any companion `•••` circle matching that exact height.
   - Popover footer buttons must match height (`30pt`) and glass chrome.
3. **Overview panel restraint & zero layout shifts:**
   - Lay Overview directly on the Liquid Glass sheet with **zero layout shifts** anywhere:
     - Header: title + chip/cores subtitle + Liquid Glass timeframe switcher (`1m / 5m / 15m`), with **no global `i` button**.
     - **Charts above stats:** place `AI CPU` and `AI Memory` side-by-side in **one single row**, each with its own small per-chart `i` button (hover tooltip + click popover for Core vs Spawned and chart breakdown), usage value, static non-hovering donut (`interactive: false`), and sparkline, followed by the full-width memory composition bar.
     - **Fixed 2×2 stat grid below charts:** always render 4 separate borderless left-aligned vital boxes (`Pressure`, `Swap`, `Disk`, `GPU`, showing `—` when GPU is unavailable) so the grid never jumps between 3 and 4 tiles.
     - **Minimal Categories & Recent Activity:** directly on the sheet below stats, using quiet typography and interactive Liquid Glass rows/buttons without colored pills or blips.
4. **Finder-style row selection & toolbar-morphed CTAs:**
   - Selected rows in list/tree/port tables use Finder's solid selection blue (`Palette.selectionBlue`, rounded inset rect, **no translucent blue tint and no left side rail**).
   - On active/selected rows, switch CPU, RAM, meters, icons, pills, and tree connectors to neutral white/light contrast so nothing clashes on blue.
   - Never display hover action buttons (`Freeze`, `Stop`, `•••`, `Open`) inside table rows. When an item is selected, shrink the toolbar Filter capsule inside a fixed-width `GlassEffectContainer` and liquidly morph the contextual CTA buttons out from its left (keeping the centered tab switcher completely stationary).
5. **Sidebar transitions:**
   - Use smooth directional push/pop slide + opacity transitions inside the clipped Liquid Glass sidebar container when switching between Overview and Activity/Group detail views.

---

## 3. Hierarchy, Performance & Interaction Standards

1. **Default 3-level tree view (`Agents` tab & Popover `Agents` tab):**
   - **Level 1:** Harnesses (plus Local LLMs, terminal hosts, exited orphans, Background AI).
   - **Level 2:** Agents (showing self RAM + spawned count) cleanly separated from categorized non-agent service buckets (`Core Runtime`, `MCP & Language Servers`, `Dev Servers`, `Build & Test`, `UI & Helpers`, `Orphaned Services`, `Other Services`).
   - **Level 3:** Expanding any Agent shows its own `Self` process alongside spawned services; expanding any service bucket lists its processes.
2. **Column naming:**
   - Use **`Owner`** (never `"Agent"`) for the attribution column on flat process/port tables.
3. **Zero-lag scrolling & stable live updates:**
   - **Never animate** CPU/RAM `MeterBar`, `SplitBar`, or `MiniGauge` changes when rows reorder or update (`.transaction { $0.animation = nil }`).
   - Keep row hover strictly local (`LocalHoverRow` / `SplitHoverObserver`), un-animated, and suppressed during scrolling via `ScrollHoverGate` (`.onScrollPhaseChange`). Never write row hover state into `MonitorStore`.
   - Pause background polling refreshes while any `NSMenu` is tracking (`NSMenu.didBeginTrackingNotification` / `didEndTrackingNotification`) and isolate toolbar `Menu` views from `store.snapshot` so hovered menu items never unhover on refresh ticks.

---

## 4. Verification Before Finishing UI Work

- Run `swift test` and `swift build -c release` with zero Swift 6 concurrency or deprecation warnings.
- Capture real WindowServer screenshots (both Dark and Light modes) to inspect Liquid Glass, traffic light alignment, contrast, and typography; remove any temporary capture code before packaging `dist/WhatsUp.app`.
- Ad-hoc sign and verify `codesign --verify --deep --strict dist/WhatsUp.app`.
