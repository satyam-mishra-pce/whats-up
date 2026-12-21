import SwiftUI
import WhatsUpCore

struct CommandPaletteView: View {
    @Bindable var store: MonitorStore
    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @FocusState private var fieldFocused: Bool

    private struct PaletteItem: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let symbol: String
        let tint: Color
        let shortcut: String?
        let action: () -> Void
    }

    private var items: [PaletteItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var out: [PaletteItem] = []

        // Quick actions
        if !store.snapshot.orphanedProcesses.isEmpty {
            let n = store.snapshot.orphanedProcesses.count
            out.append(PaletteItem(
                id: "act-clean-orphans",
                title: "Stop All Orphaned Processes (\(n))",
                subtitle: "Send SIGTERM to detached AI children",
                symbol: "trash",
                tint: Palette.orphan,
                shortcut: nil
            ) {
                store.stopAllOrphans()
            })
        }

        if store.frozenCount > 0 {
            out.append(PaletteItem(
                id: "act-resume-frozen",
                title: "Resume All Frozen Processes (\(store.frozenCount))",
                subtitle: "Send SIGCONT to paused AI workloads",
                symbol: "play.fill",
                tint: Palette.frozen,
                shortcut: nil
            ) {
                store.resumeAllFrozen()
            })
        } else {
            out.append(PaletteItem(
                id: "act-quiet-mode",
                title: "Quiet Mode — Freeze Heavy AI Workloads",
                subtitle: "Pause builds, tests, and local LLMs without losing state",
                symbol: "snowflake",
                tint: Palette.frozen,
                shortcut: "⌘⇧F"
            ) {
                store.freezeHeavySpawned()
            })
        }

        // Open active ports
        for entry in store.groupedPorts {
            let p = entry.primaryPort
            let name = store.presentation(for: entry.process).title.components(separatedBy: " · ").first ?? entry.process.name
            out.append(PaletteItem(
                id: "port-\(entry.id.pid)-\(p.port)",
                title: "Open :\(String(p.port)) in Browser",
                subtitle: "\(name) · \(entry.process.agentKind?.displayName ?? "AI")",
                symbol: "arrow.up.right.square",
                tint: Palette.memory,
                shortcut: nil
            ) {
                store.openPortInBrowser(p)
            })
        }

        // Switch lenses
        for (idx, tab) in MonitorTab.allCases.enumerated() {
            out.append(PaletteItem(
                id: "tab-\(tab.rawValue)",
                title: "Switch to \(tab.rawValue)",
                subtitle: "View lens",
                symbol: "rectangle.grid.1x2",
                tint: Palette.cpu,
                shortcut: "⌘\(idx + 1)"
            ) {
                store.selectedTab = tab
            })
        }

        // Utilities
        out.append(PaletteItem(
            id: "act-save-history",
            title: "Save 30-Minute History Snapshot",
            subtitle: "Save rolling CPU, RAM, harness & process history to library",
            symbol: "tray.and.arrow.down",
            tint: Palette.cpu,
            shortcut: "⌘⇧S"
        ) {
            store.saveHistoryToLibrary(useFullBuffer: true)
        })

        out.append(PaletteItem(
            id: "act-export-history-json",
            title: "Export History Recording (.json)…",
            subtitle: "Save reloadable 30m telemetry archive to disk",
            symbol: "square.and.arrow.up",
            tint: .secondary,
            shortcut: nil
        ) {
            store.exportHistoryToDisk(format: .json, useFullBuffer: true)
        })

        out.append(PaletteItem(
            id: "act-export-history-md",
            title: "Export History Report (Markdown)…",
            subtitle: "Save peak CPU/RAM & culprit attribution summary",
            symbol: "doc.text",
            tint: .secondary,
            shortcut: nil
        ) {
            store.exportHistoryToDisk(format: .markdown, useFullBuffer: true)
        })

        out.append(PaletteItem(
            id: "act-open-history",
            title: "Open Saved History File…",
            subtitle: "Inspect a previously exported .json recording in History",
            symbol: "clock.arrow.trianglehead.counterclockwise.rotate.90",
            tint: .secondary,
            shortcut: "⌘⇧O"
        ) {
            store.openHistoryFileFromDisk()
        })

        out.append(PaletteItem(
            id: "act-copy-diag",
            title: "Copy Diagnostic Report (Markdown)",
            subtitle: "Secret-free summary of AI CPU, RAM, and processes",
            symbol: "doc.on.clipboard",
            tint: .secondary,
            shortcut: "⌘⇧C"
        ) {
            store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostic report")
        })

        out.append(PaletteItem(
            id: "act-toggle-sidebar",
            title: store.showSidebar ? "Hide Telemetry Sidebar" : "Show Telemetry Sidebar",
            subtitle: "Toggle right-hand panel",
            symbol: "sidebar.right",
            tint: .secondary,
            shortcut: "⌘\\"
        ) {
            withAnimation(Motion.snappy) { store.showSidebar.toggle() }
        })

        out.append(PaletteItem(
            id: "act-toggle-stripes",
            title: store.showStripedRows ? "Disable Striped Table Rows" : "Enable Striped Table Rows",
            subtitle: "Finder-style alternating row shading",
            symbol: "line.3.horizontal",
            tint: .secondary,
            shortcut: nil
        ) {
            store.showStripedRows.toggle()
        })

        out.append(PaletteItem(
            id: "act-demo",
            title: store.showDemoData ? "Exit Demo Data Mode" : "Preview with Demo Data",
            subtitle: "Sample Herdr, T3 Code, Claude, Codex, Pi & Ollama",
            symbol: "sparkles",
            tint: Palette.cpu,
            shortcut: "⌘⇧D"
        ) {
            store.showDemoData.toggle()
        })

        // Jump to any AI process
        for proc in store.snapshot.aiProcesses.prefix(25) {
            let info = store.presentation(for: proc)
            out.append(PaletteItem(
                id: "proc-\(proc.pid)-\(proc.identity.startTimeSec)",
                title: info.title,
                subtitle: "\(proc.category.shortLabel) · \(info.causeTitle) · \(MetricFormat.cpu(store.normalizedCPU(for: proc))) · \(MetricFormat.bytesCompact(proc.memoryBytes))",
                symbol: proc.category.symbolName,
                tint: proc.category.semanticTint,
                shortcut: nil
            ) {
                store.inspect(.process(proc.identity))
            })
        }

        if q.isEmpty {
            return Array(out.prefix(12))
        }
        return Array(out.filter {
            $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }.prefix(12))
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.24)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField("Jump to process, port, agent, or action…", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .focused($fieldFocused)
                        .onSubmit { executeSelected() }
                    Text("ESC")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)

                Divider().opacity(0.25)

                let visible = items
                if visible.isEmpty {
                    Text("No matching commands or processes")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 2) {
                            ForEach(Array(visible.enumerated()), id: \.element.id) { idx, item in
                                let active = idx == min(selectedIndex, visible.count - 1)
                                Button {
                                    item.action()
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: item.symbol)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(active ? Color.white : item.tint)
                                            .frame(width: 22, height: 22)
                                            .background(active ? Color.white.opacity(0.20) : item.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.title)
                                                .font(.system(size: 12.5, weight: .medium))
                                                .foregroundStyle(active ? Color.white : Color.primary)
                                                .lineLimit(1)
                                            Text(item.subtitle)
                                                .font(.system(size: 11))
                                                .foregroundStyle(active ? Color.white.opacity(0.80) : Color.secondary)
                                                .lineLimit(1)
                                        }

                                        Spacer(minLength: 8)

                                        if let sc = item.shortcut {
                                            Text(sc)
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundStyle(active ? Color.white.opacity(0.88) : Color(nsColor: .tertiaryLabelColor))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(active ? Color.white.opacity(0.18) : Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        active ? Palette.selectionBlue : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .onHover { inside in
                                    if inside { selectedIndex = idx }
                                }
                            }
                        }
                        .padding(8)
                    }
                    .scrollEdgeEffectStyle(.soft, for: .bottom)
                    .frame(maxHeight: 332)
                }

                Divider().opacity(0.20)

                HStack(spacing: 14) {
                    hintKey("↑↓", label: "Navigate")
                    hintKey("↵", label: "Run")
                    hintKey("Esc", label: "Close")
                    Spacer()
                    Text("\(items.count) result\(items.count == 1 ? "" : "s")")
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .frame(width: 520)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Color.black.opacity(0.22), radius: 28, y: 12)
            .padding(.top, 56)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .onAppear {
            selectedIndex = 0
            fieldFocused = true
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
        }
        .onKeyPress(.downArrow) {
            let count = items.count
            if count > 0 { selectedIndex = (selectedIndex + 1) % count }
            return .handled
        }
        .onKeyPress(.upArrow) {
            let count = items.count
            if count > 0 { selectedIndex = (selectedIndex - 1 + count) % count }
            return .handled
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
    }

    private func hintKey(_ key: String, label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
        }
    }

    private func executeSelected() {
        let visible = items
        guard !visible.isEmpty else { return }
        let idx = min(selectedIndex, visible.count - 1)
        visible[idx].action()
        dismiss()
    }

    private func dismiss() {
        withAnimation(Motion.resolved(Motion.snappy)) {
            store.showCommandPalette = false
        }
    }
}
