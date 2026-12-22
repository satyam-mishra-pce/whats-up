import AppKit
import Charts
import SwiftUI
import WhatsUpCore

// MARK: - 30-Minute History & Causal Attribution Workspace

struct HistoryTimelineView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: MonitorStore
    @Namespace private var windowPillNS
    @Namespace private var modePillNS

    @State private var hoveredTimestamp: Date? = nil
    @State private var showSavePopover: Bool = false
    @State private var saveNameDraft: String = ""
    @State private var saveNoteDraft: String = ""
    @State private var scrollGate = ScrollHoverGate()

    private var subtleFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.048) : Color.black.opacity(0.038)
    }

    private var activePoints: [HistoryPoint] {
        store.activeHistoryPoints
    }

    private var chartPoints: [HistoryPoint] {
        HistoryAnalyzer.downsampleForCharts(activePoints, maxPoints: 220)
    }

    private var summary: HistoryWindowSummary {
        store.activeHistorySummary
    }

    /// Hovering previews a timestamp live on charts; clicking pins `store.historySelectedTimestamp`.
    private var displayedPoint: HistoryPoint? {
        if let hover = hoveredTimestamp {
            return store.nearestHistoryPoint(to: hover, in: activePoints)
        }
        return store.selectedHistoryPoint
    }

    private var pinnedPoint: HistoryPoint? {
        store.selectedHistoryPoint
    }

    private var isPinnedInPast: Bool {
        guard let selected = store.historySelectedTimestamp,
              let last = activePoints.last?.timestamp else { return false }
        return abs(last.timeIntervalSince(selected)) > 2.0
    }

    var body: some View {
        let pts = activePoints
        let downsampled = chartPoints
        let sum = summary
        let currentPt = displayedPoint
        let tablePt = pinnedPoint

        VStack(spacing: 0) {
            // Top Controls Bar (Timeframe / Saved Archive Banner / Peak Jumpers / Save & Open)
            historyControlBar(points: pts, summary: sum)
                .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
                .padding(.trailing, 14)
                .padding(.top, 4)
                .padding(.bottom, 8)

            Rectangle()
                .fill(Color.primary.opacity(0.10))
                .frame(height: 0.5)

            if pts.isEmpty {
                emptyHistoryState
            } else {
                // Synchronized CPU & RAM Charts
                VStack(spacing: 8) {
                    HistoryMetricChartPanel(
                        kind: .cpu,
                        points: downsampled,
                        totalMemoryBytes: store.activeHistoryTotalMemoryBytes,
                        hoveredTimestamp: $hoveredTimestamp,
                        pinnedTimestamp: Binding(
                            get: { store.historySelectedTimestamp },
                            set: { ts in
                                store.selectHistoryMoment(ts)
                            }
                        ),
                        displayedPoint: currentPt,
                        peakValueText: MetricFormat.cpu(sum.peakAICPUPercent),
                        peakTimestamp: sum.peakCPUPoint?.timestamp
                    )

                    HistoryMetricChartPanel(
                        kind: .memory,
                        points: downsampled,
                        totalMemoryBytes: store.activeHistoryTotalMemoryBytes,
                        hoveredTimestamp: $hoveredTimestamp,
                        pinnedTimestamp: Binding(
                            get: { store.historySelectedTimestamp },
                            set: { ts in
                                store.selectHistoryMoment(ts)
                            }
                        ),
                        displayedPoint: currentPt,
                        peakValueText: MetricFormat.bytesCompact(sum.peakAIRAMBytes),
                        peakTimestamp: sum.peakRAMPoint?.timestamp
                    )

                    if !sum.spikes.isEmpty || !store.runawayAlertsInActiveWindow.isEmpty {
                        spikesRibbon(spikes: sum.spikes, alerts: store.runawayAlertsInActiveWindow)
                    }
                }
                .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
                .padding(.top, 10)
                .padding(.bottom, 10)

                Rectangle()
                    .fill(Color.primary.opacity(0.10))
                    .frame(height: 0.5)

                // Attribution Breakdown Header + Finder-Style Table
                attributionHeader(point: tablePt, summary: sum)
                    .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
                    .padding(.vertical, 7)

                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 0.5)

                attributionTable(point: tablePt, summary: sum)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Top Control Strip

    private func historyControlBar(points: [HistoryPoint], summary: HistoryWindowSummary) -> some View {
        HStack(spacing: 8) {
            if let archive = store.loadedHistoryArchive {
                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.returnToLiveHistory()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("Live")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())

                VStack(alignment: .leading, spacing: 1) {
                    Text(archive.name)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("\(timeRangeLabel(start: summary.startTimestamp, end: summary.endTimestamp)) · \(summary.sampleCount) samples")
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                // Monochrome Liquid Glass timeframe switcher (1m / 5m / 15m / 30m)
                HStack(spacing: 2) {
                    ForEach(TelemetryWindow.allCases) { w in
                        let active = store.telemetryWindow == w
                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.telemetryWindow = w
                                store.selectHistoryMoment(nil, clearCulprit: true)
                            }
                        } label: {
                            Text(w.rawValue)
                                .font(.system(size: 11, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? Color.primary : Color.secondary)
                                .padding(.horizontal, 8.5)
                                .padding(.vertical, 4)
                                .background {
                                    if active {
                                        Capsule()
                                            .fill(Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.11))
                                            .matchedGeometryEffect(id: "history-window-pill", in: windowPillNS)
                                    }
                                }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2.5)
                .glassEffect(.regular.interactive(), in: Capsule())

                if !points.isEmpty {
                    Text("\(timeRangeLabel(start: summary.startTimestamp, end: summary.endTimestamp)) · \(points.count) pts")
                        .font(.system(size: 10.5))
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    if isPinnedInPast && store.loadedHistoryArchive == nil {
                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.selectHistoryMoment(nil, clearCulprit: false)
                            }
                        } label: {
                            Text("Latest")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .help("Jump back to latest live sample")
                    }

                    if summary.peakCPUPoint != nil {
                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.jumpToPeakCPUInHistory()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("Peak CPU")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Text(MetricFormat.cpu(summary.peakAICPUPercent))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.cpu)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .help("Jump scrubber to peak AI CPU moment")
                    }

                    if summary.peakRAMPoint != nil {
                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.jumpToPeakRAMInHistory()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("Peak RAM")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Text(MetricFormat.bytesCompact(summary.peakAIRAMBytes))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.memory)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .help("Jump scrubber to peak AI Memory moment")
                    }

                    // Saved Recordings Library / Open File Menu
                    Menu {
                        if store.loadedHistoryArchive != nil {
                            Button("Return to Live Rolling History") {
                                store.returnToLiveHistory()
                            }
                            Divider()
                        }

                        if store.savedHistorySummaries.isEmpty {
                            Text("No saved snapshots in library")
                        } else {
                            Section("Saved Snapshots") {
                                ForEach(store.savedHistorySummaries.prefix(12)) { item in
                                    Button {
                                        store.loadSavedArchiveFromLibrary(id: item.id)
                                    } label: {
                                        let culpritPart = item.topCulpritSummary.map { " · \($0)" } ?? ""
                                        Text("\(item.name) — \(MetricFormat.cpu(item.peakAICPUPercent)) / \(MetricFormat.bytesCompact(item.peakAIRAMBytes))\(culpritPart)")
                                    }
                                }
                            }
                            if let loaded = store.loadedHistoryArchive,
                               store.savedHistorySummaries.contains(where: { $0.id == loaded.id }) {
                                Divider()
                                Button("Delete \"\(loaded.name)\"", role: .destructive) {
                                    store.deleteSavedArchiveFromLibrary(id: loaded.id)
                                }
                            }
                        }

                        Divider()
                        Button("Open Recording File (.json)…") {
                            store.openHistoryFileFromDisk()
                        }
                        Button("Reveal Saved History Folder") {
                            store.revealSavedHistoryFolder()
                        }
                    } label: {
                        HStack(spacing: 4.5) {
                            Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                                .font(.system(size: 10.5, weight: .medium))
                            Text(store.savedHistorySummaries.isEmpty ? "Open" : "Saved (\(store.savedHistorySummaries.count))")
                                .font(.system(size: 11, weight: .medium))
                                .monospacedDigit()
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .contentShape(Capsule())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .tint(.primary)
                    .fixedSize()
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .help("Open a saved history recording or browse saved snapshots")

                    // Save / Export Controls
                    Button {
                        saveNameDraft = defaultSaveTitle()
                        saveNoteDraft = ""
                        showSavePopover = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 10.5, weight: .medium))
                            Text("Save")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .help("Save up to 30m history to library or export to disk (⌘⇧S)")
                    .popover(isPresented: $showSavePopover, arrowEdge: .bottom) {
                        saveHistoryPopover
                    }
                }
            }
        }
    }

    private var saveHistoryPopover: some View {
        let totalCount = store.loadedHistoryArchive?.points.count ?? store.history.count
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Save Telemetry History")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("Captures CPU, RAM, harnesses, agents, processes & lineage (\(totalCount) samples)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                TextField("Label (e.g. High CPU during build)", text: $saveNameDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                TextField("Optional note about what happened…", text: $saveNoteDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5))
            }

            Button {
                store.saveHistoryToLibrary(
                    name: saveNameDraft,
                    note: saveNoteDraft,
                    useFullBuffer: true
                )
                showSavePopover = false
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "tray.and.arrow.down.fill")
                        .font(.system(size: 11))
                    Text("Save to WhatsUp Library")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Capsule())

            Divider().opacity(0.3)

            VStack(alignment: .leading, spacing: 5) {
                Text("Export to File")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    ForEach(HistoryExportFormat.allCases) { fmt in
                        Button {
                            let name = saveNameDraft
                            let note = saveNoteDraft
                            showSavePopover = false
                            DispatchQueue.main.async {
                                store.exportHistoryToDisk(
                                    format: fmt,
                                    name: name,
                                    note: note,
                                    useFullBuffer: true
                                )
                            }
                        } label: {
                            Text(".\(fmt.fileExtension)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .help("Export as \(fmt.rawValue)")
                    }
                }

                Button {
                    let archive = store.buildHistoryArchive(name: saveNameDraft, note: saveNoteDraft, useFullBuffer: true)
                    store.copyToClipboard(HistoryExporter.exportMarkdown(archive), label: "Copied history report")
                    showSavePopover = false
                } label: {
                    Text("Copy Markdown Incident Report")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())
            }
        }
        .padding(14)
        .frame(width: 288)
    }

    // MARK: - Notable Spikes Quick-Jump Strip

    private func spikesRibbon(spikes: [HistorySpikeEvent], alerts: [RunawayCPUAlert]) -> some View {
        // Deduplicate spikes that coincide with an alerted runaway spike so we don't show duplicate chips
        let filteredSpikes = spikes.filter { spike in
            !alerts.contains { abs($0.spikeTimestamp.timeIntervalSince(spike.timestamp)) < 5.0 && spike.kind == .cpu }
        }

        return ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    Text("Spikes")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .padding(.trailing, 2)

                    ForEach(alerts) { alert in
                        let isSelected = store.historySelectedTimestamp.map {
                            abs($0.timeIntervalSince(alert.spikeTimestamp)) < 3.0
                        } ?? false
                        let culprit = [alert.topOwnerName, alert.topProcessName]
                            .compactMap { $0 }
                            .filter { !$0.isEmpty }
                            .joined(separator: " · ")
                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.inspectRunawayAlertInHistory(alert)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "bell.badge")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text(shortClock(alert.spikeTimestamp))
                                    .font(.system(size: 10, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                Text(culprit.isEmpty ? "Runaway CPU" : culprit)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(MetricFormat.cpu(alert.peakCPUPercent))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.cpu)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                isSelected ? Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.10) : Color.clear,
                                in: Capsule()
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                        .help("Jump to alerted sustained CPU spike")
                    }

                    ForEach(filteredSpikes) { spike in
                        let isSelected = store.historySelectedTimestamp.map {
                            abs($0.timeIntervalSince(spike.timestamp)) < 2.0
                        } ?? false
                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.selectHistoryMoment(spike.timestamp)
                                store.historySelectedOwnerID = spike.ownerID
                                store.historySelectedProcessID = nil
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(shortClock(spike.timestamp))
                                    .font(.system(size: 10, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                Text(spike.culpritTitle)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(spike.valueText)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(spike.kind == .cpu ? Palette.cpu : Palette.memory)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                isSelected ? Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.10) : Color.clear,
                                in: Capsule()
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }

    // MARK: - Attribution Breakdown Header

    private func attributionHeader(point: HistoryPoint?, summary: HistoryWindowSummary) -> some View {
        HStack(spacing: 10) {
            if store.historyBreakdownMode == .summary {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Attribution Across Window")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("\(summary.ownerAggregates.count) harnesses & agents observed · click a row to inspect peak")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            } else if let pt = point {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(isPinnedInPast || store.loadedHistoryArchive != nil ? "Snapshot at \(shortClock(pt.timestamp))" : "Latest · \(shortClock(pt.timestamp))")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Text(relativeAge(pt.timestamp))
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 8) {
                        Text("AI CPU \(MetricFormat.cpu(pt.aiTotalCPUPercent))")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(Palette.cpu)
                        Text("AI RAM \(MetricFormat.bytesCompact(pt.aiTotalMemoryBytes))")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(Palette.memory)
                        Text("\(pt.aiProcessCount) AI procs")
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        if pt.orphanCount > 0 {
                            Text("\(pt.orphanCount) orphan\(pt.orphanCount == 1 ? "" : "s")")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(Palette.orphan)
                        }
                    }
                }
            }

            Spacer(minLength: 8)

            // Sort toggle (CPU / RAM)
            HStack(spacing: 2) {
                sortPill(title: "CPU", active: !store.historySortByMemory) {
                    store.historySortByMemory = false
                }
                sortPill(title: "RAM", active: store.historySortByMemory) {
                    store.historySortByMemory = true
                }
            }
            .padding(2)
            .glassEffect(.regular.interactive(), in: Capsule())

            // Breakdown mode switcher
            HStack(spacing: 2) {
                ForEach(HistoryBreakdownMode.allCases) { mode in
                    let active = store.historyBreakdownMode == mode
                    Button {
                        withAnimation(Motion.resolved(Motion.snappy)) {
                            store.historyBreakdownMode = mode
                        }
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? Color.primary : Color.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background {
                                if active {
                                    Capsule()
                                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.11))
                                        .matchedGeometryEffect(id: "history-mode-pill", in: modePillNS)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .glassEffect(.regular.interactive(), in: Capsule())
        }
    }

    private func sortPill(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? Color.primary : Color.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(
                    active ? Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.11) : Color.clear,
                    in: Capsule()
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Attribution Table (Owners / Processes / Window Summary)

    @ViewBuilder
    private func attributionTable(point: HistoryPoint?, summary: HistoryWindowSummary) -> some View {
        let q = store.trimmedSearchQuery
        let totalMem = max(UInt64(1), point?.systemTotalMemoryBytes ?? store.activeHistoryTotalMemoryBytes)

        switch store.historyBreakdownMode {
        case .owners:
            let owners = filteredAndSortedOwners(from: point?.owners ?? [], query: q)
            let cpuScale = max(20.0, owners.map(\.cpuPercent).max() ?? 20.0)
            VStack(spacing: 0) {
                ownerColumnHeader
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                if owners.isEmpty {
                    tableEmptyNotice(q.isEmpty ? "No attributed AI harnesses or agents at this timestamp" : "No harnesses matching \"\(store.searchQuery)\"")
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(owners.enumerated()), id: \.element.id) { idx, owner in
                                LocalHoverRow(scrollGate: scrollGate) { isHovered in
                                    ownerRow(
                                        owner: owner,
                                        cpuScale: cpuScale,
                                        totalMem: totalMem,
                                        isStriped: store.showStripedRows && idx % 2 == 1,
                                        isHovered: isHovered
                                    )
                                }
                            }
                        }
                        .padding(.bottom, 16)
                    }
                    .scrollEdgeEffectStyle(.soft, for: .bottom)
                    .onScrollPhaseChange { _, phase in
                        scrollGate.setScrolling(phase != .idle)
                    }
                }
            }

        case .processes:
            let procs = filteredAndSortedProcesses(from: point?.processes ?? [], query: q)
            let cpuScale = max(20.0, procs.map(\.cpuPercent).max() ?? 20.0)
            VStack(spacing: 0) {
                processColumnHeader
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                if procs.isEmpty {
                    tableEmptyNotice(q.isEmpty ? "No AI processes recorded at this timestamp" : "No processes matching \"\(store.searchQuery)\"")
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(procs.enumerated()), id: \.element.id) { idx, proc in
                                LocalHoverRow(scrollGate: scrollGate) { isHovered in
                                    processRow(
                                        proc: proc,
                                        cpuScale: cpuScale,
                                        totalMem: totalMem,
                                        isStriped: store.showStripedRows && idx % 2 == 1,
                                        isHovered: isHovered
                                    )
                                }
                            }
                        }
                        .padding(.bottom, 16)
                    }
                    .scrollEdgeEffectStyle(.soft, for: .bottom)
                    .onScrollPhaseChange { _, phase in
                        scrollGate.setScrolling(phase != .idle)
                    }
                }
            }

        case .summary:
            let aggs = filteredAndSortedAggregates(from: summary.ownerAggregates, query: q)
            VStack(spacing: 0) {
                summaryColumnHeader
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                if aggs.isEmpty {
                    tableEmptyNotice(q.isEmpty ? "No attribution recorded in this window yet" : "No harnesses matching \"\(store.searchQuery)\"")
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(aggs.enumerated()), id: \.element.id) { idx, agg in
                                LocalHoverRow(scrollGate: scrollGate) { isHovered in
                                    aggregateRow(
                                        agg: agg,
                                        isStriped: store.showStripedRows && idx % 2 == 1,
                                        isHovered: isHovered
                                    )
                                }
                            }
                        }
                        .padding(.bottom, 16)
                    }
                    .scrollEdgeEffectStyle(.soft, for: .bottom)
                    .onScrollPhaseChange { _, phase in
                        scrollGate.setScrolling(phase != .idle)
                    }
                }
            }
        }
    }

    // MARK: Column Headers

    private var ownerColumnHeader: some View {
        HStack(spacing: 12) {
            Text("Harness / Agent")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Procs")
                .frame(width: 54, alignment: .trailing)
            Text("CPU")
                .foregroundStyle(Palette.cpu)
                .frame(width: 108, alignment: .trailing)
            Text("RAM")
                .foregroundStyle(Palette.memory)
                .frame(width: 108, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
        .frame(height: 28)
    }

    private var processColumnHeader: some View {
        HStack(spacing: 12) {
            Text("Process")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Owner")
                .frame(width: 150, alignment: .leading)
            Text("CPU")
                .foregroundStyle(Palette.cpu)
                .frame(width: 102, alignment: .trailing)
            Text("RAM")
                .foregroundStyle(Palette.memory)
                .frame(width: 102, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
        .frame(height: 28)
    }

    private var summaryColumnHeader: some View {
        HStack(spacing: 12) {
            Text("Harness / Agent")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Avg / Peak CPU")
                .foregroundStyle(Palette.cpu)
                .frame(width: 126, alignment: .trailing)
            Text("Avg / Peak RAM")
                .foregroundStyle(Palette.memory)
                .frame(width: 132, alignment: .trailing)
            Text("Peak At")
                .frame(width: 66, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
        .frame(height: 28)
    }

    // MARK: Table Rows (Strict Finder Selection & Zero Animated Meters)

    private func ownerRow(
        owner: HistoricalOwnerSample,
        cpuScale: Double,
        totalMem: UInt64,
        isStriped: Bool,
        isHovered: Bool
    ) -> some View {
        let isSelected = store.historySelectedOwnerID == owner.id && store.historySelectedProcessID == nil
        let bg = rowSurfaceBackground(
            isSelected: isSelected,
            isCrossLit: false,
            isHovered: isHovered,
            isStriped: isStriped,
            isOrphan: owner.isOrphanGroup,
            colorScheme: colorScheme
        )

        let subtitle: String = {
            var parts: [String] = [owner.kindLabel]
            if !owner.agentNames.isEmpty {
                parts.append(owner.agentNames.prefix(3).joined(separator: ", "))
            }
            if let model = owner.modelNames.first {
                parts.append(model)
            }
            if let top = owner.topProcessTitle, !top.isEmpty, top != owner.title {
                parts.append("Top: \(top)")
            }
            return parts.joined(separator: " · ")
        }()

        return HStack(spacing: 12) {
            HStack(spacing: 9) {
                ownerIcon(agentKind: owner.agentKind, hostAppName: owner.hostAppName, isOrphan: owner.isOrphanGroup, size: 22)
                    .environment(\.isRowSelected, isSelected)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(owner.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : (owner.isOrphanGroup ? Palette.orphan : Color.primary))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.80) : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text("\(owner.processCount)")
                .font(.system(size: 11.5))
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                .frame(width: 54, alignment: .trailing)

            VStack(alignment: .trailing, spacing: 3) {
                Text(MetricFormat.cpu(owner.cpuPercent))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : (owner.cpuPercent >= 1.0 ? Palette.cpu : Color.secondary))
                MeterBar(
                    ratio: owner.cpuPercent / max(1.0, cpuScale),
                    tint: isSelected ? Color.white : Palette.cpu,
                    trackTint: isSelected ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
            }
            .frame(width: 108, alignment: .trailing)

            VStack(alignment: .trailing, spacing: 3) {
                Text(MetricFormat.bytesCompact(owner.totalMemoryBytes))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : Palette.memory)
                MeterBar(
                    ratio: Double(owner.totalMemoryBytes) / Double(totalMem),
                    tint: isSelected ? Color.white : Palette.memory,
                    trackTint: isSelected ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
            }
            .frame(width: 108, alignment: .trailing)
        }
        .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
        .frame(height: store.rowDensity.groupRowHeight)
        .background(
            RoundedRectangle(cornerRadius: WorkspaceLayout.selectionCornerRadius, style: .continuous)
                .fill(bg)
                .padding(.horizontal, isSelected ? WorkspaceLayout.selectionInset : 0)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            store.historySelectedOwnerID = owner.id
            store.historySelectedProcessID = nil
            if !store.showSidebar { store.showSidebar = true }
        }
    }

    private func processRow(
        proc: HistoricalProcessSample,
        cpuScale: Double,
        totalMem: UInt64,
        isStriped: Bool,
        isHovered: Bool
    ) -> some View {
        let isSelected = store.historySelectedProcessID == proc.id
        let bg = rowSurfaceBackground(
            isSelected: isSelected,
            isCrossLit: false,
            isHovered: isHovered,
            isStriped: isStriped,
            isOrphan: proc.isOrphaned,
            colorScheme: colorScheme
        )

        let subtitle: String = {
            var parts: [String] = [proc.category.shortLabel]
            if let proj = proc.projectName, !proj.isEmpty { parts.append(proj) }
            if let model = proc.modelName, !model.isEmpty { parts.append(model) }
            parts.append("PID \(String(proc.pid))")
            return parts.joined(separator: " · ")
        }()

        return HStack(spacing: 12) {
            HStack(spacing: 9) {
                processIcon(for: proc, size: 20)
                    .environment(\.isRowSelected, isSelected)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(proc.displayTitle)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(isSelected ? Color.white : (proc.isOrphaned ? Palette.orphan : Color.primary))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.80) : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(proc.fullAttributionLabel)
                .font(.system(size: 11.5))
                .foregroundStyle(isSelected ? Color.white.opacity(0.90) : Color.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: 150, alignment: .leading)

            VStack(alignment: .trailing, spacing: 3) {
                Text(MetricFormat.cpu(proc.cpuPercent))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : (proc.cpuPercent >= 1.0 ? Palette.cpu : Color.secondary))
                MeterBar(
                    ratio: proc.cpuPercent / max(1.0, cpuScale),
                    tint: isSelected ? Color.white : Palette.cpu,
                    trackTint: isSelected ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
            }
            .frame(width: 102, alignment: .trailing)

            VStack(alignment: .trailing, spacing: 3) {
                Text(MetricFormat.bytesCompact(proc.memoryBytes))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : Palette.memory)
                MeterBar(
                    ratio: Double(proc.memoryBytes) / Double(totalMem),
                    tint: isSelected ? Color.white : Palette.memory,
                    trackTint: isSelected ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
            }
            .frame(width: 102, alignment: .trailing)
        }
        .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
        .frame(height: store.rowDensity.rowHeight)
        .background(
            RoundedRectangle(cornerRadius: WorkspaceLayout.selectionCornerRadius, style: .continuous)
                .fill(bg)
                .padding(.horizontal, isSelected ? WorkspaceLayout.selectionInset : 0)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            store.historySelectedProcessID = proc.id
            if !store.showSidebar { store.showSidebar = true }
        }
    }

    private func aggregateRow(
        agg: HistoricalOwnerAggregate,
        isStriped: Bool,
        isHovered: Bool
    ) -> some View {
        let isSelected = store.historySelectedOwnerID == agg.id && store.historySelectedProcessID == nil
        let bg = rowSurfaceBackground(
            isSelected: isSelected,
            isCrossLit: false,
            isHovered: isHovered,
            isStriped: isStriped,
            isOrphan: agg.isOrphanGroup,
            colorScheme: colorScheme
        )

        let peakTs = store.historySortByMemory ? agg.peakMemoryTimestamp : agg.peakCPUTimestamp
        let subtitle: String = {
            var parts: [String] = [agg.kindLabel]
            let pct = Int((agg.presenceRatio * 100).rounded())
            parts.append("Active \(pct)% of window")
            if !agg.topProcessNames.isEmpty {
                parts.append(agg.topProcessNames.prefix(2).joined(separator: ", "))
            }
            return parts.joined(separator: " · ")
        }()

        return HStack(spacing: 12) {
            HStack(spacing: 9) {
                ownerIcon(agentKind: agg.agentKind, hostAppName: agg.hostAppName, isOrphan: agg.isOrphanGroup, size: 22)
                    .environment(\.isRowSelected, isSelected)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(agg.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : (agg.isOrphanGroup ? Palette.orphan : Color.primary))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.80) : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 4) {
                Text(MetricFormat.cpu(agg.avgCPUPercent))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.76) : Color.secondary)
                Text("/")
                    .foregroundStyle(isSelected ? Color.white.opacity(0.45) : Color(nsColor: .tertiaryLabelColor))
                Text(MetricFormat.cpu(agg.peakCPUPercent))
                    .fontWeight(.semibold)
                    .foregroundStyle(isSelected ? Color.white : Palette.cpu)
            }
            .font(.system(size: 11.5))
            .monospacedDigit()
            .frame(width: 126, alignment: .trailing)

            HStack(spacing: 4) {
                Text(MetricFormat.bytesCompact(agg.avgMemoryBytes))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.76) : Color.secondary)
                Text("/")
                    .foregroundStyle(isSelected ? Color.white.opacity(0.45) : Color(nsColor: .tertiaryLabelColor))
                Text(MetricFormat.bytesCompact(agg.peakMemoryBytes))
                    .fontWeight(.semibold)
                    .foregroundStyle(isSelected ? Color.white : Palette.memory)
            }
            .font(.system(size: 11.5))
            .monospacedDigit()
            .frame(width: 132, alignment: .trailing)

            Text(shortClock(peakTs))
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                .frame(width: 66, alignment: .trailing)
        }
        .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
        .frame(height: store.rowDensity.groupRowHeight)
        .background(
            RoundedRectangle(cornerRadius: WorkspaceLayout.selectionCornerRadius, style: .continuous)
                .fill(bg)
                .padding(.horizontal, isSelected ? WorkspaceLayout.selectionInset : 0)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(Motion.resolved(Motion.snappy)) {
                store.selectHistoryMoment(peakTs)
                store.historySelectedOwnerID = agg.id
                store.historySelectedProcessID = nil
                if !store.showSidebar { store.showSidebar = true }
            }
        }
    }

    // MARK: Helpers

    private var emptyHistoryState: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.tertiary)
            Text("Collecting 30-Minute Telemetry History")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary)
            Text("WhatsUp continuously records AI CPU, RAM, harnesses, agents, and processes for up to 30 minutes so you can inspect past spikes or save recordings.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            HStack(spacing: 8) {
                Button {
                    store.openHistoryFileFromDisk()
                } label: {
                    Text("Open Saved Recording…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())

                if !store.showDemoData {
                    Button {
                        store.showDemoData = true
                    } label: {
                        Text("Preview 30m Demo History")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 64)
    }

    private func tableEmptyNotice(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 40)
    }

    private func filteredAndSortedOwners(from owners: [HistoricalOwnerSample], query: String) -> [HistoricalOwnerSample] {
        let filtered = query.isEmpty ? owners : owners.filter { o in
            o.title.lowercased().contains(query) ||
            o.kindLabel.lowercased().contains(query) ||
            o.agentNames.contains { $0.lowercased().contains(query) } ||
            o.modelNames.contains { $0.lowercased().contains(query) } ||
            o.projectNames.contains { $0.lowercased().contains(query) } ||
            (o.topProcessTitle?.lowercased().contains(query) ?? false)
        }
        return filtered.sorted { lhs, rhs in
            if store.historySortByMemory {
                if lhs.totalMemoryBytes != rhs.totalMemoryBytes { return lhs.totalMemoryBytes > rhs.totalMemoryBytes }
                return lhs.cpuPercent > rhs.cpuPercent
            } else {
                if abs(lhs.cpuPercent - rhs.cpuPercent) > 0.25 { return lhs.cpuPercent > rhs.cpuPercent }
                return lhs.totalMemoryBytes > rhs.totalMemoryBytes
            }
        }
    }

    private func filteredAndSortedProcesses(from procs: [HistoricalProcessSample], query: String) -> [HistoricalProcessSample] {
        let filtered = query.isEmpty ? procs : procs.filter { p in
            p.displayTitle.lowercased().contains(query) ||
            p.name.lowercased().contains(query) ||
            p.fullAttributionLabel.lowercased().contains(query) ||
            (p.modelName?.lowercased().contains(query) ?? false) ||
            (p.projectName?.lowercased().contains(query) ?? false) ||
            p.commandLine.lowercased().contains(query) ||
            String(p.pid).contains(query) ||
            p.ports.contains { String($0).contains(query.replacingOccurrences(of: ":", with: "")) }
        }
        return filtered.sorted { lhs, rhs in
            if store.historySortByMemory {
                if lhs.memoryBytes != rhs.memoryBytes { return lhs.memoryBytes > rhs.memoryBytes }
                return lhs.cpuPercent > rhs.cpuPercent
            } else {
                if abs(lhs.cpuPercent - rhs.cpuPercent) > 0.25 { return lhs.cpuPercent > rhs.cpuPercent }
                return lhs.memoryBytes > rhs.memoryBytes
            }
        }
    }

    private func filteredAndSortedAggregates(from aggs: [HistoricalOwnerAggregate], query: String) -> [HistoricalOwnerAggregate] {
        let filtered = query.isEmpty ? aggs : aggs.filter { a in
            a.title.lowercased().contains(query) ||
            a.kindLabel.lowercased().contains(query) ||
            a.agentNames.contains { $0.lowercased().contains(query) } ||
            a.modelNames.contains { $0.lowercased().contains(query) } ||
            a.topProcessNames.contains { $0.lowercased().contains(query) }
        }
        return filtered.sorted { lhs, rhs in
            if store.historySortByMemory {
                if lhs.peakMemoryBytes != rhs.peakMemoryBytes { return lhs.peakMemoryBytes > rhs.peakMemoryBytes }
                return lhs.peakCPUPercent > rhs.peakCPUPercent
            } else {
                if abs(lhs.peakCPUPercent - rhs.peakCPUPercent) > 0.5 { return lhs.peakCPUPercent > rhs.peakCPUPercent }
                return lhs.peakMemoryBytes > rhs.peakMemoryBytes
            }
        }
    }

    private func defaultSaveTitle() -> String {
        let df = DateFormatter()
        df.dateFormat = "MMM d, HH:mm"
        let spanMins: Int = {
            let secs = summary.spanSeconds
            return max(1, Int((secs / 60.0).rounded()))
        }()
        if let peakOwner = summary.peakCPUPoint?.owners.first {
            return "\(df.string(from: Date())) · \(peakOwner.title) (\(spanMins)m)"
        }
        return "\(df.string(from: Date())) (\(spanMins)m)"
    }
}

// MARK: - Synchronized Interactive CPU / RAM Timeline Chart Panel

private struct HistoryMetricChartPanel: View {
    enum MetricKind {
        case cpu
        case memory
    }

    @Environment(\.colorScheme) private var colorScheme
    let kind: MetricKind
    let points: [HistoryPoint]
    let totalMemoryBytes: UInt64
    @Binding var hoveredTimestamp: Date?
    @Binding var pinnedTimestamp: Date?
    let displayedPoint: HistoryPoint?
    let peakValueText: String
    let peakTimestamp: Date?

    private var subtleFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.042) : Color.black.opacity(0.032)
    }

    private var tint: Color {
        kind == .cpu ? Palette.cpu : Palette.memory
    }

    private var xDomain: ClosedRange<Date> {
        guard let first = points.first?.timestamp, let last = points.last?.timestamp else {
            let now = Date()
            return now.addingTimeInterval(-60)...now
        }
        if last <= first {
            return first...first.addingTimeInterval(1)
        }
        return first...last
    }

    private var maxY: Double {
        switch kind {
        case .cpu:
            let peak = points.map { max($0.systemCPUPercent, $0.aiTotalCPUPercent) }.max() ?? 0
            return max(25.0, min(100.0, peak * 1.15))
        case .memory:
            let totalGB = max(1.0, Double(totalMemoryBytes) / 1_073_741_824.0)
            let peakGB = points.map { Double(max($0.systemUsedMemoryBytes, $0.aiTotalMemoryBytes)) / 1_073_741_824.0 }.max() ?? 0
            return max(totalGB, peakGB * 1.05)
        }
    }

    var body: some View {
        let hoveredPt = hoveredTimestamp.flatMap { nearest(to: $0) }
        let pinnedPt = pinnedTimestamp.flatMap { nearest(to: $0) }

        VStack(alignment: .leading, spacing: 5) {
            // Compact chart header
            HStack(spacing: 8) {
                Text(kind == .cpu ? "CPU Usage" : "Memory Usage")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                if let pt = displayedPoint {
                    if kind == .cpu {
                        Text(MetricFormat.cpu(pt.aiTotalCPUPercent))
                            .font(.system(size: 12.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.cpu)
                        Text("of \(MetricFormat.cpu(pt.systemCPUPercent)) Mac")
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    } else {
                        Text(MetricFormat.bytesCompact(pt.aiTotalMemoryBytes))
                            .font(.system(size: 12.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.memory)
                        Text("of \(MetricFormat.bytesCompact(pt.systemUsedMemoryBytes)) / \(MetricFormat.bytesCompact(max(totalMemoryBytes, pt.systemTotalMemoryBytes)))")
                            .font(.system(size: 10.5))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }

                    if hoveredTimestamp != nil {
                        Text("· \(shortClock(pt.timestamp))")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 6)

                HStack(spacing: 8) {
                    if let peakTs = peakTimestamp {
                        Text("Peak \(peakValueText) at \(shortClock(peakTs))")
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)
                    }
                    HStack(spacing: 6) {
                        Text("AI")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(tint)
                        Text("Mac")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            if points.count >= 2 {
                Chart {
                    ForEach(points, id: \.timestamp) { pt in
                        AreaMark(
                            x: .value("Time", pt.timestamp),
                            yStart: .value("Base", 0),
                            yEnd: .value("Mac", macValue(pt))
                        )
                        .foregroundStyle(Color.secondary.opacity(0.08))
                        .interpolationMethod(.monotone)
                    }

                    ForEach(points, id: \.timestamp) { pt in
                        LineMark(
                            x: .value("Time", pt.timestamp),
                            y: .value("Mac", macValue(pt)),
                            series: .value("Series", "Mac")
                        )
                        .foregroundStyle(Color.secondary.opacity(0.34))
                        .lineStyle(StrokeStyle(lineWidth: 1.0))
                        .interpolationMethod(.monotone)
                    }

                    ForEach(points, id: \.timestamp) { pt in
                        AreaMark(
                            x: .value("Time", pt.timestamp),
                            yStart: .value("Base", 0),
                            yEnd: .value("AI", aiValue(pt))
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [tint.opacity(0.30), tint.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.monotone)
                    }

                    ForEach(points, id: \.timestamp) { pt in
                        LineMark(
                            x: .value("Time", pt.timestamp),
                            y: .value("AI", aiValue(pt)),
                            series: .value("Series", "AI")
                        )
                        .foregroundStyle(tint)
                        .lineStyle(StrokeStyle(lineWidth: 1.7))
                        .interpolationMethod(.monotone)
                    }

                    if let pin = pinnedPt {
                        RuleMark(x: .value("Pinned", pin.timestamp))
                            .foregroundStyle(Color.primary.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 1.2))
                        PointMark(x: .value("Pinned", pin.timestamp), y: .value("AI", aiValue(pin)))
                            .foregroundStyle(tint)
                            .symbolSize(34)
                    }

                    if let hover = hoveredPt, hover.timestamp != pinnedPt?.timestamp {
                        RuleMark(x: .value("Hover", hover.timestamp))
                            .foregroundStyle(Color.primary.opacity(0.24))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        PointMark(x: .value("Hover", hover.timestamp), y: .value("AI", aiValue(hover)))
                            .foregroundStyle(tint.opacity(0.8))
                            .symbolSize(24)
                    }
                }
                .chartXScale(domain: xDomain)
                .chartYScale(domain: 0...maxY)
                .chartLegend(.hidden)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.primary.opacity(0.05))
                        if let date = value.as(Date.self) {
                            AxisValueLabel(collisionResolution: .greedy) {
                                Text(shortClockNoSeconds(date))
                                    .font(.system(size: 9.5))
                                    .monospacedDigit()
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: [0, maxY * 0.5, maxY]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color.primary.opacity(0.06))
                        if let num = value.as(Double.self), num > 0 {
                            AxisValueLabel {
                                Text(kind == .cpu ? "\(Int(num.rounded()))%" : "\(Int(num.rounded()))G")
                                    .font(.system(size: 9))
                                    .monospacedDigit()
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
                .chartPlotStyle { plot in
                    plot.clipped()
                }
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        Color.clear
                            .contentShape(Rectangle())
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let loc):
                                    if let date: Date = proxy.value(atX: loc.x) {
                                        hoveredTimestamp = date
                                    }
                                case .ended:
                                    hoveredTimestamp = nil
                                }
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let clampedX = min(geo.size.width, max(0, value.location.x))
                                        if let date: Date = proxy.value(atX: clampedX) {
                                            pinnedTimestamp = date
                                            hoveredTimestamp = date
                                        }
                                    }
                                    .onEnded { _ in
                                        hoveredTimestamp = nil
                                    }
                            )
                    }
                }
                .padding(.top, 4)
                .padding(.trailing, 4)
                .frame(height: kind == .cpu ? 88 : 82)
                .transaction { $0.animation = nil }
            } else {
                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 1)
                    .frame(height: 76)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(subtleFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func aiValue(_ pt: HistoryPoint) -> Double {
        switch kind {
        case .cpu: pt.aiTotalCPUPercent
        case .memory: Double(pt.aiTotalMemoryBytes) / 1_073_741_824.0
        }
    }

    private func macValue(_ pt: HistoryPoint) -> Double {
        switch kind {
        case .cpu: pt.systemCPUPercent
        case .memory: Double(pt.systemUsedMemoryBytes) / 1_073_741_824.0
        }
    }

    private func nearest(to target: Date) -> HistoryPoint? {
        guard !points.isEmpty else { return nil }
        var lo = 0
        var hi = points.count - 1
        while lo < hi {
            let mid = (lo + hi) / 2
            if points[mid].timestamp < target {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        let cand = points[lo]
        if lo > 0 {
            let prev = points[lo - 1]
            if abs(prev.timestamp.timeIntervalSince(target)) <= abs(cand.timestamp.timeIntervalSince(target)) {
                return prev
            }
        }
        return cand
    }
}

// MARK: - Trailing Liquid Glass Sidebar: Historical Moment & Culprit Inspector

struct HistoryInspectorContent: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: MonitorStore
    @State private var showSavePopover: Bool = false
    @State private var saveNameDraft: String = ""
    @State private var saveNoteDraft: String = ""
    private let dockButtonHeight: CGFloat = 32

    private var subtleFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.048) : Color.black.opacity(0.04)
    }

    private var currentPoint: HistoryPoint? {
        store.selectedHistoryPoint
    }

    private var selectedProcess: HistoricalProcessSample? {
        guard let pid = store.historySelectedProcessID else { return nil }
        return currentPoint?.processes.first { $0.id == pid }
    }

    private var selectedOwner: HistoricalOwnerSample? {
        guard let oid = store.historySelectedOwnerID else { return nil }
        return currentPoint?.owners.first { $0.id == oid }
    }

    var body: some View {
        let pt = currentPoint
        let sum = store.activeHistorySummary

        VStack(spacing: 0) {
            // Sticky Header
            headerView(point: pt)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 11)

            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    if let proc = selectedProcess, let pt {
                        historicalProcessDetail(proc: proc, point: pt)
                    } else if let owner = selectedOwner, let pt {
                        historicalOwnerDetail(owner: owner, point: pt, summary: sum)
                    } else if let pt {
                        historicalMomentOverview(point: pt, summary: sum)
                    } else {
                        Text("Select or scrub any point on the timeline to inspect what caused CPU or RAM usage.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)

            // Pinned Bottom Save / Export Dock (equal width & 32pt height)
            Rectangle().fill(Color.primary.opacity(0.09)).frame(height: 0.5)
            footerDock
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
        }
    }

    @ViewBuilder
    private func headerView(point: HistoryPoint?) -> some View {
        HStack(alignment: .center, spacing: 8) {
            if selectedProcess != nil || selectedOwner != nil {
                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        if store.historySelectedProcessID != nil {
                            store.historySelectedProcessID = nil
                        } else {
                            store.historySelectedOwnerID = nil
                        }
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 26, height: 26)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Circle())
                .help("Back to moment overview")
            }

            if let proc = selectedProcess {
                processIcon(for: proc, size: 22)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(proc.displayTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(proc.isOrphaned ? Palette.orphan : .primary)
                        .lineLimit(1)
                    Text("\(proc.fullAttributionLabel) · \(point.map { shortClock($0.timestamp) } ?? "")")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else if let owner = selectedOwner {
                ownerIcon(agentKind: owner.agentKind, hostAppName: owner.hostAppName, isOrphan: owner.isOrphanGroup, size: 22)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(owner.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(owner.isOrphanGroup ? Palette.orphan : .primary)
                        .lineLimit(1)
                    Text("\(owner.kindLabel) · \(point.map { shortClock($0.timestamp) } ?? "")")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(point.map { "Moment · \(shortClock($0.timestamp))" } ?? "History Inspector")
                        .font(.system(size: 14.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(momentSubtitle(point: point))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)
        }
    }

    private func momentSubtitle(point: HistoryPoint?) -> String {
        if let archive = store.loadedHistoryArchive {
            return archive.name
        }
        guard let pt = point else { return "Up to 30m rolling telemetry" }
        return "\(relativeAge(pt.timestamp)) · \(store.telemetryWindow.rawValue) window"
    }

    // MARK: Mode A: Moment Overview

    private func historicalMomentOverview(point: HistoryPoint, summary: HistoryWindowSummary) -> some View {
        let gpuVal = point.gpuUtilizationPercent.map { "\(Int($0.rounded()))%" } ?? "—"
        let pressureColor: Color = {
            switch point.memoryPressureLevel {
            case .normal: .primary
            case .warn: Palette.warning
            case .critical: Palette.orphan
            }
        }()

        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]

        return VStack(alignment: .leading, spacing: 12) {
            // Fixed 2×2 borderless left-aligned stat tiles (matches Overview style strictly)
            LazyVGrid(columns: columns, spacing: 8) {
                vitalTile(label: "AI CPU", value: MetricFormat.cpu(point.aiTotalCPUPercent), color: Palette.cpu)
                vitalTile(label: "AI Memory", value: MetricFormat.bytesCompact(point.aiTotalMemoryBytes), color: Palette.memory)
                vitalTile(label: "Pressure", value: point.memoryPressureLevel.label, color: pressureColor)
                vitalTile(label: "GPU", value: gpuVal, color: point.gpuUtilizationPercent == nil ? .secondary : .primary)
            }

            VStack(alignment: .leading, spacing: 5) {
                infoRow("Mac Total CPU", MetricFormat.cpu(point.systemCPUPercent))
                infoRow("AI Core / Spawned", "\(MetricFormat.cpu(point.aiSelfCPUPercent)) / \(MetricFormat.cpu(point.aiSpawnedCPUPercent))")
                infoRow("Mac Used RAM", MetricFormat.bytesCompact(point.systemUsedMemoryBytes))
                infoRow("Swap Used", point.swapUsedBytes >= 1_048_576 ? MetricFormat.bytesCompact(point.swapUsedBytes) : "0 MB")
                infoRow("Disk I/O", MetricFormat.bytesPerSec(point.aiDiskBytesPerSec))
                infoRow("AI Processes", "\(point.aiProcessCount) (\(point.activeAgentCount) active agents)")
            }

            // Top Culprits at this timestamp
            if !point.owners.isEmpty {
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                VStack(alignment: .leading, spacing: 7) {
                    Text("Top Attribution at \(shortClock(point.timestamp))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    GlassEffectContainer(spacing: 6) {
                        VStack(spacing: 5) {
                            ForEach(point.owners.prefix(5)) { owner in
                                Button {
                                    withAnimation(Motion.resolved(Motion.snappy)) {
                                        store.historySelectedOwnerID = owner.id
                                        store.historySelectedProcessID = nil
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        ownerIcon(agentKind: owner.agentKind, hostAppName: owner.hostAppName, isOrphan: owner.isOrphanGroup, size: 18)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(owner.title)
                                                .font(.system(size: 11.5, weight: .medium))
                                                .foregroundStyle(owner.isOrphanGroup ? Palette.orphan : .primary)
                                                .lineLimit(1)
                                            if let top = owner.topProcessTitle, !top.isEmpty, top != owner.title {
                                                Text(top)
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer(minLength: 4)
                                        VStack(alignment: .trailing, spacing: 1) {
                                            Text(MetricFormat.cpu(owner.cpuPercent))
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .monospacedDigit()
                                                .foregroundStyle(Palette.cpu)
                                            Text(MetricFormat.bytesCompact(owner.totalMemoryBytes))
                                                .font(.system(size: 10))
                                                .monospacedDigit()
                                                .foregroundStyle(Palette.memory)
                                        }
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 8.5, weight: .semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                }
            }

            // Activity Events in Window
            let events = Array(store.activeHistoryEvents.prefix(5))
            if !events.isEmpty {
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Events in Window")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    GlassEffectContainer(spacing: 5) {
                        VStack(spacing: 5) {
                            ForEach(events) { ev in
                                Button {
                                    withAnimation(Motion.resolved(Motion.snappy)) {
                                        let targetTs = ev.jumpTimestamp ?? ev.timestamp
                                        if store.loadedHistoryArchive != nil {
                                            store.selectHistoryMoment(targetTs)
                                        } else {
                                            store.jumpToHistorySpike(
                                                at: targetTs,
                                                sustainedSeconds: 60,
                                                processName: ev.culpritProcessName,
                                                pid: ev.culpritProcessPID
                                            )
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(ev.title)
                                                .font(.system(size: 11.5, weight: .medium))
                                                .foregroundStyle(ev.kind == "Orphan" ? Palette.orphan : .primary)
                                                .lineLimit(1)
                                            Text(ev.detail)
                                                .font(.system(size: 10))
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 6)
                                        Text(shortClock(ev.jumpTimestamp ?? ev.timestamp))
                                            .font(.system(size: 10))
                                            .monospacedDigit()
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5.5)
                                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .help("Jump to this event in History")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Mode B: Historical Owner (Harness / Agent) Detail

    private func historicalOwnerDetail(
        owner: HistoricalOwnerSample,
        point: HistoryPoint,
        summary: HistoryWindowSummary
    ) -> some View {
        let agg = summary.ownerAggregates.first { $0.id == owner.id }
        let matchingProcs = point.processes.filter { p in
            if owner.isOrphanGroup {
                return p.isOrphaned && (owner.agentKind == nil || p.agentKind == owner.agentKind)
            }
            if let hk = p.harnessKind, hk == owner.agentKind { return true }
            if let ak = p.agentKind, ak == owner.agentKind { return true }
            return p.harnessName == owner.title || p.ownerLabel == owner.title
        }

        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]

        return VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: columns, spacing: 8) {
                vitalTile(label: "CPU at \(shortClock(point.timestamp))", value: MetricFormat.cpu(owner.cpuPercent), color: Palette.cpu)
                vitalTile(label: "RAM at \(shortClock(point.timestamp))", value: MetricFormat.bytesCompact(owner.totalMemoryBytes), color: Palette.memory)
                vitalTile(label: "Window Peak CPU", value: MetricFormat.cpu(agg?.peakCPUPercent ?? owner.cpuPercent), color: Palette.cpu)
                vitalTile(label: "Window Peak RAM", value: MetricFormat.bytesCompact(agg?.peakMemoryBytes ?? owner.totalMemoryBytes), color: Palette.memory)
            }

            if let agg {
                HStack(spacing: 6) {
                    Button {
                        withAnimation(Motion.resolved(Motion.snappy)) {
                            store.selectHistoryMoment(agg.peakCPUTimestamp)
                        }
                    } label: {
                        Text("Peak CPU · \(shortClock(agg.peakCPUTimestamp))")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())

                    Button {
                        withAnimation(Motion.resolved(Motion.snappy)) {
                            store.selectHistoryMoment(agg.peakMemoryTimestamp)
                        }
                    } label: {
                        Text("Peak RAM · \(shortClock(agg.peakMemoryTimestamp))")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                infoRow("Self / Spawned RAM", "\(MetricFormat.bytesCompact(owner.selfMemoryBytes)) / \(MetricFormat.bytesCompact(owner.spawnedMemoryBytes))")
                infoRow("Processes", "\(owner.processCount)")
                if !owner.agentNames.isEmpty {
                    infoRow("Nested Agents", owner.agentNames.joined(separator: ", "))
                }
                if !owner.modelNames.isEmpty {
                    infoRow("Models", owner.modelNames.joined(separator: ", "))
                }
                if !owner.projectNames.isEmpty {
                    infoRow("Projects", owner.projectNames.joined(separator: ", "))
                }
                if owner.diskBytesPerSec > 0 {
                    infoRow("Disk I/O", MetricFormat.bytesPerSec(owner.diskBytesPerSec))
                }
            }

            if !matchingProcs.isEmpty {
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Processes at \(shortClock(point.timestamp)) (\(matchingProcs.count))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    GlassEffectContainer(spacing: 6) {
                        VStack(spacing: 5) {
                            ForEach(matchingProcs.prefix(10)) { proc in
                                Button {
                                    withAnimation(Motion.resolved(Motion.snappy)) {
                                        store.historySelectedProcessID = proc.id
                                    }
                                } label: {
                                    HStack(spacing: 7) {
                                        processIcon(for: proc, size: 16)
                                        Text(proc.displayTitle)
                                            .font(.system(size: 11.5, weight: .medium))
                                            .foregroundStyle(proc.isOrphaned ? Palette.orphan : .primary)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text(MetricFormat.cpu(proc.cpuPercent))
                                            .font(.system(size: 10.5, weight: .medium))
                                            .monospacedDigit()
                                            .foregroundStyle(Palette.cpu)
                                        Text(MetricFormat.bytesCompact(proc.memoryBytes))
                                            .font(.system(size: 10.5, weight: .medium))
                                            .monospacedDigit()
                                            .foregroundStyle(Palette.memory)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 8.5, weight: .semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Mode C: Historical Process Detail

    private func historicalProcessDetail(proc: HistoricalProcessSample, point: HistoryPoint) -> some View {
        let isStillAlive = store.snapshot.allProcesses.contains { $0.identity == proc.processIdentity }
        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]

        return VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: columns, spacing: 8) {
                vitalTile(label: "CPU (Total Mac)", value: MetricFormat.cpu(proc.cpuPercent), color: Palette.cpu)
                vitalTile(label: "Footprint RAM", value: MetricFormat.bytesCompact(proc.memoryBytes), color: Palette.memory)
            }

            if isStillAlive {
                Button {
                    withAnimation(Motion.resolved(Motion.smooth)) {
                        store.selectedTab = .processes
                        store.inspect(.process(proc.processIdentity))
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.right.circle")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("Inspect Live Process (PID \(String(proc.pid)))")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())
            }

            VStack(alignment: .leading, spacing: 5) {
                infoRow("Captured At", "\(shortClock(point.timestamp)) (\(relativeAge(point.timestamp)))")
                infoRow("Owner", proc.fullAttributionLabel)
                infoRow("Category", proc.category.rawValue)
                infoRow("PID", String(proc.pid))
                infoRow("CPU (1-core scale)", MetricFormat.cpu(proc.rawCPUPercent))
                if let model = proc.modelName {
                    infoRow("Model", model)
                }
                if let session = proc.sessionName {
                    infoRow("Session", session)
                } else if let pane = proc.paneIdentifier {
                    infoRow("Pane / Thread", pane)
                }
                if let project = proc.projectName {
                    infoRow("Project", project)
                }
                if !proc.ports.isEmpty {
                    infoRow("Ports", proc.ports.map { ":\($0)" }.joined(separator: ", "))
                }
                if proc.diskBytesPerSec > 0 {
                    infoRow("Disk I/O", MetricFormat.bytesPerSec(proc.diskBytesPerSec))
                }
            }

            if !proc.lineage.isEmpty {
                Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Causal Lineage")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(proc.lineage.enumerated()), id: \.offset) { idx, hop in
                            HStack(spacing: 5) {
                                if idx > 0 {
                                    Image(systemName: "arrow.turn.down.right")
                                        .font(.system(size: 8.5, weight: .semibold))
                                        .foregroundStyle(.tertiary)
                                        .padding(.leading, CGFloat(min(idx - 1, 3)) * 10)
                                }
                                Text(hop)
                                    .font(.system(size: 11, weight: idx == proc.lineage.count - 1 ? .semibold : .regular))
                                    .foregroundStyle(idx == proc.lineage.count - 1 ? .primary : .secondary)
                            }
                        }
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(subtleFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }

            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Command")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        store.copyToClipboard(proc.commandLine, label: "Copied command")
                    } label: {
                        Text("Copy")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
                Text(proc.commandLine)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(5)
            }
        }
    }

    // MARK: Footer Dock

    private var footerDock: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    let df = DateFormatter()
                    df.dateFormat = "MMM d, HH:mm"
                    saveNameDraft = "\(df.string(from: Date())) (30m)"
                    saveNoteDraft = ""
                    showSavePopover = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.system(size: 11, weight: .medium))
                        Text("Save Snapshot")
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())
                .popover(isPresented: $showSavePopover, arrowEdge: .top) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Save to History Library")
                            .font(.system(size: 12.5, weight: .semibold))
                        TextField("Label", text: $saveNameDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))
                        TextField("Optional note…", text: $saveNoteDraft)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5))
                        Button {
                            store.saveHistoryToLibrary(name: saveNameDraft, note: saveNoteDraft, useFullBuffer: true)
                            showSavePopover = false
                        } label: {
                            Text("Save")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                    }
                    .padding(12)
                    .frame(width: 244)
                }

                Menu {
                    Button("Export JSON Recording (.json)…") {
                        store.exportHistoryToDisk(format: .json, useFullBuffer: true)
                    }
                    Button("Export Markdown Report (.md)…") {
                        store.exportHistoryToDisk(format: .markdown, useFullBuffer: true)
                    }
                    Button("Export CSV Timeline (.csv)…") {
                        store.exportHistoryToDisk(format: .csv, useFullBuffer: true)
                    }
                    Divider()
                    Button("Copy Markdown Report") {
                        let archive = store.buildHistoryArchive(useFullBuffer: true)
                        store.copyToClipboard(HistoryExporter.exportMarkdown(archive), label: "Copied history report")
                    }
                    Divider()
                    Button("Open Recording File…") {
                        store.openHistoryFileFromDisk()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .medium))
                        Text("Export")
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
                    .contentShape(Capsule())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .tint(.primary)
                .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
                .glassEffect(.regular.interactive(), in: Capsule())
            }
        }
    }

    private func vitalTile(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func infoRow(_ key: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(key)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

// MARK: - Shared Icon & Time Formatting Helpers

@MainActor
@ViewBuilder
private func ownerIcon(agentKind: AgentKind?, hostAppName: String?, isOrphan: Bool, size: CGFloat) -> some View {
    if isOrphan {
        EntityIconView(category: .orphan, size: size)
    } else if let kind = agentKind, kind != .unknownAI {
        EntityIconView(agentKind: kind, size: size)
    } else if let host = hostAppName, !host.isEmpty {
        EntityIconView(hostAppName: host, size: size)
    } else {
        EntityIconView(category: .runtime, size: size)
    }
}

@MainActor
@ViewBuilder
private func processIcon(for proc: HistoricalProcessSample, size: CGFloat) -> some View {
    if proc.role == .agentCore, let kind = proc.agentKind, kind != .unknownAI {
        EntityIconView(agentKind: kind, size: size)
    } else {
        EntityIconView(category: proc.category, size: size)
    }
}

private func shortClock(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm:ss"
    return f.string(from: date)
}

private func shortClockNoSeconds(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}

private func timeRangeLabel(start: Date?, end: Date?) -> String {
    guard let s = start, let e = end else { return "Collecting…" }
    return "\(shortClockNoSeconds(s)) – \(shortClockNoSeconds(e))"
}

private func relativeAge(_ date: Date) -> String {
    let s = max(0, Int(Date().timeIntervalSince(date)))
    if s < 5 { return "just now" }
    if s < 60 { return "\(s)s ago" }
    let m = s / 60
    if m < 60 { return "\(m)m ago" }
    let h = m / 60
    return "\(h)h \(m % 60)m ago"
}
