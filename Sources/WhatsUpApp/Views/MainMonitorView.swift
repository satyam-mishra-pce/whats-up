import AppKit
import SwiftUI
import WhatsUpCore

struct MainMonitorView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: MonitorStore
    @Namespace private var navNS
    @Namespace private var toolbarMorphNS
    @FocusState private var searchFocused: Bool
    @State private var horizontalScrollOffset: CGFloat = 0
    @State private var scrollableViewportWidth: CGFloat = 520
    @State private var dragStartSidebarWidth: CGFloat?
    @State private var isFullScreen: Bool = false
    @State private var titlebarCenterY: CGFloat = 26
    @State private var trafficLightTrailingX: CGFloat = 78
    @State private var scrollGate = ScrollHoverGate()
    @State private var splitHover = SplitTableHoverState()

    private let toolbarControlHeight: CGFloat = 32

    private var isFluidZeroScrollMode: Bool {
        store.tablePreset == .focused
    }

    private var tableOverflowsHorizontally: Bool {
        !isFluidZeroScrollMode && (estimatedScrollableWidth > scrollableViewportWidth + 2)
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // Unified Titlebar Toolbar aligned on the exact traffic light vertical centerline
                headerBar
                    .padding(.leading, isFullScreen ? 18 : trafficLightTrailingX + 12)
                    .padding(.trailing, 14)
                    .frame(height: max(44, titlebarCenterY * 2))

                HStack(alignment: .top, spacing: 0) {
                    // Left Main Workspace
                    VStack(spacing: 0) {
                        if shouldShowScopeStrip {
                            scopeAndAlertStrip
                                .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
                                .padding(.trailing, 14)
                                .padding(.top, 2)
                                .padding(.bottom, 8)
                                .transition(.opacity)
                        }

                        Rectangle()
                            .fill(Color.primary.opacity(0.10))
                            .frame(height: 0.5)

                        if store.selectedTab == .history {
                            HistoryTimelineView(store: store)
                        } else if store.selectedTab == .ports {
                            portsTableView
                        } else {
                            tableSection
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .overlay(alignment: .bottom) {
                        VStack(spacing: 8) {
                            if !store.selectedProcessIDs.isEmpty {
                                multiSelectBulkBar
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                            if let message = store.statusMessage {
                                HStack(spacing: 10) {
                                    Text(message)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.primary)
                                    if let action = store.statusAction {
                                        Button {
                                            withAnimation(Motion.resolved(Motion.snappy)) {
                                                action.perform()
                                                store.clearStatusToast()
                                            }
                                        } label: {
                                            Text(action.label)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundStyle(Palette.cpu)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .glassCapsule()
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                            if store.showBottomStatusBar && store.selectedTab != .history {
                                bottomStatusBar
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                    }

                    // Resizable & Collapsible Trailing Liquid Glass Sidebar
                    if store.showSidebar {
                        sidebarResizeHandle

                        RightPanelView(store: store)
                            .frame(width: store.sidebarWidth)
                            .padding(.top, 2)
                            .padding(.trailing, 14)
                            .padding(.bottom, 14)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
            }
            .ignoresSafeArea(.container, edges: .top)

            if store.showCommandPalette {
                CommandPaletteView(store: store)
                    .transition(.opacity)
                    .zIndex(50)
            }
        }
        .environment(\.glassNamespace, navNS)
        .background(CalmWindowBackdrop())
        .background(
            TitlebarWindowConfigurator(
                isFullScreen: $isFullScreen,
                titlebarCenterY: $titlebarCenterY,
                trafficLightTrailingX: $trafficLightTrailingX
            )
        )
        .onChange(of: store.selectedTab) { _, _ in
            store.hoveredSliceID = nil
            splitHover.hoveredRowID = nil
        }
        .animation(Motion.resolved(Motion.snappy), value: store.selectedTab)
        .animation(Motion.resolved(Motion.snappy), value: store.statusMessage)
        .animation(Motion.resolved(Motion.snappy), value: store.showSidebar)
        .animation(Motion.resolved(Motion.snappy), value: store.selectedProcessIDs.isEmpty)
        .animation(Motion.resolved(Motion.snappy), value: store.showCommandPalette)
        .onKeyPress(.downArrow) {
            guard !searchFocused, !store.showCommandPalette else { return .ignored }
            moveSelection(delta: 1)
            return .handled
        }
        .onKeyPress(.upArrow) {
            guard !searchFocused, !store.showCommandPalette else { return .ignored }
            moveSelection(delta: -1)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            guard !searchFocused, !store.showCommandPalette else { return .ignored }
            return setSelectedGroupExpanded(true) ? .handled : .ignored
        }
        .onKeyPress(.leftArrow) {
            guard !searchFocused, !store.showCommandPalette else { return .ignored }
            return setSelectedGroupExpanded(false) ? .handled : .ignored
        }
        .onKeyPress(.escape) {
            if store.showCommandPalette {
                store.showCommandPalette = false
                return .handled
            }
            if searchFocused {
                if !store.searchQuery.isEmpty {
                    store.searchQuery = ""
                } else {
                    searchFocused = false
                }
                return .handled
            }
            if !store.selectedProcessIDs.isEmpty {
                store.clearMultiSelect()
                return .handled
            }
            if store.selectedTab == .history {
                if store.historySelectedProcessID != nil {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.historySelectedProcessID = nil
                    }
                    return .handled
                }
                if store.historySelectedOwnerID != nil {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.historySelectedOwnerID = nil
                    }
                    return .handled
                }
                if store.historySelectedTimestamp != nil {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.selectHistoryMoment(nil, clearCulprit: true)
                    }
                    return .handled
                }
            }
            if store.inspectorTarget != nil {
                withAnimation(Motion.resolved(Motion.smooth)) {
                    store.popInspector()
                }
                return .handled
            }
            return .ignored
        }
        .background {
            Group {
                Button("") { searchFocused = true }
                    .keyboardShortcut("f", modifiers: [.command])
                Button("") {
                    guard !searchFocused, !store.showCommandPalette else { return }
                    if !store.selectedProcessIDs.isEmpty {
                        store.stopSelectedProcesses()
                    } else if let proc = store.selectedProcess {
                        store.stop(process: proc, includeChildren: false)
                    }
                }
                .keyboardShortcut(.delete, modifiers: [.command])
            }
            .hidden()
        }
        .onAppear {
            store.isMonitorWindowVisible = true
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            Task { await store.refreshNow(forcePorts: true) }
        }
        .onDisappear {
            store.isMonitorWindowVisible = false
            DispatchQueue.main.async {
                let hasOtherNormalWindow = NSApp.windows.contains {
                    $0.isVisible && $0.level == .normal && $0.canBecomeMain
                }
                if !hasOtherNormalWindow {
                    NSApp.setActivationPolicy(.accessory)
                }
            }
        }
    }

    // MARK: - Sidebar Interactive Resize Rail

    private var sidebarResizeHandle: some View {
        Rectangle()
            .fill(Color.clear)
            .frame(width: 8)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        if dragStartSidebarWidth == nil {
                            dragStartSidebarWidth = store.sidebarWidth
                        }
                        let base = dragStartSidebarWidth ?? store.sidebarWidth
                        let proposed = base - value.translation.width
                        store.sidebarWidth = min(450, max(328, proposed))
                    }
                    .onEnded { _ in
                        dragStartSidebarWidth = nil
                    }
            )
    }

    // MARK: - Unified Titlebar Top Header Bar (Inline With Traffic Lights, Centered Tabs & Morphing Selection CTAs)

    private var headerBar: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 8)

            nativeLensPicker
                .frame(width: 468, height: toolbarControlHeight)

            Spacer(minLength: 8)

            // Fixed-width morph zone: when an item is active, CTAs liquidly morph out
            // to the left of the Filter capsule as Filter shrinks — zero layout shift on tabs!
            toolbarFilterAndSelectionCluster

            // Equal 32×32 Liquid Glass circular toolbar buttons
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(Motion.resolved(Motion.snappy)) {
                            store.isPaused.toggle()
                        }
                    } label: {
                        Image(systemName: store.isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: toolbarControlHeight, height: toolbarControlHeight)
                            .contentShape(Circle())
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .help(store.isPaused ? "Resume sampling (⌘P)" : "Pause sampling (⌘P)")

                    Button {
                        withAnimation(Motion.resolved(Motion.snappy)) {
                            store.showSidebar.toggle()
                        }
                    } label: {
                        Image(systemName: "sidebar.right")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(store.showSidebar ? .primary : .secondary)
                            .frame(width: toolbarControlHeight, height: toolbarControlHeight)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .help(store.showSidebar ? "Hide Sidebar (⌘\\)" : "Show Sidebar (⌘\\)")

                    ToolbarOverflowMenu(store: store, size: toolbarControlHeight)
                }
            }
        }
    }

    private enum ActiveToolbarSelection {
        case multiSelect([MonitoredProcess])
        case process(MonitoredProcess)
        case harnessGroup(HarnessTreeGroup)
        case serviceBucket(HarnessServiceBucket)
        case harnessBranch(HarnessTreeBranch)
        case agentSession(AgentSessionSummary)
        case project(ProjectGroup)
        case model(ModelGroup)

        /// Keyed strictly by button slot count so switching between 3-button selections
        /// updates icons cleanly in-place instead of tearing down and re-morphing from the Filter capsule.
        var layoutKey: String {
            switch self {
            case .harnessGroup(let g) where g.isOrphanGroup:
                "cta-2"
            default:
                "cta-3"
            }
        }
    }

    private var activeToolbarSelection: ActiveToolbarSelection? {
        if store.selectedTab == .history { return nil }
        if !store.selectedProcessIDs.isEmpty {
            let procs = store.selectedMultiProcesses
            if !procs.isEmpty {
                return .multiSelect(procs)
            }
        }
        guard let target = store.inspectorTarget else { return nil }
        switch target {
        case .process(let id):
            if let proc = store.snapshot.allProcesses.first(where: { $0.identity == id }) {
                return .process(proc)
            }
        case .harnessGroup(let id):
            if let g = store.harnessTreeGroups.first(where: { $0.id == id }) {
                return .harnessGroup(g)
            }
        case .serviceBucket(let id):
            if let b = store.serviceBucket(id: id) {
                return .serviceBucket(b)
            }
        case .harnessBranch(let id):
            if let b = store.harnessTreeBranches.first(where: { $0.id == id }) {
                return .harnessBranch(b)
            }
        case .agentSession(let id):
            if let s = store.knownAgentSessions.first(where: { $0.id == id }) {
                return .agentSession(s)
            }
        case .project(let id):
            if let p = store.projectGroups.first(where: { $0.id == id }) {
                return .project(p)
            }
        case .model(let id):
            if let m = store.modelGroups.first(where: { $0.id == id }) {
                return .model(m)
            }
        }
        return nil
    }

    private var toolbarFilterAndSelectionCluster: some View {
        let active = activeToolbarSelection
        let morphKey = active?.layoutKey ?? "none"
        let ctaTransition: AnyTransition = .asymmetric(
            insertion: .scale(scale: 0.62).combined(with: .opacity).combined(with: .offset(x: 20)),
            removal: .scale(scale: 0.62).combined(with: .opacity).combined(with: .offset(x: 20))
        )

        return GlassEffectContainer(spacing: 7) {
            HStack(spacing: 7) {
                if let active {
                    selectionCTAButtons(for: active)
                        .transition(ctaTransition)
                }

                // Filter Capsule — shrinks cleanly on its left edge as CTAs morph out
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField("Filter…", text: $store.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .frame(maxWidth: .infinity)
                        .focused($searchFocused)
                    if !store.searchQuery.isEmpty {
                        Button {
                            store.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    } else if active == nil {
                        Button {
                            store.showCommandPalette = true
                        } label: {
                            Text("⌘K")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.tertiary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Open Command Palette (⌘K)")
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    }
                }
                .padding(.horizontal, 11)
                .frame(maxWidth: .infinity)
                .frame(height: toolbarControlHeight)
                .glassEffect(.regular, in: Capsule())
                .glassEffectID("toolbar-filter", in: toolbarMorphNS)
            }
        }
        .frame(width: 252, height: toolbarControlHeight)
        .animation(Motion.resolved(.spring(duration: 0.40, bounce: 0.14)), value: morphKey)
    }

    @ViewBuilder
    private func selectionCTAButtons(for selection: ActiveToolbarSelection) -> some View {
        switch selection {
        case .multiSelect(let procs):
            morphCTAButton(
                id: "cta-primary",
                symbol: "snowflake",
                help: "Freeze \(procs.count) selected processes"
            ) {
                store.freezeSelectedProcesses()
            }
            morphCTAButton(
                id: "cta-destructive",
                symbol: "stop.fill",
                foreground: Palette.orphan,
                tint: Palette.orphan.opacity(0.18),
                help: "Stop \(procs.count) selected processes"
            ) {
                store.stopSelectedProcesses()
            }
            morphCTAButton(
                id: "cta-overflow",
                symbol: "xmark",
                help: "Clear selection"
            ) {
                withAnimation(Motion.resolved(Motion.snappy)) {
                    store.clearMultiSelect()
                }
            }

        case .process(let proc):
            let isStopping = store.stoppingIdentities.contains(proc.identity)
            let forceReady = store.forceKillReadyIdentities.contains(proc.identity)
            let isFrozen = store.isFrozen(proc)
            let primaryPort = proc.listeningPorts.min(by: { $0.port < $1.port })

            if store.selectedTab == .ports, let port = primaryPort {
                morphCTAButton(
                    id: "cta-primary",
                    symbol: "arrow.up.right",
                    help: "Open http://127.0.0.1:\(String(port.port))"
                ) {
                    store.openPortInBrowser(port)
                }
            } else {
                morphCTAButton(
                    id: "cta-primary",
                    symbol: isFrozen ? "play.fill" : "snowflake",
                    foreground: isFrozen ? Palette.frozen : .primary,
                    tint: isFrozen ? Palette.frozen.opacity(0.22) : nil,
                    help: isFrozen ? "Resume \(proc.name) (SIGCONT)" : "Freeze \(proc.name) (SIGSTOP)"
                ) {
                    if isFrozen {
                        store.resume(process: proc)
                    } else {
                        store.freeze(process: proc)
                    }
                }
            }

            if isStopping {
                ProgressView()
                    .controlSize(.mini)
                    .frame(width: toolbarControlHeight, height: toolbarControlHeight)
                    .glassEffect(.regular, in: Circle())
                    .glassEffectID("cta-destructive", in: toolbarMorphNS)
                    .glassEffectTransition(.matchedGeometry)
            } else {
                morphCTAButton(
                    id: "cta-destructive",
                    symbol: forceReady ? "exclamationmark" : "stop.fill",
                    symbolSize: forceReady ? 12 : 10.5,
                    foreground: Palette.orphan,
                    tint: (forceReady || proc.role == .orphaned) ? Palette.orphan.opacity(0.22) : nil,
                    help: forceReady ? "Still running — click to Force Quit \(proc.name)" : "Stop \(proc.name)"
                ) {
                    store.stop(process: proc, includeChildren: false)
                }
            }

            morphCTAMenu(id: "cta-overflow", help: "More actions for \(proc.name)") {
                ProcessRowContextMenu(store: store, process: proc)
            }

        case .harnessGroup(let g):
            let hasDir = !g.workingDirectory.isEmpty && g.workingDirectory != "/" && g.workingDirectory != NSHomeDirectory()
            let hasSpawned = !g.agents.isEmpty || g.serviceBuckets.contains { $0.kind != .coreRuntime }

            if g.isOrphanGroup {
                morphCTAButton(
                    id: "cta-destructive",
                    symbol: "trash",
                    foreground: Palette.orphan,
                    tint: Palette.orphan.opacity(0.22),
                    help: "Clean all orphaned processes"
                ) {
                    store.terminateGroup(g, includeHarnessCore: true, force: false)
                }
            } else {
                let allFrozen = store.areAllFrozen(g.allProcesses)
                morphCTAButton(
                    id: "cta-primary",
                    symbol: allFrozen ? "play.fill" : "snowflake",
                    foreground: allFrozen ? Palette.frozen : .primary,
                    tint: allFrozen ? Palette.frozen.opacity(0.22) : nil,
                    help: allFrozen ? "Resume \(g.title) processes" : "Freeze \(g.title) processes"
                ) {
                    if allFrozen {
                        store.resumeProcesses(g.allProcesses, label: g.title)
                    } else {
                        store.freezeProcesses(g.allProcesses, label: g.title)
                    }
                }
                morphCTAButton(
                    id: "cta-destructive",
                    symbol: "stop.fill",
                    symbolSize: 10.5,
                    foreground: Palette.orphan,
                    help: hasSpawned ? "Stop spawned processes in \(g.title)" : "Stop all in \(g.title)"
                ) {
                    store.terminateGroup(g, includeHarnessCore: !hasSpawned, force: false)
                }
            }

            morphCTAMenu(id: "cta-overflow", help: "More actions for \(g.title)") {
                if !g.isOrphanGroup && hasSpawned {
                    Button("Stop Spawned Processes") {
                        store.terminateGroup(g, includeHarnessCore: false, force: false)
                    }
                }
                Button(g.isOrphanGroup ? "Clean All Orphans" : "Stop All in \(g.title)", role: .destructive) {
                    store.terminateGroup(g, includeHarnessCore: true, force: false)
                }
                if hasDir {
                    Divider()
                    Button("Reveal in Finder") { store.revealInFinder(path: g.workingDirectory) }
                    Button("Copy Path") { store.copyToClipboard(g.workingDirectory, label: "Copied path") }
                }
                Divider()
                Button("Copy Diagnostic Report") {
                    store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostics")
                }
            }

        case .serviceBucket(let bucket):
            let allFrozen = store.areAllFrozen(bucket.processes)
            morphCTAButton(
                id: "cta-primary",
                symbol: allFrozen ? "play.fill" : "snowflake",
                foreground: allFrozen ? Palette.frozen : .primary,
                tint: allFrozen ? Palette.frozen.opacity(0.22) : nil,
                help: allFrozen ? "Resume all in \(bucket.kind.title)" : "Freeze all in \(bucket.kind.title)"
            ) {
                if allFrozen {
                    store.resumeProcesses(bucket.processes, label: bucket.kind.title)
                } else {
                    store.freezeProcesses(bucket.processes, label: bucket.kind.title)
                }
            }
            morphCTAButton(
                id: "cta-destructive",
                symbol: "stop.fill",
                symbolSize: 10.5,
                foreground: Palette.orphan,
                tint: bucket.hasOrphans ? Palette.orphan.opacity(0.22) : nil,
                help: "Stop all in \(bucket.kind.title)"
            ) {
                store.terminateBucket(bucket, force: false)
            }
            morphCTAMenu(id: "cta-overflow", help: "More actions for \(bucket.kind.title)") {
                Button("Force Quit All (SIGKILL)", role: .destructive) {
                    store.terminateBucket(bucket, force: true)
                }
                Divider()
                Button("Copy Diagnostic Report") {
                    store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostics")
                }
            }

        case .agentSession(let session):
            let hasDir = !session.workingDirectory.isEmpty && session.workingDirectory != "/" && session.workingDirectory != NSHomeDirectory()
            let allProcs = (session.selfProcess.map { [$0] } ?? []) + session.spawnedProcesses
            let allFrozen = store.areAllFrozen(allProcs)

            morphCTAButton(
                id: "cta-primary",
                symbol: allFrozen ? "play.fill" : "snowflake",
                foreground: allFrozen ? Palette.frozen : .primary,
                tint: allFrozen ? Palette.frozen.opacity(0.22) : nil,
                help: allFrozen ? "Resume \(session.agentKind.displayName)" : "Freeze \(session.agentKind.displayName)"
            ) {
                if allFrozen {
                    store.resumeProcesses(allProcs, label: session.agentKind.displayName)
                } else {
                    store.freezeProcesses(allProcs, label: session.agentKind.displayName)
                }
            }
            morphCTAButton(
                id: "cta-destructive",
                symbol: "stop.fill",
                symbolSize: 10.5,
                foreground: Palette.orphan,
                help: session.spawnedProcesses.isEmpty ? "Stop \(session.agentKind.displayName)" : "Stop spawned processes"
            ) {
                store.terminateSession(session, includeAgentCore: session.spawnedProcesses.isEmpty, force: false)
            }
            morphCTAMenu(id: "cta-overflow", help: "More actions for \(session.agentKind.displayName)") {
                if !session.spawnedProcesses.isEmpty {
                    Button("Stop Spawned Processes") {
                        store.terminateSession(session, includeAgentCore: false, force: false)
                    }
                }
                Button("Stop Agent & Spawned", role: .destructive) {
                    store.terminateSession(session, includeAgentCore: true, force: false)
                }
                if hasDir {
                    Divider()
                    Button("Reveal in Finder") { store.revealInFinder(path: session.workingDirectory) }
                    Button("Copy Path") { store.copyToClipboard(session.workingDirectory, label: "Copied path") }
                }
            }

        case .harnessBranch(let branch):
            let allProcs = branch.allSessions.flatMap { ($0.selfProcess.map { [$0] } ?? []) + $0.spawnedProcesses }
            morphCTAButton(
                id: "cta-primary",
                symbol: "snowflake",
                help: "Freeze \(branch.primarySession.agentKind.displayName)"
            ) {
                store.freezeProcesses(allProcs, label: branch.primarySession.agentKind.displayName)
            }
            morphCTAButton(
                id: "cta-destructive",
                symbol: "stop.fill",
                symbolSize: 10.5,
                foreground: Palette.orphan,
                help: "Stop spawned processes"
            ) {
                if branch.isHarnessContainer {
                    store.terminateBranch(branch, includeHarness: false, force: false)
                } else {
                    store.terminateSession(branch.primarySession, includeAgentCore: false, force: false)
                }
            }
            morphCTAMenu(id: "cta-overflow", help: "More actions") {
                Button("Stop All", role: .destructive) {
                    if branch.isHarnessContainer {
                        store.terminateBranch(branch, includeHarness: true, force: false)
                    } else {
                        store.terminateSession(branch.primarySession, includeAgentCore: true, force: false)
                    }
                }
            }

        case .project(let proj):
            let hasDir = !proj.workingDirectory.isEmpty && proj.workingDirectory != "/"
            let spawned = proj.processes.filter { $0.role != .agentCore }
            let allFrozen = store.areAllFrozen(proj.processes)
            if hasDir {
                morphCTAButton(
                    id: "cta-primary",
                    symbol: "folder",
                    help: "Reveal \(proj.displayName) in Finder"
                ) {
                    store.revealInFinder(path: proj.workingDirectory)
                }
            } else {
                morphCTAButton(
                    id: "cta-primary",
                    symbol: allFrozen ? "play.fill" : "snowflake",
                    foreground: allFrozen ? Palette.frozen : .primary,
                    tint: allFrozen ? Palette.frozen.opacity(0.22) : nil,
                    help: allFrozen ? "Resume \(proj.displayName) processes" : "Freeze \(proj.displayName) processes"
                ) {
                    if allFrozen {
                        store.resumeProcesses(proj.processes, label: proj.displayName)
                    } else {
                        store.freezeProcesses(proj.processes, label: proj.displayName)
                    }
                }
            }
            morphCTAButton(
                id: "cta-destructive",
                symbol: "stop.fill",
                symbolSize: 10.5,
                foreground: Palette.orphan,
                help: spawned.isEmpty ? "Stop all in \(proj.displayName)" : "Stop spawned processes in \(proj.displayName)"
            ) {
                let targets = spawned.isEmpty ? proj.processes : spawned
                store.terminateProcesses(targets, label: spawned.isEmpty ? proj.displayName : "\(proj.displayName) spawned", force: false)
            }
            morphCTAMenu(id: "cta-overflow", help: "More actions for \(proj.displayName)") {
                if hasDir {
                    Button("Open in Terminal") { store.openInTerminal(path: proj.workingDirectory) }
                    Button("Reveal in Finder") { store.revealInFinder(path: proj.workingDirectory) }
                    Button("Copy Path") { store.copyToClipboard(proj.workingDirectory, label: "Copied path") }
                    Divider()
                }
                if !spawned.isEmpty {
                    Button("Clean Spawned Processes") {
                        store.terminateProcesses(spawned, label: "\(proj.displayName) spawned", force: false)
                    }
                }
                Button("Stop All in \(proj.displayName)", role: .destructive) {
                    store.terminateProcesses(proj.processes, label: proj.displayName, force: false)
                }
            }

        case .model(let model):
            let allFrozen = store.areAllFrozen(model.processes)
            morphCTAButton(
                id: "cta-primary",
                symbol: allFrozen ? "play.fill" : "snowflake",
                foreground: allFrozen ? Palette.frozen : .primary,
                tint: allFrozen ? Palette.frozen.opacity(0.22) : nil,
                help: allFrozen ? "Resume \(model.displayName) processes" : "Freeze \(model.displayName) processes"
            ) {
                if allFrozen {
                    store.resumeProcesses(model.processes, label: model.displayName)
                } else {
                    store.freezeProcesses(model.processes, label: model.displayName)
                }
            }
            morphCTAButton(
                id: "cta-destructive",
                symbol: "stop.fill",
                symbolSize: 10.5,
                foreground: Palette.orphan,
                help: "Stop \(model.displayName) processes"
            ) {
                store.terminateProcesses(model.processes, label: model.displayName, force: false)
            }
            morphCTAMenu(id: "cta-overflow", help: "More actions for \(model.displayName)") {
                Button("Copy Diagnostic Report") {
                    store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied report")
                }
            }
        }
    }

    private func morphCTAButton(
        id: String,
        symbol: String,
        symbolSize: CGFloat = 11.5,
        foreground: Color = .primary,
        tint: Color? = nil,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(foreground)
                .frame(width: toolbarControlHeight, height: toolbarControlHeight)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(
            tint.map { .regular.tint($0).interactive() } ?? .regular.interactive(),
            in: Circle()
        )
        .glassEffectID(id, in: toolbarMorphNS)
        .glassEffectTransition(.matchedGeometry)
        .help(help)
    }

    private func morphCTAMenu<MenuContent: View>(
        id: String,
        help: String,
        @ViewBuilder content: @escaping () -> MenuContent
    ) -> some View {
        Menu {
            content()
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: toolbarControlHeight, height: toolbarControlHeight)
                .contentShape(Circle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: toolbarControlHeight, height: toolbarControlHeight)
        .glassEffect(.regular.interactive(), in: Circle())
        .glassEffectID(id, in: toolbarMorphNS)
        .glassEffectTransition(.matchedGeometry)
        .fixedSize()
        .help(help)
    }

    @ViewBuilder
    private var columnsToggleMenuItems: some View {
        ForEach(OptionalColumn.allCases) { col in
            Toggle(
                col.rawValue,
                isOn: Binding(
                    get: { store.isColumnVisible(col) },
                    set: { _ in store.toggleColumnVisibility(col) }
                )
            )
        }
        Divider()
        Button("Show All Columns") {
            store.hiddenColumns.removeAll()
        }
    }

    private var nativeLensPicker: some View {
        let portCount = store.snapshot.aiPorts.count
        return Group {
            if #available(macOS 27.0, *) {
                Picker("View", selection: $store.selectedTab) {
                    ForEach(MonitorTab.allCases) { tab in
                        Text(tab == .ports && portCount > 0 ? "Ports (\(portCount))" : tab.rawValue)
                            .tag(tab)
                    }
                }
                .pickerStyle(.tabs)
            } else {
                Picker("View", selection: $store.selectedTab) {
                    ForEach(MonitorTab.allCases) { tab in
                        Text(tab == .ports && portCount > 0 ? "Ports (\(portCount))" : tab.rawValue)
                            .tag(tab)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .labelsHidden()
        .controlSize(.large)
        .buttonSizing(.flexible)
        .focusEffectDisabled()
    }

    // MARK: - Liquid Glass Category Scope & Status Strip

    private var shouldShowScopeStrip: Bool {
        if store.selectedTab == .history { return false }
        if store.selectedTab == .processes && store.categoryCounts.count > 1 { return true }
        if !store.snapshot.orphanedProcesses.isEmpty { return true }
        if store.frozenCount > 0 { return true }
        return false
    }

    private var scopeAndAlertStrip: some View {
        let orphans = store.snapshot.orphanedProcesses
        let frozenCount = store.frozenCount

        return HStack(spacing: 10) {
            if store.selectedTab == .processes {
                ScrollView(.horizontal, showsIndicators: false) {
                    GlassEffectContainer(spacing: 5) {
                        HStack(spacing: 5) {
                            scopeChip(
                                label: "All",
                                count: store.snapshot.aiProcesses.count,
                                isSelected: store.selectedCategoryFilter == nil,
                                isAlert: false
                            ) {
                                store.selectedCategoryFilter = nil
                            }
                            ForEach(store.categoryCounts, id: \.category) { item in
                                scopeChip(
                                    label: item.category.pluralLabel,
                                    count: item.count,
                                    isSelected: store.selectedCategoryFilter == item.category,
                                    isAlert: item.category == .orphan
                                ) {
                                    store.selectedCategoryFilter = (store.selectedCategoryFilter == item.category) ? nil : item.category
                                }
                            }
                        }
                        .padding(.vertical, 3)
                        .padding(.leading, 1)
                        .padding(.trailing, 14)
                    }
                }
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.0),
                            .init(color: .black, location: 0.94),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
            } else if !orphans.isEmpty {
                Text("\(orphans.count) orphaned AI process\(orphans.count == 1 ? "" : "es")")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Palette.orphan)
                Spacer(minLength: 8)
            } else {
                Spacer(minLength: 8)
            }

            if frozenCount > 0 || !orphans.isEmpty {
                GlassEffectContainer(spacing: 6) {
                    HStack(spacing: 6) {
                        if frozenCount > 0 {
                            Button {
                                store.resumeAllFrozen()
                            } label: {
                                HStack(spacing: 4.5) {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 8.5, weight: .semibold))
                                    Text("Resume \(frozenCount) Frozen")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: Capsule())
                        }

                        if !orphans.isEmpty {
                            Button {
                                store.stopAllOrphans()
                            } label: {
                                Text(orphans.count == 1 ? "Clean Orphan" : "Clean \(orphans.count) Orphans")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Palette.orphan)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.tint(Palette.orphan.opacity(0.18)).interactive(), in: Capsule())
                        }
                    }
                }
            }
        }
    }

    private func scopeChip(label: String, count: Int, isSelected: Bool, isAlert: Bool, action: @escaping () -> Void) -> some View {
        let fgColor: Color = {
            if isAlert {
                return Palette.orphan
            }
            return isSelected ? Color.primary : Color.primary.opacity(0.82)
        }()
        let countColor: Color = {
            if isAlert {
                return Palette.orphan.opacity(isSelected ? 0.92 : 0.78)
            }
            return isSelected ? Color.primary.opacity(0.74) : Color.secondary
        }()
        let activeBacking: Color = {
            guard isSelected else { return .clear }
            if isAlert {
                return Palette.orphan.opacity(colorScheme == .dark ? 0.22 : 0.14)
            }
            return Color.primary.opacity(colorScheme == .dark ? 0.17 : 0.11)
        }()

        return Button {
            withAnimation(Motion.resolved(Motion.snappy)) {
                action()
            }
        } label: {
            HStack(spacing: 4) {
                Text(label)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                Text("\(count)")
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(countColor)
            }
            .foregroundStyle(fgColor)
            .padding(.horizontal, 8.5)
            .padding(.vertical, 4.5)
            .background(activeBacking, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(
            (isSelected && isAlert) ? .regular.tint(Palette.orphan.opacity(0.18)).interactive() : .regular.interactive(),
            in: Capsule()
        )
    }

    // MARK: - Dedicated Ports Tab (Striped Port Manager)

    private var portsTableView: some View {
        let entries = store.filteredPorts

        return VStack(spacing: 0) {
            // Sticky Sortable Header
            HStack(spacing: 12) {
                sortHeaderButton(.port, width: 116, alignment: .leading)
                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.toggleSort(.name)
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("Service")
                            .font(.system(size: 11, weight: store.sortColumn == .name ? .semibold : .medium))
                        if store.sortColumn == .name {
                            Image(systemName: store.sortAscending ? "chevron.up" : "chevron.down")
                                .font(.system(size: 7.5, weight: .bold))
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(store.sortColumn == .name ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Sort by Service")
                sortHeaderButton(.agent, width: 150, alignment: .leading)
                sortHeaderButton(.cpu, width: 66, alignment: .trailing, tint: Palette.cpu)
                sortHeaderButton(.memory, width: 74, alignment: .trailing, tint: Palette.memory)
            }
            .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
            .frame(height: 31)

            Rectangle()
                .fill(Color.primary.opacity(0.10))
                .frame(height: 0.5)

            if entries.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "network")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text(store.trimmedSearchQuery.isEmpty ? "No AI listening ports" : "No ports matching \"\(store.searchQuery)\"")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("Local dev servers, Ollama, and agent gateways bound by AI processes appear here.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 64)
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                            LocalHoverRow(scrollGate: scrollGate) { isHovered in
                                portManagerRow(
                                    entry: entry,
                                    isStriped: store.showStripedRows && idx % 2 == 1,
                                    isHovered: isHovered
                                )
                            }
                        }
                    }
                    .padding(.bottom, store.showBottomStatusBar ? 62 : 16)
                }
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .onScrollPhaseChange { _, newPhase in
                    scrollGate.setScrolling(newPhase != .idle)
                }
            }
        }
    }

    private func portManagerRow(entry: PortEntry, isStriped: Bool, isHovered: Bool) -> some View {
        let proc = entry.process
        let info = store.presentation(for: proc)
        let isSelected = store.selectedProcessID == proc.identity
        let isOrphan = proc.role == .orphaned
        let rowH = store.rowDensity.rowHeight
        let cleanTitle = info.title.components(separatedBy: " · ").first?
            .replacingOccurrences(of: " :\(String(entry.port.port))", with: "") ?? proc.name
        let bgColor = rowSurfaceBackground(
            isSelected: isSelected,
            isCrossLit: false,
            isHovered: isHovered,
            isStriped: isStriped,
            isOrphan: isOrphan,
            colorScheme: colorScheme
        )

        return HStack(spacing: 12) {
            HStack(spacing: 6) {
                Text(":\(String(entry.port.port))")
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : (isOrphan ? Palette.orphan : Color.primary))
                CategoryPill(
                    text: entry.port.isLANExposed ? "LAN" : "Local",
                    compact: true,
                    isAlert: entry.port.isLANExposed
                )
            }
            .frame(width: 116, alignment: .leading)

            HStack(spacing: 8) {
                EntityIconView(process: proc, size: 19)
                VStack(alignment: .leading, spacing: 1) {
                    Text(cleanTitle)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .lineLimit(1)
                    Text(info.projectLabel ?? entry.port.address)
                        .font(.system(size: 11))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.80) : Color.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                if let kind = proc.agentKind, kind != .unknownAI {
                    EntityIconView(agentKind: kind, size: 16)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(info.causeTitle)
                        .font(.system(size: 12))
                        .foregroundStyle(isSelected ? Color.white : (isOrphan ? Palette.orphan : Color.primary))
                        .lineLimit(1)
                    if let sub = info.causeSubtitle {
                        Text(sub)
                            .font(.system(size: 10.5))
                            .foregroundStyle(isSelected ? Color.white.opacity(0.78) : Color.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(width: 150, alignment: .leading)

            Text(MetricFormat.cpu(store.normalizedCPU(for: proc)))
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color.white : Palette.cpu)
                .frame(width: 66, alignment: .trailing)

            Text(MetricFormat.bytesCompact(proc.memoryBytes))
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color.white : Palette.memory)
                .frame(width: 74, alignment: .trailing)
        }
        .environment(\.isRowSelected, isSelected)
        .padding(.horizontal, WorkspaceLayout.rowHorizontalPadding)
        .frame(height: rowH)
        .background(FinderRowSurface(color: bgColor, span: .full))
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(Motion.resolved(Motion.smooth)) {
                if isSelected {
                    store.clearInspector()
                } else {
                    store.inspect(.process(proc.identity))
                }
            }
        }
        .contextMenu {
            ProcessRowContextMenu(store: store, process: proc)
        }
    }

    // MARK: - Floating Liquid Glass Bottom Status Bar

    private var bottomStatusBar: some View {
        let aiCount = store.snapshot.aiProcesses.count
        let agentCount = store.snapshot.activeAgentCount
        let orphanCount = store.snapshot.orphanedProcesses.count
        let ports = store.groupedPorts

        return GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text("\(aiCount) AI process\(aiCount == 1 ? "" : "es")")
                    Text("·").foregroundStyle(.quaternary)
                    Text("\(agentCount) agent\(agentCount == 1 ? "" : "s")")
                    if orphanCount > 0 {
                        Text("·").foregroundStyle(.quaternary)
                        Text("\(orphanCount) orphan\(orphanCount == 1 ? "" : "s")")
                            .foregroundStyle(Palette.orphan)
                    }
                }
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .glassEffect(.regular, in: Capsule())

                Spacer(minLength: 8)

                if !ports.isEmpty && store.selectedTab != .ports {
                    HStack(spacing: 5) {
                        ForEach(ports.prefix(3)) { entry in
                            let isOrphan = entry.process.role == .orphaned
                            Button {
                                store.openPortInBrowser(entry.primaryPort)
                            } label: {
                                Text(entry.badgeText)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(isOrphan ? Palette.orphan : Color.primary.opacity(0.88))
                                    .padding(.horizontal, 10)
                                    .frame(height: 32)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(
                                isOrphan ? .regular.tint(Palette.orphan.opacity(0.20)).interactive() : .regular.interactive(),
                                in: Capsule()
                            )
                            .help("Open http://127.0.0.1:\(String(entry.primaryPort.port))")
                        }

                        Button {
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                store.selectedTab = .ports
                            }
                        } label: {
                            Text(ports.count > 3 ? "+\(ports.count - 3) Ports" : "Ports ▸")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 11)
                                .frame(height: 32)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: Capsule())
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Floating Multi-Select Bulk Action Bar

    private var multiSelectBulkBar: some View {
        let selected = store.selectedMultiProcesses
        let totalMem = selected.reduce(UInt64(0)) { $0 + $1.memoryBytes }

        return HStack(spacing: 10) {
            Text("\(selected.count) selected")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)
            Text("· \(MetricFormat.bytesCompact(totalMem))")
                .font(.system(size: 11.5))
                .monospacedDigit()
                .foregroundStyle(Palette.memory)

            Divider().frame(height: 14).opacity(0.3)

            Button {
                store.freezeSelectedProcesses()
            } label: {
                Label("Freeze", systemImage: "snowflake")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .controlSize(.small)

            Button {
                store.stopSelectedProcesses()
            } label: {
                Text("Stop \(selected.count)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Palette.orphan)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .controlSize(.small)

            Button {
                store.clearMultiSelect()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .glassCapsule()
        .shadow(color: Color.black.opacity(0.16), radius: 14, y: 6)
    }

    // MARK: - Table Rows Model & Unified Zero-Scroll / Extended Table Section

    private enum TableRowEntry: Identifiable {
        case groupHeader(GroupHeaderModel)
        case process(ProcessRowModel)
        case idleFold(activeCount: Int, idleCount: Int, idleCPU: Double, idleMem: UInt64)

        var id: String {
            switch self {
            case .groupHeader(let g): "grp-\(g.id)"
            case .process(let p): "proc-\(p.idPrefix)\(p.process.identity.pid)-\(p.process.identity.startTimeSec)"
            case .idleFold: "idle-fold"
            }
        }
    }

    private struct GroupHeaderModel {
        let id: String
        let title: String
        let subtitle: String
        let agentKind: AgentKind?
        let bucketKind: HarnessServiceBucketKind?
        let hostAppName: String?
        let fallbackCategory: ProcessCategory
        var customSymbol: String? = nil
        var customTint: Color? = nil
        let badgeText: String?
        let badgeTint: Color
        let inspectorTarget: InspectorTarget?
        let isOrphanSubtitle: Bool
        let selfMemoryBytes: UInt64
        let spawnedMemoryBytes: UInt64
        let agentSummary: String
        let cpuPercent: Double
        let cpuBarRatio: Double
        let memoryBytes: UInt64
        let memoryBarRatio: Double
        let harnessText: String
        let modelText: String
        let portText: String
        let projectText: String
        let uptimeText: String
        let diskBytesPerSec: Double
        let pidText: String
        let threadsText: String
        let statusText: String
        let isOrphan: Bool
        let isExpanded: Bool
        let hasChildren: Bool
        let indentLevel: Int
        let isLastChild: Bool
        let sliceID: String?
        let onToggle: () -> Void
    }

    private struct ProcessRowModel {
        let idPrefix: String
        let process: MonitoredProcess
        let title: String
        let subtitle: String
        let info: ProcessPresentation
        let isOrphanSubtitle: Bool
        let isSelfAgentProcess: Bool
        let indentLevel: Int
        let isLastChild: Bool
        let parentHasMoreSiblings: Bool
    }

    private var tableSection: some View {
        let rows = buildTableRows()
        let topCPU = store.snapshot.aiProcesses.map { store.normalizedCPU(for: $0) }.max() ?? 0
        let cpuBarScale = max(20.0, topCPU)
        let showPinnedEdge = !isFluidZeroScrollMode && horizontalScrollOffset > 2
        let bottomInset: CGFloat = store.showBottomStatusBar ? 62 : 16

        return VStack(spacing: 0) {
            // Sticky Column Header Row
            if isFluidZeroScrollMode {
                HStack(spacing: 0) {
                    pinnedColumnHeader(fluid: true)
                    scrollableColumnHeaders(extended: false)
                }
                .contextMenu {
                    tablePresetContextMenu
                }
            } else {
                HStack(spacing: 0) {
                    pinnedColumnHeader(fluid: false)
                        .overlay(alignment: .trailing) {
                            if showPinnedEdge {
                                Rectangle()
                                    .fill(Color.primary.opacity(0.12))
                                    .frame(width: 0.75)
                            }
                        }

                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: 31)
                        .overlay(alignment: .leading) {
                            scrollableColumnHeaders(extended: true)
                                .fixedSize(horizontal: true, vertical: false)
                                .offset(x: -horizontalScrollOffset)
                        }
                        .clipped()
                        .mask { tableEdgeFadeMask }
                        .contentShape(Rectangle())
                }
                .contextMenu {
                    tablePresetContextMenu
                }
            }

            Rectangle()
                .fill(Color.primary.opacity(0.10))
                .frame(height: 0.5)

            // Vertically Scrollable Body
            if rows.isEmpty {
                ScrollView(.vertical) {
                    emptyState
                }
            } else if isFluidZeroScrollMode {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { idx, entry in
                            let striped = store.showStripedRows && idx % 2 == 1
                            LocalHoverRow(scrollGate: scrollGate) { isHovered in
                                HStack(spacing: 0) {
                                    pinnedRowView(entry, isStriped: striped, fluid: true, isHovered: isHovered, onHoverChange: nil)
                                    scrollableRowView(entry, cpuBarScale: cpuBarScale, isStriped: striped, extended: false, isHovered: isHovered, onHoverChange: nil)
                                }
                                .background(
                                    FinderRowSurface(
                                        color: unifiedRowColor(for: entry, isStriped: striped, isHovered: isHovered),
                                        span: .full
                                    )
                                )
                            }
                        }
                    }
                    .padding(.top, 4)
                    .padding(.bottom, bottomInset)
                }
                .scrollIndicators(.automatic)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .onScrollPhaseChange { _, newPhase in
                    scrollGate.setScrolling(newPhase != .idle)
                }
            } else {
                // Pinned-Left + Horizontally Scrollable Power Mode (Developer / Full Telemetry)
                ScrollView(.vertical) {
                    HStack(alignment: .top, spacing: 0) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { idx, entry in
                                SplitHoverObserver(rowID: entry.id, hoverState: splitHover, scrollGate: scrollGate) { isHovered, onHover in
                                    pinnedRowView(
                                        entry,
                                        isStriped: store.showStripedRows && idx % 2 == 1,
                                        fluid: false,
                                        isHovered: isHovered,
                                        onHoverChange: onHover
                                    )
                                }
                            }
                        }
                        .frame(width: WorkspaceLayout.pinnedProcessWidth)
                        .overlay(alignment: .trailing) {
                            if showPinnedEdge {
                                LinearGradient(
                                    colors: [Color.black.opacity(0.08), Color.clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .frame(width: 8)
                                .offset(x: 8)
                                .allowsHitTesting(false)
                            }
                        }
                        .zIndex(1)

                        ScrollView(.horizontal, showsIndicators: true) {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(rows.enumerated()), id: \.element.id) { idx, entry in
                                    SplitHoverObserver(rowID: entry.id, hoverState: splitHover, scrollGate: scrollGate) { isHovered, onHover in
                                        scrollableRowView(
                                            entry,
                                            cpuBarScale: cpuBarScale,
                                            isStriped: store.showStripedRows && idx % 2 == 1,
                                            extended: true,
                                            isHovered: isHovered,
                                            onHoverChange: onHover
                                        )
                                    }
                                }
                            }
                            .padding(.bottom, 12)
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { scrollableViewportWidth = $0 }
                        .onScrollGeometryChange(for: CGFloat.self) { geo in
                            max(0, geo.contentOffset.x)
                        } action: { _, newOffset in
                            horizontalScrollOffset = newOffset
                        }
                        .mask { tableEdgeFadeMask }
                    }
                    .padding(.bottom, bottomInset)
                }
                .scrollIndicators(.automatic)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .onScrollPhaseChange { _, newPhase in
                    scrollGate.setScrolling(newPhase != .idle)
                }
            }
        }
    }

    @ViewBuilder
    private var tablePresetContextMenu: some View {
        ForEach(TablePreset.allCases) { preset in
            Toggle(
                preset.rawValue,
                isOn: Binding(
                    get: { store.tablePreset == preset },
                    set: { if $0 { store.tablePreset = preset } }
                )
            )
        }
        Divider()
        Toggle("Striped Rows", isOn: $store.showStripedRows)
        if store.tablePreset == .full {
            Divider()
            columnsToggleMenuItems
        }
    }

    @ViewBuilder
    private var tableEdgeFadeMask: some View {
        if tableOverflowsHorizontally {
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0.0),
                    .init(color: .black, location: 0.94),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            Rectangle()
        }
    }

    // MARK: - Column Headers

    private var showScrollableAgentColumn: Bool {
        store.selectedTab != .agents && store.isColumnVisibleInCurrentPreset(.agent)
    }

    private func pinnedColumnHeader(fluid: Bool) -> some View {
        let primaryColumn: SortColumn
        let label: String
        switch store.selectedTab {
        case .processes, .ports:
            primaryColumn = .name
            label = "Process"
        case .agents, .history:
            primaryColumn = .agent
            label = "Harness / Agent"
        case .projects:
            primaryColumn = .project
            label = "Project / Workspace"
        case .models:
            primaryColumn = .model
            label = "Model"
        }
        let isActive = store.sortColumn == primaryColumn

        return Button {
            withAnimation(Motion.resolved(Motion.snappy)) {
                store.toggleSort(primaryColumn)
            }
        } label: {
            HStack(spacing: 4) {
                Text(label)
                    .font(.system(size: 11, weight: isActive ? .semibold : .medium))
                    .foregroundStyle(isActive ? Color.primary : Color.secondary)
                if isActive {
                    Image(systemName: store.sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
            .padding(.trailing, 10)
            .frame(maxWidth: fluid ? .infinity : WorkspaceLayout.pinnedProcessWidth, minHeight: 31, maxHeight: 31, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Sort by \(label)")
    }

    private func unifiedRowColor(for entry: TableRowEntry, isStriped: Bool, isHovered: Bool) -> Color {
        switch entry {
        case .groupHeader(let g):
            let isLit = g.sliceID != nil && store.hoveredSliceID == g.sliceID
            let isSelectedGroup = g.inspectorTarget != nil && store.inspectorTarget == g.inspectorTarget
            return rowSurfaceBackground(
                isSelected: isSelectedGroup,
                isCrossLit: isLit,
                isHovered: isHovered,
                isStriped: false,
                isGroup: g.indentLevel == 0,
                isOrphan: g.isOrphan,
                colorScheme: colorScheme
            )
        case .process(let p):
            let proc = p.process
            let isSelected = store.selectedProcessID == proc.identity
            let isMulti = store.selectedProcessIDs.contains(proc.identity)
            let activeSlice = store.hoveredSliceID
            let matches = activeSlice.map { store.sliceMatches(sliceID: $0, process: proc, mode: store.selectedTab.pieMode) } ?? false
            let isCrossLit = p.indentLevel == 0 && activeSlice != nil && matches && !isHovered
            return rowSurfaceBackground(
                isSelected: isSelected,
                isMultiSelected: isMulti,
                isCrossLit: isCrossLit,
                isHovered: isHovered,
                isStriped: isStriped,
                isOrphan: proc.role == .orphaned,
                colorScheme: colorScheme
            )
        case .idleFold:
            return isHovered ? Color.primary.opacity(0.04) : Color.clear
        }
    }

    private func scrollableColumnHeaders(extended: Bool) -> some View {
        HStack(spacing: WorkspaceLayout.columnSpacing) {
            if showScrollableAgentColumn {
                sortHeaderButton(.agent, width: WorkspaceLayout.agentWidth, alignment: .leading)
            }

            sortHeaderButton(.cpu, width: WorkspaceLayout.cpuWidth, alignment: .trailing, tint: Palette.cpu)
            sortHeaderButton(.memory, width: WorkspaceLayout.ramWidth, alignment: .trailing, tint: Palette.memory)

            if extended {
                if store.isColumnVisibleInCurrentPreset(.harness) {
                    sortHeaderButton(.harness, width: WorkspaceLayout.harnessWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.model) {
                    sortHeaderButton(.model, width: WorkspaceLayout.modelWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.port) {
                    sortHeaderButton(.port, width: WorkspaceLayout.portWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.project) {
                    sortHeaderButton(.project, width: WorkspaceLayout.projectWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.uptime) {
                    sortHeaderButton(.uptime, width: WorkspaceLayout.uptimeWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.diskIO) {
                    sortHeaderButton(.diskIO, width: WorkspaceLayout.diskIOWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.pid) {
                    sortHeaderButton(.pid, width: WorkspaceLayout.pidWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.threads) {
                    sortHeaderButton(.threads, width: WorkspaceLayout.threadsWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.status) {
                    sortHeaderButton(.status, width: WorkspaceLayout.statusWidth, alignment: .leading)
                }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, WorkspaceLayout.trailingTablePadding)
        .frame(height: 31, alignment: .center)
    }

    private func sortHeaderButton(
        _ column: SortColumn,
        width: CGFloat,
        alignment: Alignment,
        tint: Color? = nil
    ) -> some View {
        let isActive = store.sortColumn == column
        let fg: Color = {
            if let tint {
                return isActive ? tint : tint.opacity(0.68)
            }
            return isActive ? Color.primary : Color.secondary
        }()

        return Button {
            withAnimation(Motion.resolved(Motion.snappy)) {
                store.toggleSort(column)
            }
        } label: {
            HStack(spacing: 3) {
                if alignment == .trailing { Spacer(minLength: 0) }
                Text(column.rawValue)
                    .font(.system(size: 11, weight: isActive ? .semibold : .medium))
                if isActive {
                    Image(systemName: store.sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 7.5, weight: .bold))
                }
                if alignment == .leading { Spacer(minLength: 0) }
            }
            .foregroundStyle(fg)
            .frame(width: width, alignment: alignment)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Sort by \(column.rawValue)")
    }

    // MARK: - Lockstep Pinned & Scrollable Row Rendering

    @ViewBuilder
    private func pinnedRowView(
        _ entry: TableRowEntry,
        isStriped: Bool,
        fluid: Bool,
        isHovered: Bool,
        onHoverChange: ((Bool) -> Void)?
    ) -> some View {
        switch entry {
        case .groupHeader(let g):
            let isDimmed = store.hoveredSliceID != nil && store.hoveredSliceID != g.sliceID
            let isLit = g.sliceID != nil && store.hoveredSliceID == g.sliceID
            let isSelectedGroup = g.inspectorTarget != nil && store.inspectorTarget == g.inspectorTarget
            PinnedGroupCell(
                groupID: g.id,
                title: g.title,
                subtitle: g.subtitle,
                agentKind: g.agentKind,
                bucketKind: g.bucketKind,
                hostAppName: g.hostAppName,
                fallbackCategory: g.fallbackCategory,
                customSymbol: g.customSymbol,
                customTint: g.customTint,
                badgeText: g.badgeText,
                badgeTint: g.badgeTint,
                isOrphanSubtitle: g.isOrphanSubtitle,
                selfMemoryBytes: g.selfMemoryBytes,
                spawnedMemoryBytes: g.spawnedMemoryBytes,
                isExpanded: g.isExpanded,
                hasChildren: g.hasChildren,
                rowHeight: g.indentLevel == 0 ? store.rowDensity.groupRowHeight : store.rowDensity.rowHeight,
                indentLevel: g.indentLevel,
                isLastChild: g.isLastChild,
                isSelected: isSelectedGroup,
                isHovered: isHovered,
                isCrossDimmed: isDimmed,
                isCrossHighlighted: isLit,
                backgroundSpan: fluid ? .none : .leadingHalf,
                onToggle: g.onToggle,
                onSelect: {
                    if let target = g.inspectorTarget {
                        withAnimation(Motion.resolved(Motion.smooth)) {
                            if store.inspectorTarget == target {
                                store.clearInspector()
                            } else {
                                store.inspect(target)
                            }
                        }
                    } else {
                        g.onToggle()
                    }
                },
                onHoverChange: onHoverChange
            )
            .frame(width: fluid ? nil : WorkspaceLayout.pinnedProcessWidth)

        case .process(let p):
            let proc = p.process
            let isSelected = store.selectedProcessID == proc.identity
            let isMulti = store.selectedProcessIDs.contains(proc.identity)
            let activeSlice = store.hoveredSliceID
            let matches = activeSlice.map { store.sliceMatches(sliceID: $0, process: proc, mode: store.selectedTab.pieMode) } ?? false
            let isCrossDimmed = p.indentLevel == 0 && activeSlice != nil && !matches && !isHovered
            let isCrossLit = p.indentLevel == 0 && activeSlice != nil && matches && !isHovered
            let isDimIdle = store.selectedTab == .processes && store.sortColumn == .cpu && !store.sortAscending && store.normalizedCPU(for: proc) < 0.1 && proc.role != .orphaned && !isSelected && !isHovered

            PinnedProcessCell(
                store: store,
                process: proc,
                title: p.title,
                subtitle: p.subtitle,
                isOrphanSubtitle: p.isOrphanSubtitle,
                isSelfAgentProcess: p.isSelfAgentProcess,
                indentLevel: p.indentLevel,
                isLastChild: p.isLastChild,
                parentHasMoreSiblings: p.parentHasMoreSiblings,
                rowHeight: store.rowDensity.rowHeight,
                isStriped: isStriped,
                isSelected: isSelected,
                isMultiSelected: isMulti,
                isHovered: isHovered,
                isCrossDimmed: isCrossDimmed,
                isCrossHighlighted: isCrossLit,
                isDimIdle: isDimIdle,
                backgroundSpan: fluid ? .none : .leadingHalf,
                onHoverChange: onHoverChange
            )
            .frame(width: fluid ? nil : WorkspaceLayout.pinnedProcessWidth)

        case .idleFold(_, let idleCount, _, _):
            Button {
                withAnimation(Motion.resolved(Motion.snappy)) {
                    store.windowShowIdleProcesses.toggle()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(store.windowShowIdleProcesses ? 90 : 0))
                    Text("\(idleCount) idle process\(idleCount == 1 ? "" : "es")")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    if isHovered {
                        Text(store.windowShowIdleProcesses ? "· Hide" : "· Click to expand")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
                .padding(.trailing, 10)
                .frame(maxWidth: fluid ? .infinity : WorkspaceLayout.pinnedProcessWidth, minHeight: WorkspaceLayout.idleFoldHeight, maxHeight: WorkspaceLayout.idleFoldHeight, alignment: .leading)
                .background(fluid ? Color.clear : (isHovered ? Color.primary.opacity(0.04) : Color.clear))
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.10))
                        .frame(height: 0.5)
                        .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { inside in
                onHoverChange?(inside)
            }
        }
    }

    @ViewBuilder
    private func scrollableRowView(
        _ entry: TableRowEntry,
        cpuBarScale: Double,
        isStriped: Bool,
        extended: Bool,
        isHovered: Bool,
        onHoverChange: ((Bool) -> Void)?
    ) -> some View {
        switch entry {
        case .groupHeader(let g):
            let isDimmed = store.hoveredSliceID != nil && store.hoveredSliceID != g.sliceID
            let isLit = g.sliceID != nil && store.hoveredSliceID == g.sliceID
            let isSelectedGroup = g.inspectorTarget != nil && store.inspectorTarget == g.inspectorTarget
            ScrollableGroupCells(
                store: store,
                groupID: g.id,
                showAgentColumn: showScrollableAgentColumn,
                showExtendedColumns: extended,
                agentSummary: g.agentSummary,
                cpuPercent: g.cpuPercent,
                cpuBarRatio: g.cpuBarRatio,
                memoryBytes: g.memoryBytes,
                memoryBarRatio: g.memoryBarRatio,
                harnessText: g.harnessText,
                modelText: g.modelText,
                portText: g.portText,
                projectText: g.projectText,
                uptimeText: g.uptimeText,
                diskBytesPerSec: g.diskBytesPerSec,
                pidText: g.pidText,
                threadsText: g.threadsText,
                statusText: g.statusText,
                isOrphan: g.isOrphan,
                isTopLevelGroup: g.indentLevel == 0,
                rowHeight: g.indentLevel == 0 ? store.rowDensity.groupRowHeight : store.rowDensity.rowHeight,
                isSelected: isSelectedGroup,
                isHovered: isHovered,
                isCrossDimmed: isDimmed,
                isCrossHighlighted: isLit,
                backgroundSpan: extended ? .trailingHalf : .none,
                onSelect: {
                    if let target = g.inspectorTarget {
                        withAnimation(Motion.resolved(Motion.smooth)) {
                            if store.inspectorTarget == target {
                                store.clearInspector()
                            } else {
                                store.inspect(target)
                            }
                        }
                    } else {
                        g.onToggle()
                    }
                },
                onHoverChange: onHoverChange
            )

        case .process(let p):
            let proc = p.process
            let isSelected = store.selectedProcessID == proc.identity
            let isMulti = store.selectedProcessIDs.contains(proc.identity)
            let activeSlice = store.hoveredSliceID
            let matches = activeSlice.map { store.sliceMatches(sliceID: $0, process: proc, mode: store.selectedTab.pieMode) } ?? false
            let isCrossDimmed = p.indentLevel == 0 && activeSlice != nil && !matches && !isHovered
            let isCrossLit = p.indentLevel == 0 && activeSlice != nil && matches && !isHovered
            let isDimIdle = store.selectedTab == .processes && store.sortColumn == .cpu && !store.sortAscending && store.normalizedCPU(for: proc) < 0.1 && proc.role != .orphaned && !isSelected && !isHovered

            ScrollableProcessCells(
                store: store,
                process: proc,
                info: p.info,
                showAgentColumn: showScrollableAgentColumn,
                showExtendedColumns: extended,
                cpuBarScale: cpuBarScale,
                rowHeight: store.rowDensity.rowHeight,
                isStriped: isStriped,
                isSelected: isSelected,
                isMultiSelected: isMulti,
                isHovered: isHovered,
                isCrossDimmed: isCrossDimmed,
                isCrossHighlighted: isCrossLit,
                isDimIdle: isDimIdle,
                backgroundSpan: extended ? .trailingHalf : .none,
                onHoverChange: onHoverChange
            )

        case .idleFold(_, _, let idleCPU, let idleMem):
            Button {
                withAnimation(Motion.resolved(Motion.snappy)) {
                    store.windowShowIdleProcesses.toggle()
                }
            } label: {
                HStack(spacing: WorkspaceLayout.columnSpacing) {
                    if showScrollableAgentColumn {
                        Spacer().frame(width: WorkspaceLayout.agentWidth)
                    }

                    Text(MetricFormat.cpu(idleCPU))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(Palette.cpu.opacity(0.75))
                        .frame(width: WorkspaceLayout.cpuWidth, alignment: .trailing)

                    Text(MetricFormat.bytesCompact(idleMem))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(Palette.memory.opacity(0.78))
                        .frame(width: WorkspaceLayout.ramWidth, alignment: .trailing)

                    if extended {
                        Spacer(minLength: 0)
                    }
                }
                .padding(.leading, 10)
                .padding(.trailing, WorkspaceLayout.trailingTablePadding)
                .frame(minWidth: extended ? estimatedScrollableWidth : nil, minHeight: WorkspaceLayout.idleFoldHeight, maxHeight: WorkspaceLayout.idleFoldHeight, alignment: .leading)
                .background(extended ? (isHovered ? Color.primary.opacity(0.04) : Color.clear) : Color.clear)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.primary.opacity(0.10))
                        .frame(height: 0.5)
                        .padding(.trailing, WorkspaceLayout.trailingTablePadding)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { inside in
                onHoverChange?(inside)
            }
        }
    }

    private var estimatedScrollableWidth: CGFloat {
        var widths: [CGFloat] = [WorkspaceLayout.cpuWidth, WorkspaceLayout.ramWidth]
        if showScrollableAgentColumn { widths.append(WorkspaceLayout.agentWidth) }
        if !isFluidZeroScrollMode {
            if store.isColumnVisibleInCurrentPreset(.harness) { widths.append(WorkspaceLayout.harnessWidth) }
            if store.isColumnVisibleInCurrentPreset(.model) { widths.append(WorkspaceLayout.modelWidth) }
            if store.isColumnVisibleInCurrentPreset(.port) { widths.append(WorkspaceLayout.portWidth) }
            if store.isColumnVisibleInCurrentPreset(.project) { widths.append(WorkspaceLayout.projectWidth) }
            if store.isColumnVisibleInCurrentPreset(.uptime) { widths.append(WorkspaceLayout.uptimeWidth) }
            if store.isColumnVisibleInCurrentPreset(.diskIO) { widths.append(WorkspaceLayout.diskIOWidth) }
            if store.isColumnVisibleInCurrentPreset(.pid) { widths.append(WorkspaceLayout.pidWidth) }
            if store.isColumnVisibleInCurrentPreset(.threads) { widths.append(WorkspaceLayout.threadsWidth) }
            if store.isColumnVisibleInCurrentPreset(.status) { widths.append(WorkspaceLayout.statusWidth) }
        }
        return widths.reduce(0, +) + CGFloat(max(0, widths.count - 1)) * WorkspaceLayout.columnSpacing + 10 + WorkspaceLayout.trailingTablePadding
    }

    // MARK: - Build Flat Lockstep Row List for Active Lens

    private func buildTableRows() -> [TableRowEntry] {
        let totalMemBytes = max(1, store.snapshot.system.totalMemoryBytes)
        let isSearching = !store.trimmedSearchQuery.isEmpty
        var out: [TableRowEntry] = []

        switch store.selectedTab {
        case .agents:
            // Default 3-Level Tree View:
            // Level 1: Harnesses / Local LLMs / Terminal Hosts / Exited Orphans / Background AI
            // Level 2: Agents + Categorized non-agent Service Buckets (Core Runtime, MCP & Language Servers, Dev Servers, Build & Test, UI & Helpers, Orphaned, Other Services)
            // Level 3: Agent's Self process + Spawned services, or Service Bucket's processes
            let groups = store.harnessTreeGroups
            let groupCPUScale = max(20.0, groups.map { store.normalizedCPU(raw: $0.totalCPUPercent) }.max() ?? 0)

            for group in groups {
                let isExpanded = group.hasChildren && (isSearching || !store.windowCollapsedGroupIDs.contains(group.id))
                let normCPU = store.normalizedCPU(raw: group.totalCPUPercent)
                let ports = group.allPorts
                let portText = ports.isEmpty ? "—" : (ports.count > 1 ? ":\(ports[0].port) +\(ports.count - 1)" : ":\(ports[0].port)")
                let modelText = group.distinctModels.isEmpty ? "—" : group.distinctModels.joined(separator: ", ")

                out.append(.groupHeader(GroupHeaderModel(
                    id: group.id,
                    title: group.title,
                    subtitle: harnessGroupSubtitle(group),
                    agentKind: group.agentKind,
                    bucketKind: nil,
                    hostAppName: group.hostAppName,
                    fallbackCategory: group.fallbackCategory,
                    badgeText: group.isOrphanGroup ? "Orphan" : nil,
                    badgeTint: group.isOrphanGroup ? Palette.orphan : .secondary,
                    inspectorTarget: .harnessGroup(group.id),
                    isOrphanSubtitle: group.isOrphanGroup,
                    selfMemoryBytes: group.selfMemoryBytes,
                    spawnedMemoryBytes: group.spawnedMemoryBytes,
                    agentSummary: "",
                    cpuPercent: normCPU,
                    cpuBarRatio: normCPU / groupCPUScale,
                    memoryBytes: group.totalMemoryBytes,
                    memoryBarRatio: Double(group.totalMemoryBytes) / Double(totalMemBytes),
                    harnessText: group.title,
                    modelText: modelText,
                    portText: portText,
                    projectText: group.primarySession.flatMap { cleanSessionProject($0) } ?? "—",
                    uptimeText: MetricFormat.uptime(since: group.startDate),
                    diskBytesPerSec: group.totalDiskBytesPerSec,
                    pidText: group.primarySession?.selfProcess.map { String($0.pid) } ?? "—",
                    threadsText: group.primarySession?.selfProcess.map { String($0.threadCount) } ?? "—",
                    statusText: group.isOrphanGroup ? "Orphaned" : "\(group.totalProcessCount) proc\(group.totalProcessCount == 1 ? "" : "s")",
                    isOrphan: group.isOrphanGroup,
                    isExpanded: isExpanded,
                    hasChildren: group.hasChildren,
                    indentLevel: 0,
                    isLastChild: false,
                    sliceID: "agent-\(group.id)",
                    onToggle: {
                        if group.hasChildren {
                            withAnimation(Motion.resolved(Motion.snappy)) { toggleGroup(group.id) }
                        }
                    }
                )))

                if isExpanded {
                    // Level 2a: Agents inside this Harness
                    let agentCount = group.agents.count
                    let bucketCount = group.serviceBuckets.count

                    for (aIdx, agent) in group.agents.enumerated() {
                        let children = agentDetailChildren(for: agent)
                        let hasChildren = !children.isEmpty
                        let agentExpanded = hasChildren && (isSearching || store.windowExpandedSubgroupIDs.contains(agent.id))
                        let agentCPU = store.normalizedCPU(raw: agent.totalCPUPercent)
                        let agentPorts = agent.allPorts
                        let agentPortText = agentPorts.isEmpty ? "—" : (agentPorts.count > 1 ? ":\(agentPorts[0].port) +\(agentPorts.count - 1)" : ":\(agentPorts[0].port)")
                        let isLastLevel2 = (aIdx == agentCount - 1) && bucketCount == 0

                        out.append(.groupHeader(GroupHeaderModel(
                            id: agent.id,
                            title: agent.agentKind.displayName,
                            subtitle: level2AgentSubtitle(agent),
                            agentKind: agent.agentKind,
                            bucketKind: nil,
                            hostAppName: nil,
                            fallbackCategory: .agent,
                            badgeText: agent.sessionName,
                            badgeTint: .secondary,
                            inspectorTarget: .agentSession(agent.id),
                            isOrphanSubtitle: agent.isOrphanGroup,
                            selfMemoryBytes: agent.selfMemoryBytes,
                            spawnedMemoryBytes: agent.spawnedMemoryBytes,
                            agentSummary: "",
                            cpuPercent: agentCPU,
                            cpuBarRatio: agentCPU / groupCPUScale,
                            memoryBytes: agent.totalMemoryBytes,
                            memoryBarRatio: Double(agent.totalMemoryBytes) / Double(totalMemBytes),
                            harnessText: group.title,
                            modelText: agent.model.confidence != .unknown ? agent.model.displayName : "—",
                            portText: agentPortText,
                            projectText: cleanSessionProject(agent) ?? "—",
                            uptimeText: MetricFormat.uptime(since: agent.startDate),
                            diskBytesPerSec: agent.totalDiskReadPerSec + agent.totalDiskWritePerSec,
                            pidText: agent.selfProcess.map { String($0.pid) } ?? "—",
                            threadsText: agent.selfProcess.map { String($0.threadCount) } ?? "—",
                            statusText: "\(children.count) proc\(children.count == 1 ? "" : "s")",
                            isOrphan: agent.isOrphanGroup,
                            isExpanded: agentExpanded,
                            hasChildren: hasChildren,
                            indentLevel: 1,
                            isLastChild: isLastLevel2,
                            sliceID: "agent-\(group.id)",
                            onToggle: {
                                if hasChildren {
                                    withAnimation(Motion.resolved(Motion.snappy)) { toggleSubgroup(agent.id) }
                                }
                            }
                        )))

                        if agentExpanded {
                            for (cIdx, item) in children.enumerated() {
                                let info = store.presentation(for: item.process)
                                out.append(.process(ProcessRowModel(
                                    idPrefix: "ag-\(agent.id)-",
                                    process: item.process,
                                    title: info.title,
                                    subtitle: item.label,
                                    info: info,
                                    isOrphanSubtitle: item.process.role == .orphaned,
                                    isSelfAgentProcess: item.isSelf,
                                    indentLevel: 2,
                                    isLastChild: cIdx == children.count - 1,
                                    parentHasMoreSiblings: !isLastLevel2
                                )))
                            }
                        }
                    }

                    // Level 2b: Categorized non-agent Service Buckets (Core Runtime, MCP & Language Servers, Dev Servers, Build & Test, UI & Helpers, Orphaned, Other Services)
                    for (bIdx, bucket) in group.serviceBuckets.enumerated() {
                        let isLastLevel2 = (bIdx == bucketCount - 1)
                        let bucketExpanded = isSearching || store.windowExpandedSubgroupIDs.contains(bucket.id)
                        let bucketCPU = store.normalizedCPU(raw: bucket.totalCPUPercent)
                        let bPorts = bucket.allPorts
                        let bPortText = bPorts.isEmpty ? "—" : (bPorts.count > 1 ? ":\(bPorts[0].port) +\(bPorts.count - 1)" : ":\(bPorts[0].port)")

                        out.append(.groupHeader(GroupHeaderModel(
                            id: bucket.id,
                            title: bucket.kind.title,
                            subtitle: serviceBucketSubtitle(bucket),
                            agentKind: nil,
                            bucketKind: bucket.kind,
                            hostAppName: nil,
                            fallbackCategory: bucket.kind.processCategory,
                            badgeText: nil,
                            badgeTint: bucket.kind.semanticTint,
                            inspectorTarget: .serviceBucket(bucket.id),
                            isOrphanSubtitle: bucket.hasOrphans,
                            selfMemoryBytes: bucket.kind == .coreRuntime ? bucket.totalMemoryBytes : 0,
                            spawnedMemoryBytes: bucket.kind == .coreRuntime ? 0 : bucket.totalMemoryBytes,
                            agentSummary: "",
                            cpuPercent: bucketCPU,
                            cpuBarRatio: bucketCPU / groupCPUScale,
                            memoryBytes: bucket.totalMemoryBytes,
                            memoryBarRatio: Double(bucket.totalMemoryBytes) / Double(totalMemBytes),
                            harnessText: group.title,
                            modelText: "—",
                            portText: bPortText,
                            projectText: "—",
                            uptimeText: "—",
                            diskBytesPerSec: bucket.totalDiskBytesPerSec,
                            pidText: "—",
                            threadsText: "—",
                            statusText: "\(bucket.processes.count) service\(bucket.processes.count == 1 ? "" : "s")",
                            isOrphan: bucket.hasOrphans,
                            isExpanded: bucketExpanded,
                            hasChildren: !bucket.processes.isEmpty,
                            indentLevel: 1,
                            isLastChild: isLastLevel2,
                            sliceID: "agent-\(group.id)",
                            onToggle: {
                                withAnimation(Motion.resolved(Motion.snappy)) { toggleSubgroup(bucket.id) }
                            }
                        )))

                        if bucketExpanded {
                            for (pIdx, proc) in bucket.processes.enumerated() {
                                let info = store.presentation(for: proc)
                                out.append(.process(ProcessRowModel(
                                    idPrefix: "bkt-\(bucket.id)-",
                                    process: proc,
                                    title: info.title,
                                    subtitle: info.subtitle,
                                    info: info,
                                    isOrphanSubtitle: info.isOrphaned,
                                    isSelfAgentProcess: false,
                                    indentLevel: 2,
                                    isLastChild: pIdx == bucket.processes.count - 1,
                                    parentHasMoreSiblings: !isLastLevel2
                                )))
                            }
                        }
                    }
                }
            }

        case .processes, .ports:
            let partition = store.processRowsPartition
            for proc in partition.active {
                let info = store.presentation(for: proc)
                out.append(.process(ProcessRowModel(
                    idPrefix: "",
                    process: proc,
                    title: info.title,
                    subtitle: info.subtitle,
                    info: info,
                    isOrphanSubtitle: info.isOrphaned,
                    isSelfAgentProcess: false,
                    indentLevel: 0,
                    isLastChild: false,
                    parentHasMoreSiblings: false
                )))
            }
            if !partition.idle.isEmpty {
                let idleMem = partition.idle.reduce(UInt64(0)) { $0 + $1.memoryBytes }
                let idleCPU = partition.idle.reduce(0.0) { $0 + store.normalizedCPU(for: $1) }
                out.append(.idleFold(activeCount: partition.active.count, idleCount: partition.idle.count, idleCPU: idleCPU, idleMem: idleMem))
                if store.windowShowIdleProcesses {
                    for (idx, proc) in partition.idle.enumerated() {
                        let info = store.presentation(for: proc)
                        out.append(.process(ProcessRowModel(
                            idPrefix: "idle-",
                            process: proc,
                            title: info.title,
                            subtitle: info.subtitle,
                            info: info,
                            isOrphanSubtitle: info.isOrphaned,
                            isSelfAgentProcess: false,
                            indentLevel: 1,
                            isLastChild: idx == partition.idle.count - 1,
                            parentHasMoreSiblings: false
                        )))
                    }
                }
            }

        case .projects:
            let projects = store.projectGroups
            let groupCPUScale = max(20.0, projects.map { store.normalizedCPU(raw: $0.totalCPUPercent) }.max() ?? 0)

            for project in projects {
                let gid = "proj-\(project.id)"
                let isExpanded = !store.windowCollapsedGroupIDs.contains(gid)
                let normCPU = store.normalizedCPU(raw: project.totalCPUPercent)
                let portText = project.ports.isEmpty ? "—" : (project.ports.count > 1 ? ":\(project.ports[0].port) +\(project.ports.count - 1)" : ":\(project.ports[0].port)")

                out.append(.groupHeader(GroupHeaderModel(
                    id: gid,
                    title: project.displayName,
                    subtitle: "\(project.agentNames.joined(separator: ", ")) · \(project.processes.count) process\(project.processes.count == 1 ? "" : "es")",
                    agentKind: nil,
                    bucketKind: nil,
                    hostAppName: nil,
                    fallbackCategory: .harness,
                    customSymbol: "folder.fill",
                    customTint: Palette.cpu,
                    badgeText: project.ports.isEmpty ? nil : ":\(String(project.ports[0].port))",
                    badgeTint: Palette.memory,
                    inspectorTarget: .project(project.id),
                    isOrphanSubtitle: project.hasOrphans,
                    selfMemoryBytes: project.selfMemoryBytes,
                    spawnedMemoryBytes: project.spawnedMemoryBytes,
                    agentSummary: project.agentNames.joined(separator: ", "),
                    cpuPercent: normCPU,
                    cpuBarRatio: normCPU / groupCPUScale,
                    memoryBytes: project.totalMemoryBytes,
                    memoryBarRatio: Double(project.totalMemoryBytes) / Double(totalMemBytes),
                    harnessText: "—",
                    modelText: "—",
                    portText: portText,
                    projectText: project.displayName,
                    uptimeText: "—",
                    diskBytesPerSec: project.totalDiskBytesPerSec,
                    pidText: "—",
                    threadsText: "—",
                    statusText: project.hasOrphans ? "Orphaned" : "\(project.processes.count) procs",
                    isOrphan: project.hasOrphans,
                    isExpanded: isExpanded,
                    hasChildren: !project.processes.isEmpty,
                    indentLevel: 0,
                    isLastChild: false,
                    sliceID: nil,
                    onToggle: {
                        withAnimation(Motion.resolved(Motion.snappy)) { toggleGroup(gid) }
                    }
                )))

                if isExpanded {
                    let projectSuffix = " · \(project.displayName)"
                    for (idx, proc) in project.processes.enumerated() {
                        let info = store.presentation(for: proc)
                        let cleanChildTitle = info.title.hasSuffix(projectSuffix)
                            ? String(info.title.dropLast(projectSuffix.count))
                            : info.title
                        out.append(.process(ProcessRowModel(
                            idPrefix: "prj-\(project.id)-",
                            process: proc,
                            title: cleanChildTitle,
                            subtitle: "\(info.causeTitle) · \(info.subtitle)",
                            info: info,
                            isOrphanSubtitle: info.isOrphaned,
                            isSelfAgentProcess: false,
                            indentLevel: 1,
                            isLastChild: idx == project.processes.count - 1,
                            parentHasMoreSiblings: false
                        )))
                    }
                }
            }

        case .models:
            let groups = store.modelGroups
            let groupCPUScale = max(20.0, groups.map { store.normalizedCPU(raw: $0.totalCPUPercent) }.max() ?? 0)

            for group in groups {
                let isExpanded = !store.windowCollapsedGroupIDs.contains("model-\(group.id)")
                let normCPU = store.normalizedCPU(raw: group.totalCPUPercent)
                let allPorts = group.processes.flatMap(\.listeningPorts).sorted { $0.port < $1.port }
                let portText = allPorts.isEmpty ? "—" : (allPorts.count > 1 ? ":\(allPorts[0].port) +\(allPorts.count - 1)" : ":\(allPorts[0].port)")
                let isLocal = group.processes.contains { $0.agentKind?.isLocalInference == true }
                let harnessNames: [String] = {
                    var seen: [String] = []
                    for p in group.processes {
                        if let h = store.displayHarnessLabel(for: p), !seen.contains(h) { seen.append(h) }
                    }
                    return seen
                }()

                out.append(.groupHeader(GroupHeaderModel(
                    id: "model-\(group.id)",
                    title: group.displayName,
                    subtitle: "\(group.agentNames.joined(separator: ", ")) · \(group.processes.count) process\(group.processes.count == 1 ? "" : "es")",
                    agentKind: isLocal ? group.processes.first?.agentKind : nil,
                    bucketKind: nil,
                    hostAppName: nil,
                    fallbackCategory: isLocal ? .localLLM : .agent,
                    badgeText: group.isIdentified ? (isLocal ? "Local" : "Cloud") : nil,
                    badgeTint: isLocal ? ProcessCategory.localLLM.semanticTint : Palette.cpu,
                    inspectorTarget: .model(group.id),
                    isOrphanSubtitle: group.hasOrphans,
                    selfMemoryBytes: group.selfMemoryBytes,
                    spawnedMemoryBytes: group.spawnedMemoryBytes,
                    agentSummary: group.agentNames.joined(separator: ", "),
                    cpuPercent: normCPU,
                    cpuBarRatio: normCPU / groupCPUScale,
                    memoryBytes: group.totalMemoryBytes,
                    memoryBarRatio: Double(group.totalMemoryBytes) / Double(totalMemBytes),
                    harnessText: harnessNames.isEmpty ? "—" : harnessNames.joined(separator: ", "),
                    modelText: group.isIdentified ? group.displayName : "—",
                    portText: portText,
                    projectText: "—",
                    uptimeText: "—",
                    diskBytesPerSec: group.totalDiskBytesPerSec,
                    pidText: "—",
                    threadsText: "—",
                    statusText: group.hasOrphans ? "Orphaned" : "\(group.processes.count) proc\(group.processes.count == 1 ? "" : "s")",
                    isOrphan: group.hasOrphans,
                    isExpanded: isExpanded,
                    hasChildren: !group.processes.isEmpty,
                    indentLevel: 0,
                    isLastChild: false,
                    sliceID: "model-\(group.id)",
                    onToggle: {
                        withAnimation(Motion.resolved(Motion.snappy)) { toggleGroup("model-\(group.id)") }
                    }
                )))

                if isExpanded {
                    for (idx, proc) in group.processes.enumerated() {
                        let info = store.presentation(for: proc)
                        let childTitle: String = {
                            if proc.name.lowercased() == "ollama", group.isIdentified {
                                if let badge = info.portBadge { return "ollama \(badge)" }
                                return "ollama"
                            }
                            return info.title
                        }()
                        out.append(.process(ProcessRowModel(
                            idPrefix: "mdl-\(group.id)-",
                            process: proc,
                            title: childTitle,
                            subtitle: "\(info.causeTitle) · \(info.subtitle)",
                            info: info,
                            isOrphanSubtitle: info.isOrphaned,
                            isSelfAgentProcess: false,
                            indentLevel: 1,
                            isLastChild: idx == group.processes.count - 1,
                            parentHasMoreSiblings: false
                        )))
                    }
                }
            }

        case .history:
            break
        }

        return out
    }

    private var emptyState: some View {
        let activeCategory = (store.selectedTab == .processes) ? store.selectedCategoryFilter : nil
        let isSearching = !store.trimmedSearchQuery.isEmpty
        return VStack(spacing: 10) {
            Image(systemName: activeCategory?.symbolName ?? "waveform.path.ecg")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(.tertiary)
            Text(
                isSearching
                    ? "No matches for \"\(store.searchQuery)\""
                    : (activeCategory.map { "No \($0.pluralLabel.lowercased()) running" } ?? "No AI processes running")
            )
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.primary)
            Text(
                isSearching
                    ? "Try searching a process name, :port, agent, harness, project, or model."
                    : (activeCategory != nil
                        ? "All processes in this category have exited. Clear the filter to view active AI workloads."
                        : "Start Herdr, Antigravity, Cursor, T3 Code, Codex, Claude Code, Pi, Hermes, or Ollama to track live usage and everything they spawn.")
            )
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 420)
            if activeCategory != nil {
                Button {
                    withAnimation(Motion.resolved(Motion.snappy)) {
                        store.selectedCategoryFilter = nil
                    }
                } label: {
                    Text("Show All AI Processes")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())
                .padding(.top, 4)
            } else if !isSearching && !store.showDemoData {
                Button {
                    store.showDemoData = true
                } label: {
                    Text("Preview with Demo Data")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Capsule())
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
    }

    // MARK: - Helpers

    private func toggleGroup(_ id: String) {
        if store.windowCollapsedGroupIDs.contains(id) {
            store.windowCollapsedGroupIDs.remove(id)
        } else {
            store.windowCollapsedGroupIDs.insert(id)
        }
    }

    private func toggleSubgroup(_ id: String) {
        if store.windowExpandedSubgroupIDs.contains(id) {
            store.windowExpandedSubgroupIDs.remove(id)
        } else {
            store.windowExpandedSubgroupIDs.insert(id)
        }
    }

    private func cleanSessionProject(_ session: AgentSessionSummary) -> String? {
        guard !session.projectName.isEmpty, session.projectName != "/", session.projectName != "." else {
            return nil
        }
        let comps = URL(fileURLWithPath: session.workingDirectory).pathComponents
        if (comps.count == 3 && comps[1] == "Users") || session.workingDirectory == NSHomeDirectory() {
            return nil
        }
        return session.projectName
    }

    private func harnessGroupSubtitle(_ group: HarnessTreeGroup) -> String {
        var parts: [String] = []
        if !group.isOrphanGroup && !group.badgeText.isEmpty {
            parts.append(group.badgeText)
        }
        if group.agentKind?.isLocalInference == true, let model = group.distinctModels.first {
            parts.append(model)
            if let port = group.allPorts.first {
                parts.append(":\(String(port.port))")
            }
            return parts.joined(separator: " · ")
        }
        if !group.agents.isEmpty {
            let n = group.agents.count
            parts.append("\(n) agent\(n == 1 ? "" : "s")")
        }
        if !group.serviceBuckets.isEmpty {
            let serviceProcCount = group.serviceBuckets.reduce(0) { $0 + $1.processes.count }
            let bucketCount = group.serviceBuckets.count
            if bucketCount == 1 {
                parts.append("\(serviceProcCount) \(group.serviceBuckets[0].kind.compactTitle.lowercased())")
            } else {
                parts.append("\(bucketCount) service groups · \(serviceProcCount) services")
            }
        }
        if parts.isEmpty {
            return "\(group.totalProcessCount) process\(group.totalProcessCount == 1 ? "" : "es")"
        }
        return parts.joined(separator: " · ")
    }

    private func level2AgentSubtitle(_ session: AgentSessionSummary) -> String {
        var parts: [String] = []
        if session.model.confidence != .unknown {
            parts.append(session.model.displayName)
        }
        if let proj = cleanSessionProject(session) {
            parts.append(proj)
        }
        let selfMem = MetricFormat.bytesCompact(session.selfMemoryBytes)
        if session.spawnedProcesses.isEmpty {
            parts.append("Self \(selfMem)")
        } else {
            let n = session.spawnedProcesses.count
            parts.append("Self \(selfMem) · \(n) spawned")
        }
        return parts.joined(separator: " · ")
    }

    private func serviceBucketSubtitle(_ bucket: HarnessServiceBucket) -> String {
        let n = bucket.processes.count
        var parts: [String] = ["\(n) service\(n == 1 ? "" : "s")"]
        let ports = bucket.allPorts
        if !ports.isEmpty {
            let portStr = ports.prefix(2).map { ":\($0.port)" }.joined(separator: ", ")
            parts.append(ports.count > 2 ? "\(portStr) +\(ports.count - 2)" : portStr)
        } else if n == 1, let first = bucket.processes.first {
            parts.append(store.presentation(for: first).title)
        }
        return parts.joined(separator: " · ")
    }

    private struct AgentDetailChild {
        let process: MonitoredProcess
        let label: String
        let isSelf: Bool
    }

    private func agentDetailChildren(for session: AgentSessionSummary) -> [AgentDetailChild] {
        var rows: [AgentDetailChild] = []
        if let selfProc = session.selfProcess {
            rows.append(AgentDetailChild(
                process: selfProc,
                label: "Agent self usage · PID \(String(selfProc.pid))",
                isSelf: true
            ))
        }
        for child in store.sortProcesses(session.spawnedProcesses) {
            let info = store.presentation(for: child)
            let prefix = child.role == .orphaned ? "Orphaned" : child.category.shortLabel
            rows.append(AgentDetailChild(
                process: child,
                label: "\(prefix) · \(info.subtitle)",
                isSelf: false
            ))
        }
        return rows
    }

    private func moveSelection(delta: Int) {
        let targets: [InspectorTarget]
        if store.selectedTab == .ports {
            targets = store.filteredPorts.map { .process($0.process.identity) }
        } else {
            targets = buildTableRows().compactMap { entry -> InspectorTarget? in
                switch entry {
                case .groupHeader(let g): return g.inspectorTarget
                case .process(let p): return .process(p.process.identity)
                case .idleFold: return nil
                }
            }
        }
        guard !targets.isEmpty else { return }
        if let current = store.inspectorTarget,
           let idx = targets.firstIndex(of: current) {
            let next = min(targets.count - 1, max(0, idx + delta))
            store.inspect(targets[next])
        } else {
            store.inspect(targets[delta >= 0 ? 0 : targets.count - 1])
        }
    }

    private func setSelectedGroupExpanded(_ expand: Bool) -> Bool {
        guard let target = store.inspectorTarget else { return false }
        let rows = buildTableRows()
        for row in rows {
            if case .groupHeader(let g) = row, g.inspectorTarget == target, g.hasChildren {
                if g.isExpanded != expand {
                    g.onToggle()
                }
                return true
            }
        }
        return false
    }
}

// MARK: - Isolated Split-Table Hover Observer (zero parent invalidation)

private struct SplitHoverObserver<Content: View>: View {
    let rowID: String
    let hoverState: SplitTableHoverState
    let scrollGate: ScrollHoverGate
    @ViewBuilder let content: (Bool, @escaping (Bool) -> Void) -> Content

    var body: some View {
        let isHovered = hoverState.hoveredRowID == rowID
        content(isHovered) { inside in
            if scrollGate.isScrolling {
                if hoverState.hoveredRowID != nil {
                    hoverState.hoveredRowID = nil
                }
                return
            }
            if inside {
                hoverState.hoveredRowID = rowID
                scrollGate.registerActiveHover {
                    hoverState.hoveredRowID = nil
                }
            } else if hoverState.hoveredRowID == rowID {
                hoverState.hoveredRowID = nil
                scrollGate.clearIfCurrent()
            }
        }
    }
}

// MARK: - Isolated Toolbar Overflow Menu (decoupled from snapshot ticks so hover never resets)

private struct ToolbarOverflowMenu: View {
    @Bindable var store: MonitorStore
    let size: CGFloat

    var body: some View {
        Menu {
            Button("Command Palette (⌘K)") {
                store.showCommandPalette = true
            }
            Button("Refresh Now") {
                Task { await store.refreshNow(forcePorts: true) }
            }
            Divider()
            if store.cachedFrozenCount > 0 {
                Button("Resume All Frozen (\(store.cachedFrozenCount))") {
                    store.resumeAllFrozen()
                }
            } else {
                Button("Quiet Mode — Freeze Heavy AI (⌘⇧F)") {
                    store.freezeHeavySpawned()
                }
            }
            Divider()
            Menu("Table Preset") {
                ForEach(TablePreset.allCases) { preset in
                    Toggle(
                        preset.rawValue,
                        isOn: Binding(
                            get: { store.tablePreset == preset },
                            set: { if $0 { store.tablePreset = preset } }
                        )
                    )
                }
            }
            Menu("Row Density") {
                ForEach(RowDensity.allCases) { density in
                    Toggle(
                        density.rawValue,
                        isOn: Binding(
                            get: { store.rowDensity == density },
                            set: { if $0 { store.rowDensity = density } }
                        )
                    )
                }
            }
            Toggle("Striped Rows", isOn: $store.showStripedRows)
            Toggle("Bottom Status Bar", isOn: $store.showBottomStatusBar)
            if store.tablePreset == .full {
                Menu("Columns") {
                    ForEach(OptionalColumn.allCases) { col in
                        Toggle(
                            col.rawValue,
                            isOn: Binding(
                                get: { store.isColumnVisible(col) },
                                set: { _ in store.toggleColumnVisibility(col) }
                            )
                        )
                    }
                    Divider()
                    Button("Show All Columns") {
                        store.hiddenColumns.removeAll()
                    }
                }
            }
            Divider()
            Button("Save 30m History Snapshot (⌘⇧S)") {
                store.saveHistoryToLibrary(useFullBuffer: true)
            }
            Menu("Export History…") {
                Button("JSON Recording (.json)…") {
                    store.exportHistoryToDisk(format: .json, useFullBuffer: true)
                }
                Button("Markdown Report (.md)…") {
                    store.exportHistoryToDisk(format: .markdown, useFullBuffer: true)
                }
                Button("CSV Timeline (.csv)…") {
                    store.exportHistoryToDisk(format: .csv, useFullBuffer: true)
                }
            }
            Button("Open Saved History… (⌘⇧O)") {
                store.openHistoryFileFromDisk()
            }
            Divider()
            Button("Copy Diagnostic Report (⌘⇧C)") {
                store.copyToClipboard(store.exportDiagnosticMarkdown(), label: "Copied diagnostic report")
            }
            Toggle("Demo Data", isOn: $store.showDemoData)
            Divider()
            SettingsLink {
                Text("Settings…")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: size, height: size)
        .glassEffect(.regular.interactive(), in: Circle())
        .fixedSize()
        .help("Options")
    }
}

// MARK: - Unified Titlebar NSWindow Configurator (measures exact traffic light geometry)

private struct TitlebarWindowConfigurator: NSViewRepresentable {
    @Binding var isFullScreen: Bool
    @Binding var titlebarCenterY: CGFloat
    @Binding var trafficLightTrailingX: CGFloat

    final class Coordinator: NSObject {
        var observers: [NSObjectProtocol] = []
        var clearedInitialFocus = false
        deinit {
            for obs in observers {
                NotificationCenter.default.removeObserver(obs)
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configure(window: view.window, coordinator: context.coordinator)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configure(window: nsView.window, coordinator: context.coordinator)
        }
    }

    @MainActor
    private func disableSegmentedFocusRings(in view: NSView) {
        if let seg = view as? NSSegmentedControl {
            seg.focusRingType = .none
        }
        for sub in view.subviews {
            disableSegmentedFocusRings(in: sub)
        }
    }

    @MainActor
    private func syncMetrics(window: NSWindow) {
        let fs = window.styleMask.contains(.fullScreen)
        if isFullScreen != fs {
            isFullScreen = fs
        }
        if let closeBtn = window.standardWindowButton(.closeButton),
           let zoomBtn = window.standardWindowButton(.zoomButton) {
            let closeInWindow = closeBtn.convert(closeBtn.bounds, to: nil)
            let zoomInWindow = zoomBtn.convert(zoomBtn.bounds, to: nil)
            let centerFromTop = window.frame.height - closeInWindow.midY
            if centerFromTop >= 12 && centerFromTop <= 48 && abs(titlebarCenterY - centerFromTop) > 0.25 {
                titlebarCenterY = centerFromTop
            }
            let trailing = zoomInWindow.maxX
            if trailing >= 50 && trailing <= 115 && abs(trafficLightTrailingX - trailing) > 0.25 {
                trafficLightTrailingX = trailing
            }
        }
    }

    @MainActor
    private func configure(window: NSWindow?, coordinator: Coordinator) {
        guard let window else { return }
        if window.toolbar == nil {
            let tb = NSToolbar(identifier: "WhatsUpUnifiedTitlebar")
            window.toolbar = tb
        }
        window.toolbarStyle = .unified
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)

        if let contentView = window.contentView {
            disableSegmentedFocusRings(in: contentView)
        }
        if !coordinator.clearedInitialFocus {
            coordinator.clearedInitialFocus = true
            DispatchQueue.main.async {
                if window.firstResponder is NSSegmentedControl {
                    window.makeFirstResponder(nil)
                }
                syncMetrics(window: window)
            }
        }

        syncMetrics(window: window)

        if coordinator.observers.isEmpty {
            let enter = NotificationCenter.default.addObserver(
                forName: NSWindow.didEnterFullScreenNotification,
                object: window,
                queue: .main
            ) { [weak window] _ in
                Task { @MainActor in
                    if let window { syncMetrics(window: window) }
                }
            }
            let exit = NotificationCenter.default.addObserver(
                forName: NSWindow.didExitFullScreenNotification,
                object: window,
                queue: .main
            ) { [weak window] _ in
                Task { @MainActor in
                    if let window { syncMetrics(window: window) }
                }
            }
            let resize = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification,
                object: window,
                queue: .main
            ) { [weak window] _ in
                Task { @MainActor in
                    if let window { syncMetrics(window: window) }
                }
            }
            coordinator.observers = [enter, exit, resize]
        }
    }
}
