# Menu Popover Design & Engineering Decisions

Reference note consolidating every decision, change, and rejected experiment from iterating on the **WhatsUp** menu bar popover ([MenuBarOverlayView.swift](../Sources/WhatsUpApp/Views/MenuBarOverlayView.swift), [Theme.swift](../Sources/WhatsUpApp/Theme/Theme.swift), [MonitorStore.swift](../Sources/WhatsUpApp/Store/MonitorStore.swift)). Use this as the source of truth when refining the popover or applying the same principles to the main Monitor window.

---

## 1. Core Principles

- **Strictly AI-only:** Never show processes that were not spawned by or due to AI (`role.isAIRelated` only — `.agentCore`, `.spawned`, `.orphaned`). System/user apps (`WindowServer`, `Activity Monitor`, `Macs Fan Control`, unrelated browsers, daemons) never appear in `Services`, `Processes`, or `Agents`.
- **Definition of "Unknown AI":** Processes launched by or due to AI where the specific owning agent could not be identified (`agentKind == nil || agentKind == .unknownAI`). Do **not** use "Unknown" as a bucket for regular macOS processes. Hide the `Unknown AI` group when empty.
- **Native over hacked workarounds:** Prefer untouched system controls and native macOS 26/27 Liquid Glass behavior over layered overlays, event-swapping tricks, or custom fake glass. If a requested tweak can't be achieved natively without abruptness or dual-component glitches, drop the tweak and keep the native control.
- **Simple, calm, zero "AI slop":** No `LIVE`/`DEMO` badge pills, no decorative rainbow dots on process rows, no wide-tracked uppercase labels, no square icon boxes, and no animated floating background orbs.
- **Consistent CPU math:** Show normalized `% of total Mac CPU` (`0–100%` across all cores) everywhere so the donut, summary stats, rows, and Agents totals reconcile 1-to-1.

---

## 2. Color & Typography

- **Typography:** SF Pro (`Font.system(...)`) throughout, with `.monospacedDigit()` on all numeric values.
- **Semantic colors (shared across popover and app):**
  - **CPU:** `Palette.cpu` (`Color(nsColor: .systemBlue)`)
  - **RAM / Memory:** `Palette.memory` (`Color(nsColor: .systemGreen)`)
  - **Orphans & destructive actions:** `Palette.orphan` (`Color(nsColor: .systemRed)`)
  - **Unattributed system remainder (pie only):** `Palette.system` (neutral secondary opacity)
  - **Idle track (pie only):** `Palette.idle` (faint primary opacity)
- **Pie chart colors:** Harmonious distinct system colors (`Palette.chart`: `systemBlue`, `systemIndigo`, `systemTeal`, `systemOrange`, `systemPurple`, `systemCyan`) are kept on the **CPU donut chart** — arbitrary per-row colored dots were removed from popover list rows.
- **No unnecessary transitions:** Lock the popover header donut to `.processes` mode and do **not** attach tab-change animations above the header card. The summary donut must stay completely still when switching between `Services` and `Agents`.

---

## 3. Liquid Glass & Surface Hierarchy

Following native macOS 26 Liquid Glass patterns:
- **Wrapper:** `GlassEffectContainer(spacing: 12)` with `@Namespace` passed via `@Entry var glassNamespace`.
- **No nested glass sheets inside the popover:** Because `MenuBarExtra` (`.window`) already provides the translucent frosted popover surface, these three sections sit **directly on the popover surface** with no `.glassCard` wrapper:
  1. Top summary header (donut + 4 stat lines)
  2. Tab switcher
  3. Services / Agents list
- **Liquid Glass surfaces kept:**
  - Conditional **Orphan notice** card (`.glassCard(cornerRadius: 14, padding: 10, id: "orphan")`, `.tint(Palette.orphan)`) — shown only when orphaned AI processes exist.
  - **Footer controls** (floating pill/circle Liquid Glass buttons separated by a subtle `Divider().opacity(0.24)`):
    - `Open Monitor` — `.buttonStyle(.glass)` + `.buttonBorderShape(.capsule)` (chosen over `.glassProminent` because untinted `.glassProminent` rendered washed-out white-on-light-gray in Light Mode).
    - Pause / Resume — `.buttonStyle(.glass)` + `.buttonBorderShape(.circle)` + `.hoverLift()`.
    - Overflow `•••` menu — `.menuStyle(.borderlessButton)` + `.menuIndicator(.hidden)` + `.glassEffect(.regular, in: Circle())` + `.hoverLift()`.
- **Rounded / pill geometry everywhere:** Capsule pickers, capsule buttons, circular icon buttons, and continuous rounded corners on cards and row hover highlights (`cornerRadius: 9`).
- **Popover dimensions:** Width `384pt`, outer padding `14pt`, dynamic list height `min(358, max(1, rowCount) * 49 + 4)`.

---

## 4. Header Summary

- Left: `72pt` colored `CPUPieChartView` (`innerRatio: 0.70`, `showLegend: false`, `limit: 4`, fixed to `.processes` mode so it doesn't morph on tab switches).
- Right: 4 crisp metric lines:
  - `Total CPU` (primary value, normalized `%`)
  - `AI CPU` (blue dot + blue value)
  - `AI Memory` (green dot + green value)
  - `RAM` (`used / total`, primary value)

---

## 5. Tab Switcher (Final Choice + Rejected Experiments)

### Current & Final Choice
- Two tabs with live counts inside parentheses: `Services (<aiCount>)` and `Agents (<knownAgentCount + (unknownAI.isEmpty ? 0 : 1)>)`.
- Pure, unmodified native SwiftUI `Picker`:
  - **macOS 27+:** `.pickerStyle(.tabs)` (Apple's dedicated tab navigation style with inset capsule thumb and native press/drag Liquid Glass lens behavior).
  - **macOS 26 fallback:** `.pickerStyle(.segmented)`.
  - Modifiers: `.labelsHidden()`, `.controlSize(.large)`, `.buttonSizing(.flexible)` so it spans the full popover width cleanly.

### Tried & Rejected
| Approach | Why rejected |
| --- | --- |
| Stacked `Top CPU` + divider + `Agents` split | User wanted two separate tabs with counts instead of a split view. |
| Custom `.glassCapsule()` tab bar with `matchedGeometryEffect` pill | Nested custom glass rather than native OS control; lacked native drag-lens feel. |
| Always-raised Telegram-style `.glassEffect(.clear.interactive())` lens pill | Misunderstood the interaction — that raised lens belongs **only** while dragging/holding on the native control, not in resting state. |
| `NSSegmentedControl` (`.capsule`, `.fillEqually`) | Flat half-filled gray style without `.tabs`'s inset floating thumb; `selectedSegmentBezelColor = .systemBlue` was ignored on macOS 27.3. |
| `.pickerStyle(.tabs)` + `.tint(Palette.cpu)` / `.accentColor` / `Text.foregroundStyle` | macOS 27.3 ignores all three for tab fill and text styling. |
| `.pickerStyle(.tabs)` + `Palette.cpu.opacity(0.24)` overlay | Looked washed out / muddy slate blue over the native gray track. |
| Dual-component `SolidBlueNativeTabSwitcher` (solid blue overlay + `0.001`-opacity native `Picker` + `TabPressObserver` swap on `leftMouseDown`) | Looked great when static, but felt abrupt on click because two separate components swapped during press/release. Dropped in favor of pure native `Picker(.tabs)`. |

---

## 6. List Layout, Rows & Gauges

- **Column headers:** `Service` (or `Agent`) on left | `22pt` reserved spacer | clickable **`CPU`** (blue) | clickable **`RAM`** (green).
- **Sorting (`ProcessSortOrder`):**
  - Default is `.cpu` (descending, RAM tie-breaker, PID tie-breaker).
  - Clicking `CPU` or `RAM` toggles sort order immediately with a small `chevron.down` indicator on the active column.
  - Shared across popover `Services`, popover `Agents` (roots, expanded children, and `Unknown AI`), and the main Monitor window's `ProcessesView`.
- **Two-line rows:**
  - **Line 1:** Process/agent name (`.truncationMode(.tail)`). Appends `:<port>` (without thousands commas, using `String(port.port)`) for generic runtimes (`node`, `python`, `python3`, `bun`, `deno`, `ruby`, `go`, `uvicorn`, `gunicorn`, `java`).
  - **Line 2 (grayed out):** Spawner / origin label:
    - `.spawned`: owning agent display name (in `Services`), or `Spawned` / `via <intermediate>` (in `Agents` tree).
    - `.orphaned`: `<Agent> (exited)` (muted `Palette.orphan.opacity(0.9)`).
    - `.agentCore`: `hostAppName`, falling back to parent process name, `launchd` (PID 1), or `Unknown`.
- **Hover stop button (`×`):**
  - Circular `20×20pt` button inside a reserved `22pt` slot on the **LEFT** of the `CPU` and `RAM` gauge columns (keeps both gauge columns aligned and stationary during hover; red-tinted for orphans).
- **`MiniGauge` (120° arch UI):**
  - `120°` top arch (`sweepFraction = 1/3`, `startDegrees = 210°` → `330°`), `arcSize = 46pt`, `width = 46pt`, `lineWidth = 3.0`, rounded line caps.
  - Track: `tint.opacity(0.24)`; active arc: `tint` (`Palette.cpu` blue / `Palette.memory` green), clamping non-zero active values (`> 0.0005`) to a minimum `0.04` visible tick.
  - Value label (`9.5pt` semibold `.monospacedDigit()`): `MetricFormat.cpu(...)` for CPU, `MetricFormat.bytesGauge(...)` (`474M`, `8.3G`, `1.2G`) for RAM.
  - Vertical spacing: arc `.padding(.top, 2)`, label `.padding(.top, 17)`, total frame height `32pt` (iterated up from `11pt` → `14pt` → `17pt` for clean visual breathing room beneath the arch).

---

## 7. Agents Tree Behavior

- **Root order:** Known active AI agent sessions first, then known exited/orphan agent groups (`<Agent> (Exited)`), then `Unknown AI` (only when non-empty), sorted by current `sortOrder`.
- **Expansion defaults:**
  - Agents with children start **expanded** (tracked via `popoverCollapsedAgentIDs` so new agents auto-open cleanly).
  - Agents with no children show no disclosure chevron and open the Monitor window's `Agents` tab on click.
  - `Unknown AI` starts **collapsed** (`popoverUnknownExpanded = false`).
- **Child rows:**
  - Include the agent's own `selfProcess` (labeled `Agent process`) when `spawnedProcesses` is non-empty so rolled-up parent CPU/RAM equals the sum of its rows.
  - Cap visible children per agent at `3` (`defaultChildPreviewLimit`) with an inline `<N> more` row (avoiding "N more children" wording that conflicted with `selfProcess` being one of the 3 rows).
  - Seamless hairline vertical/elbow tree connectors (`TreeConnector`, `18pt` wide, `Color.primary.opacity(0.18)`).

---

## 8. Verification Conventions

- **Capture real WindowServer Liquid Glass:** Offscreen `NSHostingView.cacheDisplay` does **not** render macOS 26/27 Liquid Glass or native `.tabs` bezels accurately. Use a temporary `PreviewCapture` window placed behind desktop windows with `CGWindowListCreateImage` (own-process capture requires no Screen Recording permission).
- Always inspect **both** Dark and Light mode renders, verify zero compiler warnings under Swift 6 strict concurrency, delete temporary capture code before the final release build, run `swift test` and `./scripts/build_app.sh`, verify `codesign --verify --deep --strict dist/WhatsUp.app`, and kill any running `WhatsUp` before relaunching `open -n dist/WhatsUp.app`.
