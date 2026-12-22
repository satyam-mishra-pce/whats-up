import Charts
import SwiftUI
import WhatsUpCore

// MARK: - Flagship Trailing Liquid Glass Sidebar (Overview <-> Group Inspector <-> Process Inspector)

struct RightPanelView: View {
    @Bindable var store: MonitorStore

    private var activeScreenKey: String {
        if store.selectedTab == .history {
            if let pid = store.historySelectedProcessID {
                return "hist-proc-\(pid)"
            }
            if let oid = store.historySelectedOwnerID {
                return "hist-owner-\(oid)"
            }
            return "hist-moment"
        }
        switch store.inspectorTarget {
        case .process(let id):
            if store.snapshot.allProcesses.contains(where: { $0.identity == id }) {
                return "proc-\(id.pid)-\(id.startTimeSec)"
            }
            return "overview"
        case .harnessGroup(let id):
            return store.harnessTreeGroups.contains(where: { $0.id == id }) ? "hgrp-\(id)" : "overview"
        case .serviceBucket(let id):
            return store.serviceBucket(id: id) != nil ? "bkt-\(id)" : "overview"
        case .harnessBranch(let id):
            return store.harnessTreeBranches.contains(where: { $0.id == id }) ? "hbr-\(id)" : "overview"
        case .agentSession(let id):
            return store.knownAgentSessions.contains(where: { $0.id == id }) ? "ags-\(id)" : "overview"
        case .project(let id):
            return store.projectGroups.contains(where: { $0.id == id }) ? "prj-\(id)" : "overview"
        case .model(let id):
            return store.modelGroups.contains(where: { $0.id == id }) ? "mdl-\(id)" : "overview"
        case nil:
            return "overview"
        }
    }

    private var screenTransition: AnyTransition {
        let forward = store.inspectorTransitionForward
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: forward ? 24 : -24)),
            removal: .opacity.combined(with: .offset(x: forward ? -16 : 16))
        )
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            currentContent
                .id(activeScreenKey)
                .transition(screenTransition)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .animation(Motion.resolved(.easeOut(duration: 0.20)), value: activeScreenKey)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private var currentContent: some View {
        if store.selectedTab == .history {
            HistoryInspectorContent(store: store)
        } else {
            switch store.inspectorTarget {
            case .process(let id):
                if let proc = store.snapshot.allProcesses.first(where: { $0.identity == id }) {
                    ProcessInspectorContent(store: store, process: proc)
                } else {
                    OverviewPanelContent(store: store)
                }

            case .harnessGroup(let groupID):
                if let group = store.harnessTreeGroups.first(where: { $0.id == groupID }) {
                    GroupInspectorContent(store: store, group: .harnessGroup(group))
                } else {
                    OverviewPanelContent(store: store)
                }

            case .serviceBucket(let bucketID):
                if let bucket = store.serviceBucket(id: bucketID) {
                    GroupInspectorContent(store: store, group: .serviceBucket(bucket))
                } else {
                    OverviewPanelContent(store: store)
                }

            case .harnessBranch(let branchID):
                if let branch = store.harnessTreeBranches.first(where: { $0.id == branchID }) {
                    GroupInspectorContent(store: store, group: .harnessBranch(branch))
                } else {
                    OverviewPanelContent(store: store)
                }

            case .agentSession(let sessionID):
                if let session = store.knownAgentSessions.first(where: { $0.id == sessionID }) {
                    GroupInspectorContent(store: store, group: .agentSession(session))
                } else {
                    OverviewPanelContent(store: store)
                }

            case .project(let projID):
                if let project = store.projectGroups.first(where: { $0.id == projID }) {
                    GroupInspectorContent(store: store, group: .project(project))
                } else {
                    OverviewPanelContent(store: store)
                }

            case .model(let modelID):
                if let model = store.modelGroups.first(where: { $0.id == modelID }) {
                    GroupInspectorContent(store: store, group: .model(model))
                } else {
                    OverviewPanelContent(store: store)
                }

            case nil:
                OverviewPanelContent(store: store)
            }
        }
    }
}

// MARK: - Mode 1: Calm System Overview (Laid Directly on Sheet, Zero Nested Outlined Cards)

private struct OverviewPanelContent: View {
    @Bindable var store: MonitorStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var timeWindowNS
    @State private var hoveredMemSegment: String?
    @State private var showCPUInfoPopover: Bool = false
    @State private var showRAMInfoPopover: Bool = false

    private var subtleFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.048) : Color.black.opacity(0.04)
    }

    var body: some View {
        let sys = store.snapshot.system
        let aiCPU = store.snapshot.aiNormalizedCPUPercent
        let totalCPU = max(store.displayTotalCPUPercent, aiCPU)
        let aiSelfCPU = store.normalizedCPU(raw: store.snapshot.aiSelfCPUPercent)
        let aiSpawnedCPU = store.normalizedCPU(raw: store.snapshot.aiSpawnedCPUPercent)
        let usedGB = String(format: "%.1f", Double(sys.usedMemoryBytes) / 1_073_741_824.0)
        let totalGB = String(format: "%.0f", (Double(sys.totalMemoryBytes) / 1_073_741_824.0).rounded())
        let ramUsedPct = sys.memoryPressureRatio * 100.0
        let historySlice = store.overviewSparklineHistory
        let windowLabel = store.telemetryWindow.rawValue
        let chipSubtitle: String = {
            let base = "\(shortChipName(sys.chipName)) · \(sys.coreCount) cores"
            if sys.thermalLevel != .nominal {
                return "\(base) · \(sys.thermalLevel.label)"
            }
            return base
        }()

        VStack(spacing: 0) {
            // Sticky Header directly on sheet (no global i button; Liquid Glass time switcher)
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text("Overview")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(chipSubtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(sys.thermalLevel == .critical ? Palette.orphan : .secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                overviewTimeSwitcher
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 11)

            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 11) {
                    // 1. Charts Section ABOVE Stats — CPU & RAM Side-by-Side in a Single Row
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top, spacing: 10) {
                            // Left: AI CPU Chart Column
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 4) {
                                    Text("AI CPU")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.secondary)
                                    Spacer(minLength: 2)
                                    chartInfoButton(
                                        tooltip: cpuTooltipSummary(aiSelfCPU: aiSelfCPU, aiSpawnedCPU: aiSpawnedCPU, totalCPU: totalCPU, cores: sys.coreCount),
                                        isPresented: $showCPUInfoPopover
                                    ) {
                                        cpuInfoPopover(aiCPU: aiCPU, aiSelfCPU: aiSelfCPU, aiSpawnedCPU: aiSpawnedCPU, totalCPU: totalCPU, cores: sys.coreCount)
                                    }
                                }

                                HStack(alignment: .center, spacing: 6) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(MetricFormat.cpu(aiCPU))
                                            .font(.system(size: 19, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(Palette.cpu)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                            .contentTransition(reduceMotion ? .identity : .numericText(value: aiCPU))

                                        Text("of \(MetricFormat.cpu(totalCPU))")
                                            .font(.system(size: 10.5))
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    CPUPieChartView(
                                        slices: store.overviewCPUDonutSlices(),
                                        totalCPUPercent: totalCPU,
                                        coreCount: sys.coreCount,
                                        size: 46,
                                        innerRatio: 0.76,
                                        showLegend: false,
                                        interactive: false,
                                        externalHoveredID: nil,
                                        centerTextOverride: "\(Int(totalCPU.rounded()))%",
                                        centerCaptionOverride: nil
                                    )
                                }

                                CPUSparklineView(
                                    history: historySlice,
                                    height: 48,
                                    showsLegend: true,
                                    interactive: true,
                                    compactLegend: true,
                                    windowLabel: windowLabel
                                )
                                .onTapGesture {
                                    withAnimation(Motion.resolved(Motion.snappy)) {
                                        store.selectedTab = .history
                                    }
                                }
                                .help("Click to open full 30-minute History timeline")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Rectangle()
                                .fill(Color.primary.opacity(0.08))
                                .frame(width: 0.5)
                                .padding(.vertical, 2)

                            // Right: AI Memory Chart Column
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 4) {
                                    Text("AI Memory")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.secondary)
                                    Spacer(minLength: 2)
                                    chartInfoButton(
                                        tooltip: ramTooltipSummary(sys: sys, totalGB: totalGB),
                                        isPresented: $showRAMInfoPopover
                                    ) {
                                        ramInfoPopover(sys: sys, totalGB: totalGB)
                                    }
                                }

                                HStack(alignment: .center, spacing: 6) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(MetricFormat.bytesCompact(store.snapshot.aiTotalMemoryBytes))
                                            .font(.system(size: 19, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(Palette.memory)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                            .contentTransition(reduceMotion ? .identity : .numericText(value: Double(store.snapshot.aiTotalMemoryBytes)))

                                        Text("\(usedGB)/\(totalGB) GB")
                                            .font(.system(size: 10.5))
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    CPUPieChartView(
                                        slices: store.overviewRAMDonutSlices(),
                                        totalCPUPercent: ramUsedPct,
                                        coreCount: sys.coreCount,
                                        size: 46,
                                        innerRatio: 0.76,
                                        showLegend: false,
                                        interactive: false,
                                        externalHoveredID: nil,
                                        centerTextOverride: "\(Int(ramUsedPct.rounded()))%",
                                        centerCaptionOverride: nil
                                    )
                                }

                                RAMSparklineView(
                                    history: historySlice,
                                    totalMemoryBytes: sys.totalMemoryBytes,
                                    height: 48,
                                    showsLegend: true,
                                    interactive: true,
                                    compactLegend: true,
                                    windowLabel: windowLabel
                                )
                                .onTapGesture {
                                    withAnimation(Motion.resolved(Motion.snappy)) {
                                        store.selectedTab = .history
                                    }
                                }
                                .help("Click to open full 30-minute History timeline")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .fixedSize(horizontal: false, vertical: true)

                        memoryCompositionBar(sys: sys)
                    }

                    Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                    // 2. Fixed 2×2 Borderless Left-Aligned Vital Boxes (Zero Outline, Zero Layout Shift)
                    vitalsBoxes(sys: sys)

                    if !store.categoryCounts.isEmpty {
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                        // 3. Minimal Categories Section (Clickable Liquid Glass items)
                        categoriesSection
                    }

                    Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                    // 4. Minimal Recent Activity Section (Clickable live items in Liquid Glass)
                    recentActivitySection
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
    }

    private var overviewTimeSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(TelemetryWindow.allCases) { w in
                let active = store.telemetryWindow == w
                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.telemetryWindow = w
                    }
                } label: {
                    Text(w.rawValue)
                        .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Color.primary : Color.secondary)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 4)
                        .background {
                            if active {
                                Capsule()
                                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.11))
                                    .matchedGeometryEffect(id: "overview-time-pill", in: timeWindowNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .glassEffect(.regular.interactive(), in: Capsule())
    }

    private func chartInfoButton<PopoverContent: View>(
        tooltip: String,
        isPresented: Binding<Bool>,
        @ViewBuilder popoverContent: @escaping () -> PopoverContent
    ) -> some View {
        Button {
            isPresented.wrappedValue.toggle()
        } label: {
            Image(systemName: "info")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 18)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .help(tooltip)
        .popover(isPresented: isPresented, arrowEdge: .bottom) {
            popoverContent()
        }
    }

    private func cpuTooltipSummary(aiSelfCPU: Double, aiSpawnedCPU: Double, totalCPU: Double, cores: Int) -> String {
        "AI Core \(MetricFormat.cpu(aiSelfCPU)) · Spawned \(MetricFormat.cpu(aiSpawnedCPU))\nTotal Mac \(MetricFormat.cpu(totalCPU)) across \(cores) cores"
    }

    private func ramTooltipSummary(sys: SystemMetricsSnapshot, totalGB: String) -> String {
        "AI Core \(MetricFormat.bytesCompact(store.snapshot.aiSelfMemoryBytes)) · Spawned \(MetricFormat.bytesCompact(store.snapshot.aiSpawnedMemoryBytes))\nFree \(MetricFormat.bytesCompact(sys.freeMemoryBytes)) of \(totalGB) GB"
    }

    private func cpuInfoPopover(aiCPU: Double, aiSelfCPU: Double, aiSpawnedCPU: Double, totalCPU: Double, cores: Int) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("CPU Breakdown")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            popoverStatRow("AI Core", MetricFormat.cpu(aiSelfCPU))
            popoverStatRow("AI Spawned", MetricFormat.cpu(aiSpawnedCPU))
            popoverStatRow("AI Total", MetricFormat.cpu(aiCPU), valueColor: Palette.cpu)

            Divider().opacity(0.35)

            popoverStatRow("System Total", MetricFormat.cpu(totalCPU))
            popoverStatRow("CPU Cores", "\(cores)")
        }
        .padding(12)
        .frame(width: 214)
    }

    private func ramInfoPopover(sys: SystemMetricsSnapshot, totalGB: String) -> some View {
        let aiBytes = min(sys.usedMemoryBytes, store.snapshot.aiTotalMemoryBytes)
        let otherActive = sys.activeMemoryBytes > aiBytes ? sys.activeMemoryBytes - aiBytes : 0

        return VStack(alignment: .leading, spacing: 7) {
            Text("Memory Breakdown")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            popoverStatRow("AI Core", MetricFormat.bytesCompact(store.snapshot.aiSelfMemoryBytes))
            popoverStatRow("AI Spawned", MetricFormat.bytesCompact(store.snapshot.aiSpawnedMemoryBytes))
            popoverStatRow("AI Total", MetricFormat.bytesCompact(store.snapshot.aiTotalMemoryBytes), valueColor: Palette.memory)

            Divider().opacity(0.35)

            popoverStatRow("Active (Other)", MetricFormat.bytesCompact(otherActive))
            popoverStatRow("Wired", MetricFormat.bytesCompact(sys.wiredMemoryBytes))
            popoverStatRow("Compressed", MetricFormat.bytesCompact(sys.compressedMemoryBytes))
            popoverStatRow("Free", MetricFormat.bytesCompact(sys.freeMemoryBytes))
            popoverStatRow("Physical RAM", "\(totalGB) GB")
        }
        .padding(12)
        .frame(width: 222)
    }

    private func popoverStatRow(_ label: String, _ value: String, valueColor: Color = .primary) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(valueColor)
        }
    }

    private var categoriesSection: some View {
        let columns = [
            GridItem(.flexible(), spacing: 6),
            GridItem(.flexible(), spacing: 6)
        ]

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Categories")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(store.snapshot.aiProcesses.count)")
                    .font(.system(size: 10.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }

            GlassEffectContainer(spacing: 6) {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(store.categoryCounts, id: \.category) { item in
                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.selectedTab = .processes
                                store.selectedCategoryFilter = item.category
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: item.category.symbolName)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(item.category.semanticTint)
                                    .frame(width: 14)
                                Text(item.category.pluralLabel)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text("\(item.count)")
                                    .font(.system(size: 11, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6.5)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
    }

    private var recentActivitySection: some View {
        let events = Array(store.recentEvents.prefix(4))

        return VStack(alignment: .leading, spacing: 7) {
            Text("Recent Activity")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            if events.isEmpty {
                Text("No recent process activity")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 4)
            } else {
                GlassEffectContainer(spacing: 6) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(events) { ev in
                            let liveTarget: ProcessIdentity? = {
                                guard let id = ev.processIdentity,
                                      store.snapshot.allProcesses.contains(where: { $0.identity == id }) else {
                                    return nil
                                }
                                return id
                            }()

                            if let jumpTs = ev.historyJumpTimestamp, ev.kind == .runawayCPU {
                                Button {
                                    withAnimation(Motion.resolved(Motion.snappy)) {
                                        store.jumpToHistorySpike(
                                            at: jumpTs,
                                            sustainedSeconds: TimeInterval(max(1, store.watchdogRunawaySustainMinutes) * 60),
                                            processName: ev.culpritProcessName,
                                            pid: ev.culpritProcessPID
                                        )
                                    }
                                } label: {
                                    recentEventRowContent(ev, isInteractive: true)
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .help("Jump straight to this spike in History")
                            } else if let liveTarget {
                                Button {
                                    withAnimation(Motion.resolved(Motion.smooth)) {
                                        store.inspect(.process(liveTarget))
                                    }
                                } label: {
                                    recentEventRowContent(ev, isInteractive: true)
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            } else if let jumpTs = ev.historyJumpTimestamp {
                                Button {
                                    withAnimation(Motion.resolved(Motion.snappy)) {
                                        store.jumpToHistorySpike(
                                            at: jumpTs,
                                            sustainedSeconds: 60,
                                            processName: ev.culpritProcessName,
                                            pid: ev.culpritProcessPID
                                        )
                                    }
                                } label: {
                                    recentEventRowContent(ev, isInteractive: true)
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .help("Inspect this moment in History")
                            } else {
                                recentEventRowContent(ev, isInteractive: false)
                            }
                        }
                    }
                }
            }
        }
    }

    private func recentEventRowContent(_ ev: ActivityEvent, isInteractive: Bool) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(ev.title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ev.kind == .orphaned ? Palette.orphan : .primary)
                    .lineLimit(1)
                Text(ev.detail)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Text(relativeTime(ev.timestamp))
                .font(.system(size: 10))
                .monospacedDigit()
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, isInteractive ? 9 : 4)
        .padding(.vertical, isInteractive ? 5 : 3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func vitalsBoxes(sys: SystemMetricsSnapshot) -> some View {
        let pressureColor: Color = {
            switch sys.memoryPressureLevel {
            case .normal: .primary
            case .warn: Palette.warning
            case .critical: Palette.orphan
            }
        }()

        let gpuValue: String = {
            if let gpu = sys.gpuUtilizationPercent {
                return "\(Int(gpu.rounded()))%"
            }
            return "—"
        }()

        // Fixed 4-tile 2×2 grid so overview metrics never jump between 3 and 4 tiles.
        let items: [(label: String, value: String, color: Color)] = [
            ("Pressure", sys.memoryPressureLevel.label, pressureColor),
            ("Swap", sys.swapUsedBytes >= 1_048_576 ? MetricFormat.bytesCompact(sys.swapUsedBytes) : "0 MB", .primary),
            ("Disk", MetricFormat.bytesPerSec(store.snapshot.aiTotalDiskBytesPerSec), .primary),
            ("GPU", gpuValue, sys.gpuUtilizationPercent == nil ? .secondary : .primary)
        ]

        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]

        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(items, id: \.label) { item in
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.label)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(item.value)
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(item.color)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private func memoryCompositionBar(sys: SystemMetricsSnapshot) -> some View {
        let total = max(1.0, Double(sys.totalMemoryBytes))
        let aiBytes = Double(min(sys.usedMemoryBytes, store.snapshot.aiTotalMemoryBytes))
        let otherActive = max(0, Double(sys.activeMemoryBytes) - aiBytes)
        let wired = Double(sys.wiredMemoryBytes)
        let compressed = Double(sys.compressedMemoryBytes)

        let rawSegments: [(label: String, bytes: Double, color: Color)] = [
            ("AI", aiBytes, Palette.memory),
            ("Active", otherActive, Palette.cpu.opacity(0.55)),
            ("Wired", wired, Palette.warning.opacity(0.65)),
            ("Compressed", compressed, Color(nsColor: .systemPurple).opacity(0.55))
        ]
        let usedSum = rawSegments.reduce(0.0) { $0 + $1.bytes }
        let denom = max(total, usedSum)
        let visibleSegments = rawSegments.filter { ($0.bytes / denom) > 0.006 }

        return VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                let spacing: CGFloat = 1.5
                let totalGap = CGFloat(max(0, visibleSegments.count - 1)) * spacing
                let usableW = max(0, geo.size.width - totalGap)
                HStack(spacing: spacing) {
                    ForEach(visibleSegments, id: \.label) { seg in
                        let w = max(2, usableW * min(1, seg.bytes / denom))
                        Rectangle()
                            .fill(seg.color)
                            .frame(width: w)
                            .onHover { inside in
                                hoveredMemSegment = inside ? "\(seg.label): \(MetricFormat.bytesCompact(UInt64(seg.bytes)))" : nil
                            }
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: geo.size.width, alignment: .leading)
                .background(Color.primary.opacity(0.08))
                .clipShape(Capsule())
            }
            .frame(height: 5)

            HStack {
                if let hovered = hoveredMemSegment {
                    Text(hovered)
                        .font(.system(size: 10, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("AI · Active · Wired · Compressed")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                Spacer()
                Text("Free \(MetricFormat.bytesCompact(sys.freeMemoryBytes))")
                    .font(.system(size: 9.5))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            .frame(height: 13)
        }
    }

    private func shortChipName(_ raw: String) -> String {
        raw.replacingOccurrences(of: "Apple ", with: "")
    }

    private func relativeTime(_ date: Date) -> String {
        let s = max(0, Int(Date().timeIntervalSince(date)))
        if s < 5 { return "now" }
        if s < 60 { return "\(s)s" }
        return "\(s / 60)m"
    }
}

// MARK: - Mode 2: Group Inspector (Harness / Service Bucket / Agent Session / Project / Model)

private enum GroupInspectorKind {
    case harnessGroup(HarnessTreeGroup)
    case serviceBucket(HarnessServiceBucket)
    case harnessBranch(HarnessTreeBranch)
    case agentSession(AgentSessionSummary)
    case project(ProjectGroup)
    case model(ModelGroup)
}

private struct GroupInspectorContent: View {
    @Bindable var store: MonitorStore
    let group: GroupInspectorKind
    @State private var showAllProcesses: Bool = false
    private let dockButtonHeight: CGFloat = 32

    private var title: String {
        switch group {
        case .harnessGroup(let g): g.title
        case .serviceBucket(let b): b.kind.title
        case .harnessBranch(let b): b.primarySession.agentKind.displayName
        case .agentSession(let s): s.agentKind.displayName
        case .project(let p): p.displayName
        case .model(let m): m.displayName
        }
    }

    private var subtitle: String {
        switch group {
        case .harnessGroup(let g):
            var parts: [String] = []
            if !g.agents.isEmpty {
                parts.append("\(g.agents.count) agent\(g.agents.count == 1 ? "" : "s")")
            }
            if !g.serviceBuckets.isEmpty {
                parts.append("\(g.serviceBuckets.count) service categor\(g.serviceBuckets.count == 1 ? "y" : "ies")")
            }
            parts.append("\(g.totalProcessCount) process\(g.totalProcessCount == 1 ? "" : "es")")
            return parts.joined(separator: " · ")
        case .serviceBucket(let b):
            return "\(b.harnessName) · \(b.processes.count) service\(b.processes.count == 1 ? "" : "s")"
        case .harnessBranch(let b):
            if b.isHarnessContainer {
                return "\(b.nestedAgentSessions.count) agents · \(b.totalProcessCount) processes"
            }
            return b.primarySession.subtitle
        case .agentSession(let s):
            var parts: [String] = []
            if let h = s.harnessName, h != s.agentKind.displayName { parts.append(h) }
            if let name = s.sessionName { parts.append(name) }
            else if let pane = s.paneIdentifier { parts.append(pane) }
            if !s.projectName.isEmpty { parts.append(s.projectName) }
            return parts.isEmpty ? "Agent Session" : parts.joined(separator: " · ")
        case .project(let p):
            return "\(p.agentNames.joined(separator: ", ")) · \(p.processes.count) processes"
        case .model(let m):
            return "\(m.agentNames.joined(separator: ", ")) · \(m.processes.count) processes"
        }
    }

    private var badge: (String, Color) {
        switch group {
        case .harnessGroup(let g):
            if g.isOrphanGroup { return ("Orphan", Palette.orphan) }
            if g.agentKind?.isLocalInference == true { return ("Local LLM", ProcessCategory.localLLM.semanticTint) }
            if g.isWorkspaceHarness { return (g.badgeText, Palette.cpu) }
            return (g.badgeText, ProcessCategory.agent.semanticTint)
        case .serviceBucket(let b):
            return (b.kind.compactTitle, b.kind.semanticTint)
        case .harnessBranch(let b):
            if b.primarySession.isOrphanGroup { return ("Orphan", Palette.orphan) }
            if b.primarySession.agentKind.isWorkspaceHarness { return ("Harness", Palette.cpu) }
            if b.primarySession.agentKind.isLocalInference { return ("Local LLM", ProcessCategory.localLLM.semanticTint) }
            return ("Agent", ProcessCategory.agent.semanticTint)
        case .agentSession(let s):
            return (s.sessionName ?? "Agent", ProcessCategory.agent.semanticTint)
        case .project:
            return ("Project", Palette.cpu)
        case .model(let m):
            let isLocal = m.processes.contains { $0.agentKind?.isLocalInference == true }
            return (isLocal ? "Local Model" : "Cloud Model", isLocal ? ProcessCategory.localLLM.semanticTint : Palette.cpu)
        }
    }

    private var allProcesses: [MonitoredProcess] {
        switch group {
        case .harnessGroup(let g):
            return store.sortProcesses(g.allProcesses)
        case .serviceBucket(let b):
            return b.processes
        case .harnessBranch(let b):
            var out: [MonitoredProcess] = []
            for s in b.allSessions {
                if let sp = s.selfProcess { out.append(sp) }
                out.append(contentsOf: s.spawnedProcesses)
            }
            return store.sortProcesses(out)
        case .agentSession(let s):
            var out: [MonitoredProcess] = []
            if let sp = s.selfProcess { out.append(sp) }
            out.append(contentsOf: s.spawnedProcesses)
            return store.sortProcesses(out)
        case .project(let p):
            return p.processes
        case .model(let m):
            return m.processes
        }
    }

    private var selfMemory: UInt64 {
        switch group {
        case .harnessGroup(let g): g.selfMemoryBytes
        case .serviceBucket(let b): b.kind == .coreRuntime ? b.totalMemoryBytes : 0
        case .harnessBranch(let b): b.selfMemoryBytes
        case .agentSession(let s): s.selfMemoryBytes
        case .project(let p): p.selfMemoryBytes
        case .model(let m): m.selfMemoryBytes
        }
    }

    private var spawnedMemory: UInt64 {
        switch group {
        case .harnessGroup(let g): g.spawnedMemoryBytes
        case .serviceBucket(let b): b.kind == .coreRuntime ? 0 : b.totalMemoryBytes
        case .harnessBranch(let b): b.spawnedMemoryBytes
        case .agentSession(let s): s.spawnedMemoryBytes
        case .project(let p): p.spawnedMemoryBytes
        case .model(let m): m.spawnedMemoryBytes
        }
    }

    private var totalCPU: Double {
        switch group {
        case .harnessGroup(let g): store.normalizedCPU(raw: g.totalCPUPercent)
        case .serviceBucket(let b): store.normalizedCPU(raw: b.totalCPUPercent)
        case .harnessBranch(let b): store.normalizedCPU(raw: b.totalCPUPercent)
        case .agentSession(let s): store.normalizedCPU(raw: s.totalCPUPercent)
        case .project(let p): store.normalizedCPU(raw: p.totalCPUPercent)
        case .model(let m): store.normalizedCPU(raw: m.totalCPUPercent)
        }
    }

    private var ports: [ListeningPort] {
        switch group {
        case .harnessGroup(let g): return g.allPorts
        case .serviceBucket(let b): return b.allPorts
        case .harnessBranch(let b): return b.allPorts
        case .agentSession(let s): return s.allPorts
        case .project(let p): return p.ports
        case .model(let m):
            var seen = Set<ListeningPort>()
            return m.processes.flatMap(\.listeningPorts).filter { seen.insert($0).inserted }.sorted { $0.port < $1.port }
        }
    }

    private var workingDir: String? {
        let dir: String
        switch group {
        case .harnessGroup(let g): dir = g.workingDirectory
        case .serviceBucket: dir = ""
        case .harnessBranch(let b): dir = b.primarySession.workingDirectory
        case .agentSession(let s): dir = s.workingDirectory
        case .project(let p): dir = p.workingDirectory
        case .model: dir = ""
        }
        guard !dir.isEmpty, dir != "/", dir != NSHomeDirectory() else { return nil }
        let comps = URL(fileURLWithPath: dir).pathComponents
        if comps.count == 3 && comps[1] == "Users" { return nil }
        return dir
    }

    @ViewBuilder
    private var heroIcon: some View {
        switch group {
        case .harnessGroup(let g):
            if let kind = g.agentKind {
                EntityIconView(agentKind: kind, size: 36)
            } else if let host = g.hostAppName {
                EntityIconView(hostAppName: host, size: 36)
            } else {
                EntityIconView(category: g.fallbackCategory, size: 36)
            }
        case .serviceBucket(let b):
            EntityIconView(bucketKind: b.kind, size: 36)
        case .harnessBranch(let b):
            EntityIconView(agentKind: b.primarySession.agentKind, size: 36)
        case .agentSession(let s):
            EntityIconView(agentKind: s.agentKind, size: 36)
        case .project:
            EntityIconView(symbol: "folder.fill", tint: Palette.cpu, size: 36)
        case .model(let m):
            if let kind = m.processes.first(where: { $0.agentKind?.isLocalInference == true })?.agentKind {
                EntityIconView(agentKind: kind, size: 36)
            } else {
                EntityIconView(category: .agent, size: 36)
            }
        }
    }

    var body: some View {
        let procs = allProcesses
        let combined = store.combinedHistory(for: procs)
        let totalMem = selfMemory + spawnedMemory
        let totalMemD = max(1.0, Double(totalMem))

        VStack(spacing: 0) {
            // Sticky Header
            HStack {
                Button {
                    withAnimation(Motion.resolved(Motion.smooth)) {
                        store.popInspector()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(store.inspectorBackStack.isEmpty ? "Overview" : "Back")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())

                Spacer()

                Text(badge.0)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(badge.0 == "Orphan" ? Palette.orphan : .secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Rectangle().fill(Color.primary.opacity(0.09)).frame(height: 0.5)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Hero Identity
                    HStack(spacing: 11) {
                        heroIcon
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .font(.system(size: 15.5, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            Text(subtitle)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }

                    // Dual Hero KPI Pair
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Total CPU")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                            Text(MetricFormat.cpu(totalCPU))
                                .font(.system(size: 21, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.cpu)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Total RAM")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                            Text(MetricFormat.bytesCompact(totalMem))
                                .font(.system(size: 21, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.memory)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    // Self vs Spawned Split Bar
                    if selfMemory > 0 && spawnedMemory > 0 {
                        VStack(alignment: .leading, spacing: 5) {
                            SplitBar(
                                selfRatio: Double(selfMemory) / totalMemD,
                                spawnedRatio: Double(spawnedMemory) / totalMemD,
                                tint: Palette.memory,
                                height: 6
                            )
                            HStack {
                                Text("Self / Core \(MetricFormat.bytesCompact(selfMemory))")
                                    .font(.system(size: 10.5))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("Spawned \(MetricFormat.bytesCompact(spawnedMemory))")
                                    .font(.system(size: 10.5))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Combined Group Scrubbable Sparklines
                    HStack(spacing: 8) {
                        MiniProcessSparklineCard(
                            title: "CPU",
                            value: MetricFormat.cpu(totalCPU),
                            tint: Palette.cpu,
                            values: combined.map(\.cpuPercent),
                            minCeiling: 8.0
                        )
                        MiniProcessSparklineCard(
                            title: "RAM",
                            value: MetricFormat.bytesCompact(totalMem),
                            tint: Palette.memory,
                            values: combined.map { Double($0.memoryBytes) / 1_048_576.0 },
                            minCeiling: max(64.0, (Double(totalMem) / 1_048_576.0) * 1.25)
                        )
                    }

                    // Group Ports
                    if !ports.isEmpty {
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Listening Ports (\(ports.count))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            ForEach(ports) { port in
                                HStack {
                                    Text(":\(String(port.port))")
                                        .font(.system(size: 12, weight: .semibold))
                                        .monospacedDigit()
                                    Text(port.isLANExposed ? "LAN" : "Local")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(port.isLANExposed ? Palette.warning : Color.secondary)
                                    Spacer()
                                    Button {
                                        store.openPortInBrowser(port)
                                    } label: {
                                        Label("Open", systemImage: "arrow.up.right")
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4)
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .glassEffect(.regular.interactive(), in: Capsule())
                                }
                            }
                        }
                    }

                    // Workspace Folder
                    if let dir = workingDir {
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                        HStack(spacing: 6) {
                            Text((dir as NSString).lastPathComponent)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                store.openInTerminal(path: dir)
                            } label: {
                                Text("Terminal")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: Capsule())

                            Button {
                                store.revealInFinder(path: dir)
                            } label: {
                                Text("Reveal")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: Capsule())
                        }
                    }

                    // Drill-down Process List (Interactive Liquid Glass cards)
                    Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Processes (\(procs.count))")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        let visibleProcs = showAllProcesses ? procs : Array(procs.prefix(12))
                        GlassEffectContainer(spacing: 6) {
                            VStack(spacing: 6) {
                                ForEach(visibleProcs) { proc in
                                    let info = store.presentation(for: proc)
                                    Button {
                                        withAnimation(Motion.resolved(Motion.smooth)) {
                                            store.inspect(.process(proc.identity), pushToStack: true)
                                        }
                                    } label: {
                                        HStack(spacing: 8) {
                                            EntityIconView(process: proc, size: 18)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(info.title)
                                                    .font(.system(size: 11.5, weight: .medium))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                Text(proc.category.shortLabel)
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer(minLength: 4)
                                            Text(MetricFormat.bytesCompact(proc.memoryBytes))
                                                .font(.system(size: 11, weight: .medium))
                                                .monospacedDigit()
                                                .foregroundStyle(Palette.memory)
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 8.5, weight: .semibold))
                                                .foregroundStyle(.tertiary)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                }

                                if !showAllProcesses && procs.count > 12 {
                                    Button {
                                        withAnimation(Motion.resolved(Motion.snappy)) {
                                            showAllProcesses = true
                                        }
                                    } label: {
                                        Text("Show all \(procs.count) processes")
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(.secondary)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 6)
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .glassEffect(.regular.interactive(), in: Capsule())
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)

            // Pinned Bottom Action Dock (strictly equal width & height Liquid Glass buttons)
            Rectangle().fill(Color.primary.opacity(0.09)).frame(height: 0.5)
            groupActionDock
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
        }
    }

    @ViewBuilder
    private var groupActionDock: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                switch group {
                case .harnessGroup(let g):
                    if g.isOrphanGroup {
                        dockButton(title: "Clean All", tint: Palette.orphan, foreground: Palette.orphan) {
                            store.terminateGroup(g, includeHarnessCore: true, force: false)
                        }
                    } else {
                        dockButton(title: "Stop Spawned") {
                            store.terminateGroup(g, includeHarnessCore: false, force: false)
                        }
                        dockButton(title: "Stop All", tint: Palette.orphan, foreground: Palette.orphan) {
                            store.terminateGroup(g, includeHarnessCore: true, force: false)
                        }
                    }

                case .serviceBucket(let bucket):
                    let allFrozen = store.areAllFrozen(bucket.processes)
                    dockButton(
                        title: allFrozen ? "Resume All" : "Freeze All",
                        systemImage: allFrozen ? "play.fill" : "snowflake",
                        tint: allFrozen ? Palette.frozen : nil,
                        foreground: allFrozen ? Palette.frozen : .primary
                    ) {
                        if allFrozen {
                            store.resumeProcesses(bucket.processes, label: bucket.kind.title)
                        } else {
                            store.freezeProcesses(bucket.processes, label: bucket.kind.title)
                        }
                    }
                    dockButton(title: "Stop All", tint: Palette.orphan, foreground: Palette.orphan) {
                        store.terminateBucket(bucket, force: false)
                    }

                case .harnessBranch(let branch):
                    dockButton(title: "Stop Spawned") {
                        if branch.isHarnessContainer {
                            store.terminateBranch(branch, includeHarness: false, force: false)
                        } else {
                            store.terminateSession(branch.primarySession, includeAgentCore: false, force: false)
                        }
                    }
                    if !branch.primarySession.isOrphanGroup {
                        dockButton(title: "Stop All", tint: Palette.orphan, foreground: Palette.orphan) {
                            if branch.isHarnessContainer {
                                store.terminateBranch(branch, includeHarness: true, force: false)
                            } else {
                                store.terminateSession(branch.primarySession, includeAgentCore: true, force: false)
                            }
                        }
                    }

                case .agentSession(let session):
                    if !session.spawnedProcesses.isEmpty {
                        dockButton(title: "Stop Spawned") {
                            store.terminateSession(session, includeAgentCore: false, force: false)
                        }
                    }
                    dockButton(title: "Stop Agent", tint: Palette.orphan, foreground: Palette.orphan) {
                        store.terminateSession(session, includeAgentCore: true, force: false)
                    }

                case .project(let proj):
                    let spawned = proj.processes.filter { $0.role != .agentCore }
                    let allFrozen = store.areAllFrozen(proj.processes)
                    if let dir = workingDir {
                        dockButton(title: "Reveal", systemImage: "folder") {
                            store.revealInFinder(path: dir)
                        }
                    } else {
                        dockButton(
                            title: allFrozen ? "Resume All" : "Freeze All",
                            systemImage: allFrozen ? "play.fill" : "snowflake",
                            tint: allFrozen ? Palette.frozen : nil,
                            foreground: allFrozen ? Palette.frozen : .primary
                        ) {
                            if allFrozen {
                                store.resumeProcesses(proj.processes, label: proj.displayName)
                            } else {
                                store.freezeProcesses(proj.processes, label: proj.displayName)
                            }
                        }
                    }
                    if !spawned.isEmpty {
                        dockButton(title: "Stop Spawned", tint: Palette.orphan, foreground: Palette.orphan) {
                            store.terminateProcesses(spawned, label: "\(proj.displayName) spawned", force: false)
                        }
                    } else {
                        dockButton(title: "Stop All", tint: Palette.orphan, foreground: Palette.orphan) {
                            store.terminateProcesses(proj.processes, label: proj.displayName, force: false)
                        }
                    }

                case .model(let model):
                    let allFrozen = store.areAllFrozen(model.processes)
                    dockButton(
                        title: allFrozen ? "Resume All" : "Freeze All",
                        systemImage: allFrozen ? "play.fill" : "snowflake",
                        tint: allFrozen ? Palette.frozen : nil,
                        foreground: allFrozen ? Palette.frozen : .primary
                    ) {
                        if allFrozen {
                            store.resumeProcesses(model.processes, label: model.displayName)
                        } else {
                            store.freezeProcesses(model.processes, label: model.displayName)
                        }
                    }
                    dockButton(title: "Stop All", tint: Palette.orphan, foreground: Palette.orphan) {
                        store.terminateProcesses(model.processes, label: model.displayName, force: false)
                    }
                }
            }
        }
    }

    private func dockButton(
        title: String,
        systemImage: String? = nil,
        tint: Color? = nil,
        foreground: Color = .primary,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .medium))
                }
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(
            tint.map { .regular.tint($0.opacity(0.22)).interactive() } ?? .regular.interactive(),
            in: Capsule()
        )
    }
}

// MARK: - Mode 3: Upgraded Process Inspector (Sticky Header + Equal Pinned Action Dock)

private struct ProcessInspectorContent: View {
    @Bindable var store: MonitorStore
    let process: MonitoredProcess
    @State private var expandCommand: Bool = false
    @State private var showAllChildren: Bool = false
    private let dockButtonHeight: CGFloat = 32

    var body: some View {
        let info = store.presentation(for: process)
        let normCPU = store.normalizedCPU(for: process)
        let children = store.descendants(of: process)
        let isStopping = store.stoppingIdentities.contains(process.identity)
        let forceReady = store.forceKillReadyIdentities.contains(process.identity)
        let isFrozen = store.isFrozen(process)
        let procHistory = store.history(for: process)
        let lineageItems = store.lineageTargets(for: process)

        VStack(spacing: 0) {
            // Sticky Header
            HStack {
                Button {
                    withAnimation(Motion.resolved(Motion.smooth)) {
                        store.popInspector()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(store.inspectorBackStack.isEmpty ? "Overview" : "Back")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())
                .help("Go back (Esc)")

                Spacer()

                Button {
                    store.copyToClipboard(String(process.pid), label: "Copied PID \(process.pid)")
                } label: {
                    Text("PID \(String(process.pid))")
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())
                .help("Click to copy PID")
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Rectangle().fill(Color.primary.opacity(0.09)).frame(height: 0.5)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Hero Identity Block
                    HStack(alignment: .top, spacing: 11) {
                        EntityIconView(process: process, size: 34)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(info.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)

                            let roleLine: String = {
                                var parts = [process.category.shortLabel]
                                if let sess = process.sessionName, !sess.isEmpty {
                                    parts.append(sess)
                                }
                                if isFrozen { parts.append("Frozen") }
                                return parts.joined(separator: " · ")
                            }()
                            Text(roleLine)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)

                            Text("\(info.causeTitle) · Up \(MetricFormat.uptime(since: process.startDate))")
                                .font(.system(size: 11))
                                .foregroundStyle(process.role == .orphaned ? Palette.orphan : Color.secondary)
                        }
                    }

                    // Dual Scrubbable CPU & RAM Sparklines
                    HStack(spacing: 8) {
                        MiniProcessSparklineCard(
                            title: "CPU",
                            value: MetricFormat.cpu(isFrozen ? 0 : normCPU),
                            tint: isFrozen ? Palette.frozen : Palette.cpu,
                            values: procHistory.map(\.cpuPercent),
                            minCeiling: 5.0
                        )
                        MiniProcessSparklineCard(
                            title: "RAM",
                            value: MetricFormat.bytesCompact(process.memoryBytes),
                            tint: Palette.memory,
                            values: procHistory.map { Double($0.memoryBytes) / 1_048_576.0 },
                            minCeiling: max(64.0, (Double(process.memoryBytes) / 1_048_576.0) * 1.25)
                        )
                    }

                    // Children drill-down (Interactive Liquid Glass cards)
                    if !children.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Spawned Children (\(children.count))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)

                            let visibleChildren = showAllChildren ? children : Array(children.prefix(6))
                            GlassEffectContainer(spacing: 6) {
                                VStack(spacing: 6) {
                                    ForEach(visibleChildren) { child in
                                        let childInfo = store.presentation(for: child)
                                        Button {
                                            withAnimation(Motion.resolved(Motion.smooth)) {
                                                store.inspect(.process(child.identity), pushToStack: true)
                                            }
                                        } label: {
                                            HStack(spacing: 7) {
                                                EntityIconView(process: child, size: 16)
                                                Text(childInfo.title)
                                                    .font(.system(size: 11.5, weight: .medium))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                    .truncationMode(.tail)
                                                Spacer(minLength: 4)
                                                Text(MetricFormat.bytesCompact(child.memoryBytes))
                                                    .font(.system(size: 10.5, weight: .medium))
                                                    .monospacedDigit()
                                                    .foregroundStyle(Palette.memory)
                                                Image(systemName: "chevron.right")
                                                    .font(.system(size: 8.5, weight: .semibold))
                                                    .foregroundStyle(.tertiary)
                                            }
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 6.5)
                                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        }
                                        .buttonStyle(.plain)
                                        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }

                                    if !showAllChildren && children.count > 6 {
                                        Button {
                                            withAnimation(Motion.resolved(Motion.snappy)) {
                                                showAllChildren = true
                                            }
                                        } label: {
                                            Text("Show all \(children.count) children")
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundStyle(.secondary)
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 5.5)
                                                .contentShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .glassEffect(.regular.interactive(), in: Capsule())
                                    }
                                }
                            }
                        }
                    }

                    Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)

                    // Visual Causal Lineage Chain + Focus Host App
                    if !lineageItems.isEmpty {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text("Causal Lineage")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if process.hostAppName != nil || process.harnessName != nil {
                                    Button {
                                        store.focusHostApp(for: process)
                                    } label: {
                                        Label("Focus Host", systemImage: "arrow.up.forward.app")
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4)
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .glassEffect(.regular.interactive(), in: Capsule())
                                }
                            }

                            GlassEffectContainer(spacing: 4) {
                                VStack(alignment: .leading, spacing: 5) {
                                    ForEach(Array(lineageItems.enumerated()), id: \.offset) { idx, item in
                                        HStack(spacing: 6) {
                                            if idx > 0 {
                                                Image(systemName: "arrow.turn.down.right")
                                                    .font(.system(size: 8.5, weight: .semibold))
                                                    .foregroundStyle(.tertiary)
                                                    .padding(.leading, CGFloat(min(idx - 1, 3)) * 10)
                                            }
                                            if let target = item.process {
                                                Button {
                                                    withAnimation(Motion.resolved(Motion.smooth)) {
                                                        store.inspect(.process(target.identity), pushToStack: true)
                                                    }
                                                } label: {
                                                    HStack(spacing: 5) {
                                                        EntityIconView(process: target, size: 14)
                                                        Text(item.label)
                                                            .font(.system(size: 11, weight: .medium))
                                                            .foregroundStyle(.primary)
                                                    }
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3.5)
                                                    .contentShape(Capsule())
                                                }
                                                .buttonStyle(.plain)
                                                .glassEffect(.regular.interactive(), in: Capsule())
                                            } else {
                                                HStack(spacing: 5) {
                                                    if idx == 0 {
                                                        EntityIconView(hostAppName: item.label, size: 14)
                                                    }
                                                    Text(item.label)
                                                        .font(.system(size: 11, weight: idx == lineageItems.count - 1 ? .semibold : .regular))
                                                        .foregroundStyle(idx == lineageItems.count - 1 ? .primary : .secondary)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }

                    // Model Provenance Card
                    if let model = process.model, model.confidence != .unknown {
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("Model Attribution")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(model.confidence.rawValue)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.tertiary)
                            }
                            Text(model.displayName)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                            Text(model.sourceDetail)
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                                .lineLimit(2)
                        }
                    }

                    // Ports & LAN Exposure
                    if !process.listeningPorts.isEmpty {
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Listening Ports")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            ForEach(process.listeningPorts.sorted { $0.port < $1.port }) { port in
                                HStack(spacing: 6) {
                                    Text(":\(String(port.port))")
                                        .font(.system(size: 12, weight: .semibold))
                                        .monospacedDigit()
                                    Text(port.isLANExposed ? "LAN (\(port.address))" : "Local")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(port.isLANExposed ? Palette.warning : Color.secondary)
                                    Spacer()
                                    Button {
                                        store.copyToClipboard("http://127.0.0.1:\(String(port.port))", label: "Copied URL")
                                    } label: {
                                        Image(systemName: "link")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .frame(width: 24, height: 24)
                                            .contentShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .glassEffect(.regular.interactive(), in: Circle())
                                    .help("Copy URL")

                                    Button {
                                        store.openPortInBrowser(port)
                                    } label: {
                                        Label("Open", systemImage: "arrow.up.right")
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4)
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .glassEffect(.regular.interactive(), in: Capsule())
                                }
                            }
                        }
                    }

                    // Core Vitals Grid
                    Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                    VStack(alignment: .leading, spacing: 7) {
                        metricRow("CPU (total Mac)", MetricFormat.cpu(normCPU), valueColor: Palette.cpu)
                        metricRow("CPU (1-core scale)", MetricFormat.cpu(process.cpuPercent))
                        metricRow("Footprint RAM", MetricFormat.bytes(process.memoryBytes), valueColor: Palette.memory)
                        metricRow("Resident RAM", MetricFormat.bytes(process.residentBytes))
                        metricRow("Disk I/O", MetricFormat.bytesPerSec(process.diskTotalBytesPerSec))
                        metricRow("Threads", "\(process.threadCount)")
                        if let harness = store.displayHarnessLabel(for: process) {
                            let val = process.paneIdentifier.map { "\(harness) · \($0)" } ?? harness
                            metricRow("Harness", val)
                        }
                    }

                    // Workspace Folder
                    if let project = store.cleanProjectLabel(for: process), !process.workingDirectory.isEmpty {
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                        HStack(spacing: 6) {
                            Text(project)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                store.openInTerminal(path: process.workingDirectory)
                            } label: {
                                Text("Terminal")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: Capsule())

                            Button {
                                store.revealInFinder(path: process.workingDirectory)
                            } label: {
                                Text("Reveal")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: Capsule())
                        }
                    }

                    // Whitelisted Non-Secret Context Metadata
                    if !process.contextEnv.isEmpty {
                        Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Harness Context")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            ForEach(process.contextEnv.sorted(by: { $0.key < $1.key }).prefix(5), id: \.key) { k, v in
                                metricRow(k, v)
                            }
                        }
                    }

                    // Expandable Command Line
                    Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Command")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if process.commandLine.count > 120 {
                                Button {
                                    expandCommand.toggle()
                                } label: {
                                    Text(expandCommand ? "Less" : "More")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(.primary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: Capsule())
                            }
                            Button {
                                store.copyToClipboard(process.commandLine, label: "Copied command")
                            } label: {
                                Text("Copy")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: Capsule())
                        }
                        Text(process.commandLine)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .lineLimit(expandCommand ? nil : 4)
                    }
                }
                .padding(16)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)

            // Pinned Bottom Action Dock (strictly equal width & height buttons)
            Rectangle().fill(Color.primary.opacity(0.09)).frame(height: 0.5)
            actionDock(isStopping: isStopping, forceReady: forceReady, isFrozen: isFrozen, childCount: children.count)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
        }
    }

    @ViewBuilder
    private func actionDock(isStopping: Bool, forceReady: Bool, isFrozen: Bool, childCount: Int) -> some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                if isStopping {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Stopping…")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
                    .glassEffect(.regular, in: Capsule())
                } else if forceReady {
                    Button {
                        store.terminate(process: process, force: true, includeChildren: childCount > 0)
                    } label: {
                        Text(childCount > 0 ? "Force Quit +\(childCount)" : "Force Quit (SIGKILL)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Palette.orphan)
                            .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(Palette.orphan.opacity(0.24)).interactive(), in: Capsule())
                } else {
                    // Equal 50/50 Freeze & Stop capsules + matching 32×32 circular overflow menu
                    Button {
                        if isFrozen {
                            store.resume(process: process, includeChildren: childCount > 0)
                        } else {
                            store.freeze(process: process, includeChildren: childCount > 0)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: isFrozen ? "play.fill" : "snowflake")
                                .font(.system(size: 11, weight: .medium))
                            Text(isFrozen ? "Resume" : "Freeze")
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(isFrozen ? Palette.frozen : .primary)
                        .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        isFrozen ? .regular.tint(Palette.frozen.opacity(0.24)).interactive() : .regular.interactive(),
                        in: Capsule()
                    )

                    Button {
                        store.terminate(process: process, force: false, includeChildren: childCount > 0)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 10, weight: .semibold))
                            Text(childCount > 0 ? "Stop +\(childCount)" : "Stop")
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(process.role == .orphaned ? Palette.orphan : .primary)
                        .frame(maxWidth: .infinity, minHeight: dockButtonHeight, maxHeight: dockButtonHeight)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        process.role == .orphaned ? .regular.tint(Palette.orphan.opacity(0.24)).interactive() : .regular.interactive(),
                        in: Capsule()
                    )

                    Menu {
                        if childCount > 0 {
                            Button("Stop Only This Process") {
                                store.terminate(process: process, force: false, includeChildren: false)
                            }
                        }
                        Button("Force Quit (SIGKILL)", role: .destructive) {
                            store.terminate(process: process, force: true, includeChildren: false)
                        }
                        Divider()
                        if process.hostAppName != nil || process.harnessName != nil {
                            Button("Focus Host App") { store.focusHostApp(for: process) }
                        }
                        Button("Copy Diagnostic Report") {
                            store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostics")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: dockButtonHeight, height: dockButtonHeight)
                            .contentShape(Circle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: dockButtonHeight, height: dockButtonHeight)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .fixedSize()
                }
            }
        }
    }

    private func metricRow(_ key: String, _ value: String, valueColor: Color = .primary) -> some View {
        HStack {
            Text(key)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .textSelection(.enabled)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

// MARK: - Per-Process Scrubbable Mini Sparkline Card

private struct MiniProcessSparklineCard: View {
    let title: String
    let value: String
    let tint: Color
    let values: [Double]
    let minCeiling: Double

    @State private var hoveredIdx: Int?

    private var maxY: Double {
        let peak = values.max() ?? 0
        return max(minCeiling, peak * 1.18)
    }

    var body: some View {
        let points = Array(values.enumerated())
        let peak = values.max() ?? 0

        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                if let h = hoveredIdx, h >= 0, h < values.count {
                    let safeVal = values[h].isFinite ? max(0, values[h]) : 0
                    Text(title == "CPU" ? MetricFormat.cpu(safeVal) : MetricFormat.bytesCompact(UInt64(safeVal * 1_048_576)))
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                } else {
                    Text(value)
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                }
            }

            if points.count >= 2 {
                Chart {
                    ForEach(points, id: \.offset) { idx, val in
                        AreaMark(
                            x: .value("S", idx),
                            yStart: .value("Base", 0),
                            yEnd: .value(title, val)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [tint.opacity(0.28), tint.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.monotone)
                    }
                    ForEach(points, id: \.offset) { idx, val in
                        LineMark(
                            x: .value("S", idx),
                            y: .value(title, val)
                        )
                        .foregroundStyle(tint)
                        .lineStyle(StrokeStyle(lineWidth: 1.4))
                        .interpolationMethod(.monotone)
                    }
                    if let h = hoveredIdx, h >= 0, h < points.count {
                        RuleMark(x: .value("H", h))
                            .foregroundStyle(Color.primary.opacity(0.28))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 2]))
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartLegend(.hidden)
                .chartXScale(domain: 0...max(1, points.count - 1))
                .chartYScale(domain: 0...maxY)
                .chartOverlay { proxy in
                    GeometryReader { _ in
                        Color.clear
                            .contentShape(Rectangle())
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let loc):
                                    if let xVal: Int = proxy.value(atX: loc.x) {
                                        hoveredIdx = min(points.count - 1, max(0, xVal))
                                    }
                                case .ended:
                                    hoveredIdx = nil
                                }
                            }
                    }
                }
                .frame(height: 36)
                .clipped()
            } else {
                Rectangle()
                    .fill(tint.opacity(0.22))
                    .frame(height: 1.5)
                    .frame(height: 36)
            }

            let safePeak = peak.isFinite ? max(0, peak) : 0
            Text(points.count >= 2 ? "Peak \(title == "CPU" ? MetricFormat.cpu(safePeak) : MetricFormat.bytesCompact(UInt64(safePeak * 1_048_576)))" : "Collecting…")
                .font(.system(size: 9.5))
                .monospacedDigit()
                .foregroundStyle(.tertiary)
                .frame(height: 12, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
