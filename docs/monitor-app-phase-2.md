# Monitor App — Phase 2 Polish & Full Workspace Plan (Completed)

Executed alongside the permanent right-hand panel, dual CPU/RAM visualizations, Liquid Glass `Ports` strip, and pinned horizontally scrollable multi-column table. Companion to [menu-popover-decisions.md](menu-popover-decisions.md).

---

## Completed

### 1. Header Alignment, Window Surface & Sizing
- Removed `padding(.leading, 80)` so native `Picker(.tabs)` (`Processes | Agents | Models`) aligns flush-left at `x = 20` directly under the `● ● ●` strip and straight over `Ports`, `Process`, and rows.
- Replaced bare `NativeWindowGlass()` with `CalmWindowBackdrop()` (`NSVisualEffectView(.windowBackground)` + adaptive backing tint) to eliminate bright desktop/editor bleed-through behind text and meters.
- Bumped default window size to `1120 × 700` (`minWidth: 900, minHeight: 580`).
- Preserved native `Settings` scene (`⌘,`), `⌘1/2/3`, `⌘F`, `↑/↓`, `Esc` (clears search / returns Inspector → Overview), and `⌘⌫`.

### 2. Permanent Right-Hand Liquid Glass Panel (`308pt`, Zero Table Reflow)
- **`RightPanelView.swift`** stays permanently mounted on the trailing edge and smoothly cross-fades between **`Overview`** and **`Inspector`**.
- **`Overview` state (unselected):**
  - `CPU` section: `58pt` colored donut (cross-highlights rows on hover) + `AI CPU` (blue) / `Mac CPU` + 60s CPU sparkline.
  - `RAM` section: `58pt` colored donut (shared slice IDs with CPU donut, cross-highlights rows on hover) + `AI RAM` (green) / `Mac RAM` (binary GiB) + 60s RAM sparkline.
  - Quiet `2×2` summary grid (`Agents`, `Spawned`, `Ports`, `Disk I/O`), conditional orphan count callout, and top 3 clickable insight rows (`Top CPU` when busy, `Top RAM` when calm).
- **`Inspector` state (selected):**
  - `← Overview` button + `Copy PID` pill.
  - Transparent **`Children (N)`** clickable list directly underneath `Stop + N`.
  - Per-process 30-sample mini **CPU (blue)** and **RAM (green)** sparklines.
  - Interactive wrapping `lineage` breadcrumbs (clicking live AI ancestors selects them).
  - `.controlSize(.small)` on `Open`, `Reveal`, and `Copy`; selectable text on command line and metrics.
  - Graceful `Stop` → `Stopping…` → escalated `Force Quit` after 2s.

### 3. Real Liquid Glass `Ports` Strip
- Grouped per process so multi-port servers display `:49194 +1` (context menu lists all ports to open).
- Uses `.glassEffect(.regular.interactive(), in: Capsule())` (subtle red tint on orphaned ports) inside the single top-level `GlassEffectContainer`.
- Smooth trailing gradient fade mask when strip overflows horizontally.

### 4. Pinned, Horizontally Scrollable, 13-Column Sortable Table
- Fixed-height lockstep rows (`rowHeight: 46`, `groupRowHeight: 48`, `idleFoldHeight: 34`) with **`Process`** pinned on the left and synchronized offset-driven sticky headers.
- Default visible columns: `Process | Agent | [×] | CPU | RAM | Uptime` (with trailing overflow fade mask hinting horizontal scroll to `Port | Model | Project | Disk I/O | Host | PID | Threads | Status`).
- Clickable sort headers across all 13 `SortColumn` values (`sortAscending` toggle), synced with popover `sortOrder` (`CPU` / `RAM`).
- Toggleable optional columns via `••• → Columns` menu and header right-click context menu (persisted in `UserDefaults`).
- Strong selected-row highlight (`Palette.cpu` subtle tint + `3pt` leading blue capsule bar).
- Explicit hairline `Rectangle` dividers (preventing SwiftUI `Divider()` axis ambiguity inside overlays).
- Idle-fold row shows `· Click to expand` on hover; listening servers remain visible above the fold with `:port` badges.

### 5. Performance & Hygiene
- Memoized derived cache in `MonitorStore` keyed by `(snapshotGeneration, sortColumn, sortAscending, trimmedSearchQuery)` (covers `namesByPID`, `processesByPID`, `descendantsByPID`, `filteredAIProcesses`, `knownAgentSessions`, `unknownAIProcesses`, `modelGroups`, `filteredPorts`, `groupedPorts`).
- Per-process 30-sample rolling ring buffer (`processHistory`) pruned automatically against alive AI processes.
- Throttled background polling (`max(interval, 3.0)`) and skipped port scans when neither Monitor window nor menu popover is visible, with forced port refresh immediately on open.
- Earlier Phase 2 hygiene items (`Settings` scene, `"Unknown AI"` fallbacks, blue CPU / green RAM / red orphan semantics, honest bar scale, dead `Motion.motionOrSnappy` removal) verified complete.

### 6. Verification
- Real WindowServer Dark & Light renders verified across `Overview` (demo + live over pure `#FFFFFF` backdrop), `Inspector` (parent with `Children (2)` and child with clickable lineage & `:3000`), `Agents`, `Models`, and scrolled/toggled optional columns.
- Removed temporary `PreviewCapture.swift` hook before final release build.
