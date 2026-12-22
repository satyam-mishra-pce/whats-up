import AppKit
import SwiftUI
import WhatsUpCore

struct MenuBarOverlayView: View {
    @Bindable var store: MonitorStore
    var openMonitorWindow: () -> Void
    var previewHoveredID: ProcessIdentity? = nil

    @Namespace private var glass

    @State private var showAllServices: Bool = false
    @State private var scrollGate = ScrollHoverGate()

    private let popoverWidth: CGFloat = 396
    private let cpuGaugeWidth: CGFloat = 46
    private let memGaugeWidth: CGFloat = 46
    private let closeSlotWidth: CGFloat = 22
    private let rightSpacing: CGFloat = 6
    private let defaultChildPreviewLimit: Int = 4
    private let maxListHeight: CGFloat = 344

    private var effectiveMaxListHeight: CGFloat {
        let hasRunaway = store.activeRunawayAlert != nil
        let hasOrphans = !store.snapshot.orphanedProcesses.isEmpty
        if hasRunaway && hasOrphans {
            return 270
        }
        if hasRunaway {
            return 304
        }
        return maxListHeight
    }
    private let footerControlHeight: CGFloat = 30

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(alignment: .leading, spacing: 12) {
                summaryCard

                if let alert = store.activeRunawayAlert {
                    runawayAlertCard(alert)
                }

                if !store.snapshot.orphanedProcesses.isEmpty {
                    orphanCard
                }

                tabSwitcher

                listCard

                if !store.unfilteredGroupedPorts.isEmpty {
                    popoverPortsRow
                }

                Divider().opacity(0.24)

                footerRow
            }
            .padding(14)
            .overlay(alignment: .bottom) {
                if let msg = store.statusMessage {
                    HStack(spacing: 8) {
                        Text(msg)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if let action = store.statusAction {
                            Button {
                                action.perform()
                                store.clearStatusToast()
                                openMonitorWindow()
                            } label: {
                                Text(action.label)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(Palette.cpu)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassCapsule()
                    .padding(.bottom, 52)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
        }
        .environment(\.glassNamespace, glass)
        .frame(width: popoverWidth)
        .animation(Motion.resolved(Motion.snappy), value: store.snapshot.orphanedProcesses.isEmpty)
        .animation(Motion.resolved(Motion.snappy), value: store.activeRunawayAlert?.id)
        .animation(Motion.resolved(Motion.snappy), value: store.statusMessage)
        .onAppear {
            store.isPopoverVisible = true
            Task { await store.refreshNow(forcePorts: true) }
        }
        .onDisappear {
            store.isPopoverVisible = false
        }
    }

    // MARK: - Summary Header

    private var summaryCard: some View {
        let sys = store.snapshot.system
        let aiCPU = store.snapshot.aiNormalizedCPUPercent
        let totalCPU = max(store.displayTotalCPUPercent, aiCPU)

        return HStack(spacing: 16) {
            CPUPieChartView(
                slices: store.overviewCPUDonutSlices(),
                totalCPUPercent: totalCPU,
                coreCount: sys.coreCount,
                size: 70,
                innerRatio: 0.72,
                showLegend: false,
                interactive: false
            )

            VStack(alignment: .leading, spacing: 6) {
                statLine("Total CPU", MetricFormat.cpu(totalCPU), valueColor: .primary)
                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) { store.sortOrder = .cpu }
                } label: {
                    statLine("AI CPU", MetricFormat.cpu(aiCPU), valueColor: Palette.cpu)
                }
                .buttonStyle(.plain)
                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) { store.sortOrder = .memory }
                } label: {
                    statLine("AI Memory", MetricFormat.bytesCompact(store.snapshot.aiTotalMemoryBytes), valueColor: Palette.memory)
                }
                .buttonStyle(.plain)
                statLine("RAM", "\(MetricFormat.bytesCompact(sys.usedMemoryBytes)) / \(MetricFormat.bytesCompact(sys.totalMemoryBytes))", valueColor: .primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
    }

    private func statLine(_ label: String, _ value: String, valueColor: Color) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
        }
    }

    // MARK: - Runaway CPU Spike Alert Card

    private func runawayAlertCard(_ alert: RunawayCPUAlert) -> some View {
        let peakPct = MetricFormat.cpu(alert.peakCPUPercent)
        let mins = max(1, Int((alert.sustainedSeconds / 60.0).rounded()))
        let culprit = [alert.topOwnerName, alert.topProcessName]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        return HStack(spacing: 8) {
            Button {
                store.inspectRunawayAlertInHistory(alert)
                openMonitorWindow()
            } label: {
                VStack(alignment: .leading, spacing: 1.5) {
                    HStack(spacing: 4) {
                        Text("High AI CPU")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.primary)
                        Text(peakPct)
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.cpu)
                        Text("· \(mins)m+")
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    if !culprit.isEmpty {
                        Text(culprit)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                store.inspectRunawayAlertInHistory(alert)
                openMonitorWindow()
            } label: {
                Text("History")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3.5)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Capsule())

            Button {
                withAnimation(Motion.resolved(Motion.snappy)) {
                    store.dismissActiveRunawayAlert()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Dismiss alert")
        }
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 14, padding: 10, id: "runaway-alert")
    }

    // MARK: - Orphan Notice Card

    private var orphanCard: some View {
        let count = store.snapshot.orphanedProcesses.count
        return HStack(spacing: 8) {
            Button {
                store.selectedTab = .processes
                if let first = store.snapshot.orphanedProcesses.first {
                    store.inspect(.process(first.identity))
                }
                openMonitorWindow()
            } label: {
                Text("\(count) orphaned AI process\(count == 1 ? "" : "es")")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Palette.orphan)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            Button {
                store.stopAllOrphans()
            } label: {
                Text("Clean")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3.5)
                    .background(Palette.orphan, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 14, padding: 10, id: "orphan")
        .tint(Palette.orphan)
    }

    private var popoverPortsRow: some View {
        let ports = store.unfilteredGroupedPorts
        return GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                Text("Ports")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.tertiary)

                ForEach(ports.prefix(3)) { entry in
                    let isOrphan = entry.process.role == .orphaned
                    Button {
                        store.openPortInBrowser(entry.primaryPort)
                    } label: {
                        HStack(spacing: 3.5) {
                            Text(entry.badgeText)
                                .font(.system(size: 10.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(isOrphan ? Palette.orphan : .primary)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 7.5, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        isOrphan ? .regular.tint(Palette.orphan.opacity(0.20)).interactive() : .regular.interactive(),
                        in: Capsule()
                    )
                    .help("Open http://127.0.0.1:\(String(entry.primaryPort.port))")
                }

                Spacer(minLength: 0)

                if ports.count > 3 {
                    Button {
                        store.selectedTab = .ports
                        openMonitorWindow()
                    } label: {
                        Text("+\(ports.count - 3)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 4)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: - Native macOS Liquid Glass Tab Switcher

    private var tabSwitcher: some View {
        let servicesCount = store.aiServicesRankedByCPU.count
        let harnessCount = store.unfilteredHarnessTreeGroups.count

        return Group {
            if #available(macOS 27.0, *) {
                Picker("View", selection: $store.popoverTab) {
                    Text("Services (\(servicesCount))")
                        .tag(PopoverTab.services)
                    Text("Agents (\(harnessCount))")
                        .tag(PopoverTab.agents)
                }
                .pickerStyle(.tabs)
            } else {
                Picker("View", selection: $store.popoverTab) {
                    Text("Services (\(servicesCount))")
                        .tag(PopoverTab.services)
                    Text("Agents (\(harnessCount))")
                        .tag(PopoverTab.agents)
                }
                .pickerStyle(.segmented)
            }
        }
        .labelsHidden()
        .controlSize(.large)
        .buttonSizing(.flexible)
        .focusEffectDisabled()
    }

    // MARK: - Main List

    private var listCard: some View {
        let aiServices = store.aiServicesRankedByCPU
        let groups = store.unfilteredHarnessTreeGroups
        let hasAnyAI = !aiServices.isEmpty || !groups.isEmpty

        return VStack(alignment: .leading, spacing: 4) {
            if hasAnyAI {
                columnHeaders
                Divider().opacity(0.28).padding(.horizontal, 6)
            }

            if !hasAnyAI {
                emptyAIState
            } else {
                ScrollView(.vertical) {
                    Group {
                        switch store.popoverTab {
                        case .services:
                            servicesList(aiServices)
                        case .agents:
                            agentsTree(groups: groups)
                        }
                    }
                    .padding(.vertical, 2)
                    .padding(.bottom, 6)
                }
                .scrollIndicators(.automatic)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .onScrollPhaseChange { _, newPhase in
                    scrollGate.setScrolling(newPhase != .idle)
                }
                .frame(height: computedListHeight(aiServices: aiServices, groups: groups))
            }
        }
        .padding(.vertical, 2)
    }

    private func computedListHeight(aiServices: [MonitoredProcess], groups: [HarnessTreeGroup]) -> CGFloat {
        let rowCount: Int
        switch store.popoverTab {
        case .services:
            rowCount = min(aiServices.count, showAllServices ? aiServices.count : 50)
        case .agents:
            var n = 0
            for group in groups {
                n += 1
                if !store.popoverCollapsedAgentIDs.contains(group.id) {
                    for agent in group.agents {
                        n += 1
                        if store.popoverExpandedSubgroupIDs.contains(agent.id) {
                            let children = agentDetailChildren(for: agent)
                            let showAll = store.popoverExpandedAllChildAgentIDs.contains(agent.id)
                            let vis = showAll ? children.count : min(children.count, defaultChildPreviewLimit)
                            n += vis + (vis < children.count ? 1 : 0)
                        }
                    }
                    for bucket in group.serviceBuckets {
                        n += 1
                        if store.popoverExpandedSubgroupIDs.contains(bucket.id) {
                            let showAll = store.popoverExpandedAllChildAgentIDs.contains(bucket.id)
                            let vis = showAll ? bucket.processes.count : min(bucket.processes.count, defaultChildPreviewLimit)
                            n += vis + (vis < bucket.processes.count ? 1 : 0)
                        }
                    }
                }
            }
            rowCount = n
        }
        let estimated = CGFloat(max(1, rowCount)) * 49 + 4
        return min(effectiveMaxListHeight, estimated)
    }

    private var emptyAIState: some View {
        VStack(spacing: 8) {
            Text("No AI processes running")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
            Text("Start Antigravity, Cursor, T3 Code, Codex, Claude Code, Pi, Hermes, or Herdr to track usage here.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
            if !store.showDemoData {
                Button("Load Demo Data") {
                    store.showDemoData = true
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }

    // MARK: - Column Headers

    private var columnHeaders: some View {
        HStack(spacing: rightSpacing) {
            Text(store.popoverTab == .services ? "Service" : "Harness / Agent")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer().frame(width: closeSlotWidth)

            sortHeaderButton(order: .cpu, tint: Palette.cpu, width: cpuGaugeWidth)
            sortHeaderButton(order: .memory, tint: Palette.memory, width: memGaugeWidth)
        }
        .padding(.horizontal, 6)
        .padding(.top, 2)
    }

    private func sortHeaderButton(order: ProcessSortOrder, tint: Color, width: CGFloat) -> some View {
        let isActive = store.sortOrder == order
        return Button {
            withAnimation(Motion.resolved(Motion.snappy)) {
                store.sortOrder = order
            }
        } label: {
            HStack(spacing: 2.5) {
                Text(order.rawValue)
                    .font(.system(size: 10.5, weight: isActive ? .semibold : .medium))
                if isActive {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 7, weight: .bold))
                }
            }
            .foregroundStyle(isActive ? tint : tint.opacity(0.65))
            .frame(width: width, alignment: .center)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Sort by \(order.rawValue)")
    }

    // MARK: - Services Tab (AI Processes Only)

    private func servicesList(_ ranked: [MonitoredProcess]) -> some View {
        let namesByPID = store.processNamesByPID
        let visibleLimit = showAllServices ? ranked.count : min(ranked.count, 50)
        let visible = Array(ranked.prefix(visibleLimit))

        return LazyVStack(spacing: 1) {
            ForEach(visible) { proc in
                processRow(
                    proc: proc,
                    title: store.popoverDisplayName(for: proc),
                    subtitle: store.spawnerLabel(for: proc, namesByPID: namesByPID),
                    isOrphanSubtitle: proc.role == .orphaned,
                    isSelfAgentProcess: false,
                    indentLevel: 0,
                    isLastChild: false,
                    parentHasMoreSiblings: false
                )
            }

            if !showAllServices && ranked.count > visibleLimit {
                Button {
                    showAllServices = true
                } label: {
                    Text("Show all \(ranked.count) services")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 3-Level Agents Tree Tab (Level 1 Harnesses -> Level 2 Agents & Categorized Service Buckets -> Level 3 Processes)

    private func agentsTree(groups: [HarnessTreeGroup]) -> some View {
        LazyVStack(spacing: 1) {
            ForEach(groups) { group in
                harnessGroupSection(group)
            }
        }
    }

    @ViewBuilder
    private func harnessGroupSection(_ group: HarnessTreeGroup) -> some View {
        let isExpanded = group.hasChildren && !store.popoverCollapsedAgentIDs.contains(group.id)
        let totalMemBytes = max(1, store.snapshot.system.totalMemoryBytes)
        let normCPU = store.normalizedCPU(raw: group.totalCPUPercent)
        let memRatio = Double(group.totalMemoryBytes) / Double(totalMemBytes)

        VStack(spacing: 0) {
            // Level 1: Harness / Host
            treeRootRow(
                title: group.title,
                subtitle: groupSubtitle(group),
                agentKind: group.agentKind,
                bucketKind: nil,
                hostAppName: group.hostAppName,
                fallbackCategory: group.fallbackCategory,
                badgeText: nil,
                isOrphanSubtitle: group.isOrphanGroup,
                hasChildren: group.hasChildren,
                isExpanded: isExpanded,
                indentLevel: 0,
                isLastChild: false,
                cpuPercent: normCPU,
                memoryBytes: group.totalMemoryBytes,
                memoryRatio: memRatio
            ) {
                if group.hasChildren {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        if store.popoverCollapsedAgentIDs.contains(group.id) {
                            store.popoverCollapsedAgentIDs.remove(group.id)
                        } else {
                            store.popoverCollapsedAgentIDs.insert(group.id)
                        }
                    }
                } else {
                    store.selectedTab = .agents
                    store.inspect(.harnessGroup(group.id))
                    openMonitorWindow()
                }
            }

            if isExpanded {
                let agentCount = group.agents.count
                let bucketCount = group.serviceBuckets.count

                // Level 2a: Agents
                ForEach(Array(group.agents.enumerated()), id: \.element.id) { aIdx, agent in
                    let isLast = (aIdx == agentCount - 1) && bucketCount == 0
                    nestedAgentSection(agent: agent, isLastInParent: isLast)
                }

                // Level 2b: Categorized Service Buckets
                ForEach(Array(group.serviceBuckets.enumerated()), id: \.element.id) { bIdx, bucket in
                    let isLast = (bIdx == bucketCount - 1)
                    serviceBucketSection(bucket: bucket, isLastInParent: isLast)
                }
            }
        }
    }

    @ViewBuilder
    private func nestedAgentSection(agent: AgentSessionSummary, isLastInParent: Bool) -> some View {
        let childRows = agentDetailChildren(for: agent)
        let hasChildren = !childRows.isEmpty
        let isExpanded = hasChildren && store.popoverExpandedSubgroupIDs.contains(agent.id)
        let totalMemBytes = max(1, store.snapshot.system.totalMemoryBytes)
        let normCPU = store.normalizedCPU(raw: agent.totalCPUPercent)
        let memRatio = Double(agent.totalMemoryBytes) / Double(totalMemBytes)

        VStack(spacing: 0) {
            treeRootRow(
                title: agent.agentKind.displayName,
                subtitle: level2AgentSubtitle(agent),
                agentKind: agent.agentKind,
                bucketKind: nil,
                hostAppName: nil,
                fallbackCategory: .agent,
                badgeText: agent.sessionName,
                isOrphanSubtitle: agent.isOrphanGroup,
                hasChildren: hasChildren,
                isExpanded: isExpanded,
                indentLevel: 1,
                isLastChild: isLastInParent,
                cpuPercent: normCPU,
                memoryBytes: agent.totalMemoryBytes,
                memoryRatio: memRatio
            ) {
                if hasChildren {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        if store.popoverExpandedSubgroupIDs.contains(agent.id) {
                            store.popoverExpandedSubgroupIDs.remove(agent.id)
                        } else {
                            store.popoverExpandedSubgroupIDs.insert(agent.id)
                        }
                    }
                } else {
                    store.selectedTab = .agents
                    store.inspect(.agentSession(agent.id))
                    openMonitorWindow()
                }
            }

            if isExpanded {
                let showingAll = store.popoverExpandedAllChildAgentIDs.contains(agent.id)
                let visibleChildren = showingAll ? childRows : Array(childRows.prefix(defaultChildPreviewLimit))
                let hiddenCount = max(0, childRows.count - visibleChildren.count)

                ForEach(Array(visibleChildren.enumerated()), id: \.element.process.id) { index, item in
                    processRow(
                        proc: item.process,
                        title: store.popoverDisplayName(for: item.process),
                        subtitle: item.label,
                        isOrphanSubtitle: item.process.role == .orphaned,
                        isSelfAgentProcess: item.isSelf,
                        indentLevel: 2,
                        isLastChild: hiddenCount == 0 && index == visibleChildren.count - 1,
                        parentHasMoreSiblings: !isLastInParent
                    )
                }

                if hiddenCount > 0 {
                    treeExpandMoreRow(label: "\(hiddenCount) more", indentLevel: 2, parentHasMoreSiblings: !isLastInParent) {
                        _ = withAnimation(Motion.resolved(Motion.snappy)) {
                            store.popoverExpandedAllChildAgentIDs.insert(agent.id)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func serviceBucketSection(bucket: HarnessServiceBucket, isLastInParent: Bool) -> some View {
        let isExpanded = store.popoverExpandedSubgroupIDs.contains(bucket.id)
        let totalMemBytes = max(1, store.snapshot.system.totalMemoryBytes)
        let normCPU = store.normalizedCPU(raw: bucket.totalCPUPercent)
        let memRatio = Double(bucket.totalMemoryBytes) / Double(totalMemBytes)

        VStack(spacing: 0) {
            treeRootRow(
                title: bucket.kind.title,
                subtitle: bucketSubtitle(bucket),
                agentKind: nil,
                bucketKind: bucket.kind,
                hostAppName: nil,
                fallbackCategory: bucket.kind.processCategory,
                badgeText: nil,
                isOrphanSubtitle: bucket.hasOrphans,
                hasChildren: !bucket.processes.isEmpty,
                isExpanded: isExpanded,
                indentLevel: 1,
                isLastChild: isLastInParent,
                cpuPercent: normCPU,
                memoryBytes: bucket.totalMemoryBytes,
                memoryRatio: memRatio
            ) {
                withAnimation(Motion.resolved(Motion.snappy)) {
                    if store.popoverExpandedSubgroupIDs.contains(bucket.id) {
                        store.popoverExpandedSubgroupIDs.remove(bucket.id)
                    } else {
                        store.popoverExpandedSubgroupIDs.insert(bucket.id)
                    }
                }
            }

            if isExpanded {
                let showingAll = store.popoverExpandedAllChildAgentIDs.contains(bucket.id)
                let visibleProcs = showingAll ? bucket.processes : Array(bucket.processes.prefix(defaultChildPreviewLimit))
                let hiddenCount = max(0, bucket.processes.count - visibleProcs.count)

                ForEach(Array(visibleProcs.enumerated()), id: \.element.id) { index, proc in
                    let info = store.presentation(for: proc)
                    processRow(
                        proc: proc,
                        title: store.popoverDisplayName(for: proc),
                        subtitle: info.subtitle,
                        isOrphanSubtitle: proc.role == .orphaned,
                        isSelfAgentProcess: false,
                        indentLevel: 2,
                        isLastChild: hiddenCount == 0 && index == visibleProcs.count - 1,
                        parentHasMoreSiblings: !isLastInParent
                    )
                }

                if hiddenCount > 0 {
                    treeExpandMoreRow(label: "\(hiddenCount) more", indentLevel: 2, parentHasMoreSiblings: !isLastInParent) {
                        _ = withAnimation(Motion.resolved(Motion.snappy)) {
                            store.popoverExpandedAllChildAgentIDs.insert(bucket.id)
                        }
                    }
                }
            }
        }
    }

    private func groupSubtitle(_ group: HarnessTreeGroup) -> String {
        var parts: [String] = []
        if !group.isOrphanGroup && !group.badgeText.isEmpty {
            parts.append(group.badgeText)
        }
        if !group.agents.isEmpty {
            let n = group.agents.count
            parts.append("\(n) agent\(n == 1 ? "" : "s")")
        }
        if !group.serviceBuckets.isEmpty {
            let svcCount = group.serviceBuckets.reduce(0) { $0 + $1.processes.count }
            parts.append("\(svcCount) service\(svcCount == 1 ? "" : "s")")
        }
        return parts.isEmpty ? "\(group.totalProcessCount) proc\(group.totalProcessCount == 1 ? "" : "s")" : parts.joined(separator: " · ")
    }

    private func level2AgentSubtitle(_ session: AgentSessionSummary) -> String {
        var parts: [String] = []
        if session.model.confidence != .unknown {
            parts.append(session.model.displayName)
        }
        parts.append("Self \(MetricFormat.bytesGauge(session.selfMemoryBytes))")
        if !session.spawnedProcesses.isEmpty {
            parts.append("\(session.spawnedProcesses.count) spawned")
        }
        return parts.joined(separator: " · ")
    }

    private func bucketSubtitle(_ bucket: HarnessServiceBucket) -> String {
        let n = bucket.processes.count
        let ports = bucket.allPorts
        if !ports.isEmpty {
            let pStr = ports.prefix(2).map { ":\($0.port)" }.joined(separator: ", ")
            return "\(n) service\(n == 1 ? "" : "s") · \(pStr)"
        }
        return "\(n) service\(n == 1 ? "" : "s")"
    }

    private struct AgentChildRow {
        let process: MonitoredProcess
        let label: String
        let isSelf: Bool
    }

    private func agentDetailChildren(for session: AgentSessionSummary) -> [AgentChildRow] {
        var rows: [AgentChildRow] = []
        if let selfProc = session.selfProcess {
            rows.append(AgentChildRow(process: selfProc, label: "Agent self usage", isSelf: true))
        }
        for child in store.sortProcesses(session.spawnedProcesses) {
            let label: String
            if child.role == .orphaned {
                label = "Orphaned"
            } else if child.depthFromAgent > 1, child.lineage.count >= 2 {
                label = "\(child.category.shortLabel) · via \(child.lineage[child.lineage.count - 2])"
            } else {
                label = "\(child.category.shortLabel) · Spawned"
            }
            rows.append(AgentChildRow(process: child, label: label, isSelf: false))
        }
        return rows
    }

    private func treeExpandMoreRow(label: String, indentLevel: Int = 1, parentHasMoreSiblings: Bool = false, action: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            if indentLevel >= 2 {
                PopoverVerticalRail(visible: parentHasMoreSiblings)
                    .frame(width: 16)
                    .padding(.vertical, 0.5)
            }
            TreeConnector(isLast: true)
                .frame(width: 16)
                .padding(.vertical, 0.5)
            Button(action: action) {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 6)
    }

    // MARK: - Shared Row Components

    private func treeRootRow(
        title: String,
        subtitle: String,
        agentKind: AgentKind?,
        bucketKind: HarnessServiceBucketKind?,
        hostAppName: String?,
        fallbackCategory: ProcessCategory,
        badgeText: String?,
        isOrphanSubtitle: Bool,
        hasChildren: Bool,
        isExpanded: Bool,
        indentLevel: Int,
        isLastChild: Bool,
        cpuPercent: Double,
        memoryBytes: UInt64,
        memoryRatio: Double,
        action: @escaping () -> Void
    ) -> some View {
        LocalHoverRow(scrollGate: scrollGate) { isHovered in
            HStack(spacing: rightSpacing) {
                HStack(spacing: 0) {
                    if indentLevel > 0 {
                        TreeConnector(isLast: isLastChild)
                            .frame(width: 16)
                    }
                    HStack(spacing: 6) {
                        Group {
                            if hasChildren {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            } else {
                                Color.clear
                            }
                        }
                        .frame(width: 12, height: 12)

                        if let bucketKind {
                            EntityIconView(bucketKind: bucketKind, size: 17)
                        } else if let kind = agentKind {
                            EntityIconView(agentKind: kind, size: indentLevel > 0 ? 17 : 19)
                        } else if let hostAppName {
                            EntityIconView(hostAppName: hostAppName, size: 19)
                        } else {
                            EntityIconView(category: fallbackCategory, size: 17)
                        }

                        VStack(alignment: .leading, spacing: 1.5) {
                            HStack(spacing: 5) {
                                Text(title)
                                    .font(.system(size: indentLevel > 0 ? 12 : 12.5, weight: bucketKind != nil ? .medium : .semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                if let badgeText, !badgeText.isEmpty {
                                    CategoryPill(text: badgeText, compact: true)
                                }
                            }
                            Text(subtitle)
                                .font(.system(size: 11))
                                .foregroundStyle(isOrphanSubtitle ? Palette.orphan.opacity(0.9) : Color.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer().frame(width: closeSlotWidth)

                MiniGauge(
                    ratio: cpuPercent / 100.0,
                    tint: Palette.cpu,
                    valueText: MetricFormat.cpu(cpuPercent),
                    width: cpuGaugeWidth
                )

                MiniGauge(
                    ratio: memoryRatio,
                    tint: Palette.memory,
                    valueText: MetricFormat.bytesGauge(memoryBytes),
                    width: memGaugeWidth
                )
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5.5)
            .background(
                isHovered ? Color.primary.opacity(0.065) : Color.clear,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
        }
    }

    private func processRow(
        proc: MonitoredProcess,
        title: String,
        subtitle: String,
        isOrphanSubtitle: Bool,
        isSelfAgentProcess: Bool,
        indentLevel: Int,
        isLastChild: Bool,
        parentHasMoreSiblings: Bool
    ) -> some View {
        LocalHoverRow(scrollGate: scrollGate) { localHover in
            let isHovered = localHover || (previewHoveredID == proc.identity)
            let normCPU = store.normalizedCPU(for: proc)
            let totalMemBytes = max(1, store.snapshot.system.totalMemoryBytes)
            let memRatio = Double(proc.memoryBytes) / Double(totalMemBytes)

            HStack(spacing: rightSpacing) {
                HStack(spacing: 0) {
                    if indentLevel >= 2 {
                        PopoverVerticalRail(visible: parentHasMoreSiblings)
                            .frame(width: 16)
                    }
                    if indentLevel >= 1 {
                        TreeConnector(isLast: isLastChild)
                            .frame(width: 16)
                    }

                    EntityIconView(process: proc, size: 17)
                        .padding(.trailing, 7)

                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 4) {
                            Text(title)
                                .font(.system(size: 12.5, weight: .regular))
                                .foregroundStyle(store.isFrozen(proc) ? .secondary : .primary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            if store.isFrozen(proc) {
                                CategoryPill(text: "Frozen", compact: true)
                            } else if isSelfAgentProcess {
                                CategoryPill(text: "Self", compact: true)
                            } else if proc.category == .agent, let session = proc.sessionName, !session.isEmpty {
                                CategoryPill(text: session, compact: true)
                            }
                        }
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(isOrphanSubtitle ? Palette.orphan.opacity(0.9) : Color.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Group {
                    if store.stoppingIdentities.contains(proc.identity) {
                        ProgressView()
                            .controlSize(.mini)
                            .frame(width: 20, height: 20)
                    } else if store.forceKillReadyIdentities.contains(proc.identity) {
                        Button {
                            store.stop(process: proc, includeChildren: false)
                        } label: {
                            Image(systemName: "exclamationmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Palette.orphan)
                                .frame(width: 20, height: 20)
                                .background(Palette.orphan.opacity(0.20), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Still running — click to Force Quit")
                    } else if isHovered {
                        Button {
                            store.stop(process: proc, includeChildren: false)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(proc.role == .orphaned ? Palette.orphan : .primary)
                                .frame(width: 20, height: 20)
                                .background(
                                    (proc.role == .orphaned ? Palette.orphan.opacity(0.18) : Color.primary.opacity(0.11)),
                                    in: Circle()
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Stop \(proc.name)")
                    } else {
                        Color.clear
                    }
                }
                .frame(width: closeSlotWidth, height: 22)

                MiniGauge(
                    ratio: normCPU / 100.0,
                    tint: Palette.cpu,
                    valueText: MetricFormat.cpu(normCPU),
                    width: cpuGaugeWidth
                )

                MiniGauge(
                    ratio: memRatio,
                    tint: Palette.memory,
                    valueText: MetricFormat.bytesGauge(proc.memoryBytes),
                    width: memGaugeWidth
                )
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5.5)
            .background(
                isHovered ? Color.primary.opacity(0.065) : Color.clear,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                store.inspect(.process(proc.identity))
                store.selectedTab = .processes
                openMonitorWindow()
            }
            .contextMenu {
                ProcessRowContextMenu(store: store, process: proc)
            }
        }
    }

    // MARK: - Footer (Equal Liquid Glass Controls)

    private var footerRow: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    openMonitorWindow()
                } label: {
                    Text("Open Monitor")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .frame(height: footerControlHeight)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())

                Spacer()

                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.isPaused.toggle()
                    }
                } label: {
                    Image(systemName: store.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: footerControlHeight, height: footerControlHeight)
                        .contentShape(Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Circle())
                .help(store.isPaused ? "Resume" : "Pause")

                Menu {
                    Button("Refresh Now") {
                        Task { await store.refreshNow(forcePorts: true) }
                    }
                    if store.cachedFrozenCount > 0 {
                        Button("Resume All Frozen (\(store.cachedFrozenCount))") {
                            store.resumeAllFrozen()
                        }
                    } else {
                        Button("Quiet Mode — Freeze Heavy AI") {
                            store.freezeHeavySpawned()
                        }
                    }
                    Button("Copy Diagnostic Report") {
                        store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostic report")
                    }
                    Divider()
                    Toggle("Demo Data", isOn: $store.showDemoData)
                    SettingsLink {
                        Text("Settings…")
                    }
                    Divider()
                    Button("Quit WhatsUp") {
                        NSApplication.shared.terminate(nil)
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: footerControlHeight, height: footerControlHeight)
                        .contentShape(Circle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: footerControlHeight, height: footerControlHeight)
                .glassEffect(.regular.interactive(), in: Circle())
                .fixedSize()
            }
        }
    }
}

private struct PopoverVerticalRail: View {
    let visible: Bool

    var body: some View {
        GeometryReader { geo in
            if visible {
                let stemX: CGFloat = 5.5
                Path { path in
                    path.move(to: CGPoint(x: stemX, y: 0))
                    path.addLine(to: CGPoint(x: stemX, y: geo.size.height))
                }
                .stroke(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            }
        }
        .padding(.vertical, -5.5)
    }
}

private struct TreeConnector: View {
    let isLast: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let stemX: CGFloat = 5.5
            let midY = h * 0.5

            Path { path in
                path.move(to: CGPoint(x: stemX, y: 0))
                path.addLine(to: CGPoint(x: stemX, y: isLast ? midY : h))
                path.move(to: CGPoint(x: stemX, y: midY))
                path.addLine(to: CGPoint(x: w - 4, y: midY))
            }
            .stroke(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, lineCap: .round))
        }
        .padding(.vertical, -5.5)
    }
}
