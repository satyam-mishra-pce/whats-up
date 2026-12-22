<p align="center">
  <img src="docs/assets/icon.png" width="112" height="112" alt="WhatsUp App Icon" />
</p>

<h1 align="center">WhatsUp</h1>

<p align="center">
  <strong>Activity Monitor for your AI agents.</strong><br />
  Native macOS Liquid Glass menu bar &amp; system monitor that attributes CPU, physical RAM, disk I/O, and listening ports back to the exact AI harness, agent, and LLM model that spawned them.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%20Tahoe%2B-black?style=flat-square&logo=apple" alt="macOS 26+" />
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.2" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-22C55E?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Root-Not%20Required-0A84FF?style=flat-square" alt="Zero Root" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="MIT License" /></a>
</p>

---

[![Watch the WhatsUp launch film: Quiet. Without quitting.](docs/film/Thumbnail.png)](https://raw.githubusercontent.com/satyam-mishra-pce/whats-up/main/docs/film/WhatsUp-Web.mp4)

[Watch the 40-second demo](https://raw.githubusercontent.com/satyam-mishra-pce/whats-up/main/docs/film/WhatsUp-Web.mp4) · [Vertical cut](https://raw.githubusercontent.com/satyam-mishra-pce/whats-up/main/docs/film/WhatsUp-Social.mp4) · [Film source and rendering instructions](docs/film/source/)

## Why WhatsUp?

When you run **Claude Code**, **Codex**, **Cursor**, **Antigravity**, **Pi**, **Herdr**, **T3 Code**, or **Ollama** all day, your Mac fills up with `node`, `cargo`, `python`, `vite`, Playwright browsers, MCP servers, and detached dev servers left behind after an agent exits.

macOS Activity Monitor just shows twelve anonymous `node` processes. **WhatsUp** walks the live process tree and tells you:
- **Which harness & agent** spawned each process (`Herdr → Claude Code → zsh → next :3000`)
- **Which model** is backing each session (`claude-opus-4-6`, `gpt-5-codex`, `qwen2.5-coder:7b`)
- **Agent Self vs. Spawned Children** CPU & memory footprint
- **Orphaned processes** that outlived their parent agent — with one-click cleanup or automatic idle-orphan watchdogs

---

## Features

### Menu Bar Companion (At-a-Glance)
- **Live menu bar readout:** `Icon + RAM & CPU`, `Icon + RAM`, `Icon + CPU`, `Mini Graph` dual micro-bars, or `Icon Only` with optional subtle alert dot
- **Two instant views:** ranked **Services** and the 3-level **Agents** tree with 120° CPU (blue) and RAM (green) arch gauges
- **Quick ports & 1-click actions:** jump straight to `localhost:<port>`, stop runaway children, pause sampling, or clean up orphaned servers right from the popover

### Full Liquid Glass System Monitor
- **6 Focused Lenses:**
  - **Agents (`⌘1`):** 3-level hierarchy — *Harnesses / Local LLMs / Hosts* → *Agents & Service Categories* (`Core Runtime`, `MCP & Language Servers`, `Dev Servers`, `Build & Test`, `UI & Helpers`, `Orphaned Services`) → *Self + Spawned processes*
  - **Processes (`⌘2`):** Activity Monitor-style sortable table with semantic category chips, Finder-style `⌘`-click multi-select, collapsible idle rows, and customizable column presets (`Focused`, `Developer`, `Full Telemetry`)
  - **Projects (`⌘3`):** Group all AI activity by repository / working directory with quick Reveal in Finder & Open in Terminal
  - **Ports (`⌘4`):** Sortable port manager highlighting `Local` vs. `LAN`-exposed bindings with one-click Open in Browser and URL copy
  - **Models (`⌘5`):** Roll up CPU & RAM by active LLM model (`Local` vs. `Cloud`) with provenance (`CLI Flag`, `Session Log`, `Env Var`, `Config`)
  - **History:** Rewind up to 30 minutes of CPU and memory usage to see which agents and processes were running during a spike. Save snapshots or export JSON, Markdown or CSV.
- **Live Overview & Drill-Down Inspector Sidebar:**
  - Side-by-side **AI CPU** and **AI Memory** donuts + scrubbable `1m / 5m / 15m` sparklines, multi-segment memory composition bar, `Pressure / Swap / Disk / GPU` vitals, clickable categories, and recent activity feed
  - Click any harness, service group, agent, project, model, or process to inspect live sparklines, clickable causal lineage, spawned children, and ports
- **Freeze & Thaw (`SIGSTOP` / `SIGCONT`) + Quiet Mode (`⌘⇧F`):**
  - Instantly freeze heavy builds, test suites, or local LLMs without losing state — resume them whenever you're ready
  - Graceful `SIGTERM` stop with automatic 2-second escalation to `Force Quit (SIGKILL)`
- **Proactive Watchdogs:**
  - **Orphan Guard:** get notified when detached AI children persist past your grace period (2 / 5 / 15m), with optional auto-cleanup for idle (`<1% CPU`) orphans
  - **Runaway CPU Guard:** quiet-by-default native macOS notifications (only after 5m of sustained high AI CPU so normal builds don't set it off; configurable 1 / 2 / 5 / 10m and 40% / 60% / 80%). Clicking an alert jumps straight to that spike in History
- **Command Palette (`⌘K`) & Built-in Demo Mode (`⌘⇧D`):**
  - Jump to any process, open any port, toggle Quiet Mode, export a secret-free Markdown diagnostic report (`⌘⇧C`), or explore with safe simulated data

---

## Supported Harnesses, Agents & Local Runtimes

| Type | Supported Tools |
| --- | --- |
| **Harnesses & AI IDEs** | Herdr, T3 Code, Antigravity, Cursor, Windsurf |
| **Coding Agents** | Claude Code, OpenAI Codex, Pi, Hermes, Gemini CLI, Aider, OpenCode, Goose, Amp, GitHub Copilot |
| **Local LLM Runtimes** | Ollama, llama.cpp, LM Studio, MLX Server |
| **Infrastructure** | Standalone MCP servers (`@modelcontextprotocol/*`, `fastmcp`), local AI proxies |

Want to add another agent or harness? See [CONTRIBUTING.md](CONTRIBUTING.md) — it's just one classifier entry and a test!

---

## Privacy & Architecture

- **100% Native Swift 6 + SwiftUI** — zero Electron, zero third-party packages, tiny memory footprint
- **Zero Root Required** — powered purely by standard macOS APIs (`libproc`, `sysctl`, `host_statistics64`, `IOKit`)
- **Privacy-First by Construction** — WhatsUp **never** reads or stores API keys, tokens, credentials, or prompt contents. It inspects only a strict whitelist of non-secret model flags/env vars and optional local model metadata fields (toggleable in *Settings → Privacy*)

---

## Build & Install

### Requirements
- **macOS 26 (Tahoe)** or later (Apple Silicon & Intel)
- **Xcode / Swift 6.2+** (for building from source)

### Build from Source

```bash
# 1. Run the full test suite
swift test

# 2. Build release binary and package signed dist/WhatsUp.app
./scripts/build_app.sh

# 3. Launch WhatsUp
open dist/WhatsUp.app
```

To also package a drag-to-Applications `.dmg` for distribution:

```bash
./scripts/build_app.sh --dmg
```

> **Note:** Like macOS Activity Monitor utilities, WhatsUp runs unsandboxed so `libproc` can inspect your user-owned process tree and listening sockets.

---

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘K` | Open Command Palette |
| `⌘1` – `⌘5` | Switch between Agents, Processes, Projects, Ports, Models |
| `⌘F` | Focus filter bar |
| `↑` / `↓` | Move selection across visible rows |
| `←` / `→` | Collapse / expand selected group or agent |
| `Esc` | Dismiss palette, clear filter/selection, or step back in Inspector |
| `⌘\` | Toggle Overview / Inspector sidebar |
| `⌘P` | Pause / Resume live sampling |
| `⌘R` | Force immediate refresh |
| `⌘⇧F` | Quiet Mode (freeze heavy AI workloads / resume all frozen) |
| `⌘⌫` | Stop selected process(es) |
| `⌘⇧C` | Copy secret-free Markdown diagnostic report |
| `⌘⇧D` | Toggle interactive Demo Mode |
| `⌘,` | Open Settings |

---

## License

Open-source under the [MIT License](LICENSE).
