import AppKit
import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import WhatsUpCore

public enum MenuBarDisplayMode: String, CaseIterable, Identifiable, Sendable {
    case iconAndBoth = "icon_both"
    case iconAndMemory = "icon_mem"
    case iconAndCPU = "icon_cpu"
    case miniGraph = "mini_graph"
    case iconOnly = "icon_only"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .iconAndBoth: "Icon + RAM & CPU"
        case .iconAndMemory: "Icon + RAM"
        case .iconAndCPU: "Icon + CPU"
        case .miniGraph: "Mini Graph"
        case .iconOnly: "Icon Only"
        }
    }
}

public enum MonitorTab: String, CaseIterable, Identifiable, Sendable {
    case agents = "Agents"
    case processes = "Processes"
    case projects = "Projects"
    case ports = "Ports"
    case models = "Models"
    case history = "History"

    public var id: String { rawValue }

    var pieMode: PieChartMode {
        switch self {
        case .processes, .ports: .processes
        case .agents, .projects, .history: .agents
        case .models: .models
        }
    }
}

public enum HistoryBreakdownMode: String, CaseIterable, Identifiable, Sendable {
    case owners = "Harnesses & Agents"
    case processes = "Processes"
    case summary = "Window Summary"

    public var id: String { rawValue }
}

public enum TablePreset: String, CaseIterable, Identifiable, Sendable {
    case focused = "Focused"
    case developer = "Developer"
    case full = "Full Telemetry"

    public var id: String { rawValue }
}

public enum RowDensity: String, CaseIterable, Identifiable, Sendable {
    case comfortable = "Comfortable"
    case compact = "Compact"

    public var id: String { rawValue }

    public var rowHeight: CGFloat {
        switch self {
        case .comfortable: 46
        case .compact: 34
        }
    }

    public var groupRowHeight: CGFloat {
        switch self {
        case .comfortable: 48
        case .compact: 38
        }
    }
}

public enum TelemetryWindow: String, CaseIterable, Identifiable, Sendable {
    case oneMin = "1m"
    case fiveMin = "5m"
    case fifteenMin = "15m"
    case thirtyMin = "30m"

    public var id: String { rawValue }

    public var seconds: TimeInterval {
        switch self {
        case .oneMin: 60
        case .fiveMin: 300
        case .fifteenMin: 900
        case .thirtyMin: 1800
        }
    }
}

public enum InspectorTarget: Hashable, Sendable {
    case process(ProcessIdentity)
    case harnessBranch(String)
    case harnessGroup(String)
    case serviceBucket(String)
    case agentSession(String)
    case project(String)
    case model(String)
}

public enum ActivityEventKind: String, Sendable {
    case spawned = "Spawned"
    case boundPort = "Port"
    case orphaned = "Orphan"
    case exited = "Exited"
    case frozen = "Frozen"
    case resumed = "Resumed"
    case runawayCPU = "Alert"
}

public struct ActivityEvent: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let kind: ActivityEventKind
    public let title: String
    public let detail: String
    public let processIdentity: ProcessIdentity?
    public let historyJumpTimestamp: Date?
    public let culpritProcessName: String?
    public let culpritProcessPID: Int32?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        kind: ActivityEventKind,
        title: String,
        detail: String,
        processIdentity: ProcessIdentity? = nil,
        historyJumpTimestamp: Date? = nil,
        culpritProcessName: String? = nil,
        culpritProcessPID: Int32? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.kind = kind
        self.title = title
        self.detail = detail
        self.processIdentity = processIdentity
        self.historyJumpTimestamp = historyJumpTimestamp
        self.culpritProcessName = culpritProcessName
        self.culpritProcessPID = culpritProcessPID
    }
}

public struct StatusToastAction: Sendable {
    public let label: String
    public let perform: @MainActor @Sendable () -> Void

    public init(label: String, perform: @escaping @MainActor @Sendable () -> Void) {
        self.label = label
        self.perform = perform
    }
}

public struct ProjectGroup: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let workingDirectory: String
    public let agentNames: [String]
    public let processes: [MonitoredProcess]
    public let totalCPUPercent: Double
    public let totalMemoryBytes: UInt64
    public let selfMemoryBytes: UInt64
    public let spawnedMemoryBytes: UInt64
    public let totalDiskBytesPerSec: Double
    public let ports: [ListeningPort]
    public let hasOrphans: Bool
}

public enum PopoverTab: String, CaseIterable, Identifiable, Sendable {
    case services = "Services"
    case agents = "Agents"

    public var id: String { rawValue }
}

public enum ProcessSortOrder: String, CaseIterable, Identifiable, Sendable {
    case cpu = "CPU"
    case memory = "RAM"

    public var id: String { rawValue }
}

public enum SortColumn: String, CaseIterable, Identifiable, Sendable {
    case name = "Process"
    case agent = "Owner"
    case cpu = "CPU"
    case memory = "RAM"
    case harness = "Harness"
    case model = "Model"
    case port = "Port"
    case project = "Project"
    case uptime = "Uptime"
    case diskIO = "Disk I/O"
    case pid = "PID"
    case threads = "Threads"
    case status = "Status"

    public var id: String { rawValue }

    /// Natural first-click direction: numeric metrics descend, labels ascend.
    public var defaultAscending: Bool {
        switch self {
        case .name, .agent, .harness, .port, .model, .project, .pid, .status:
            true
        case .cpu, .memory, .uptime, .diskIO, .threads:
            false
        }
    }

    public var isNumericRightAligned: Bool {
        switch self {
        case .cpu, .memory, .uptime, .diskIO, .pid, .threads:
            true
        case .name, .agent, .harness, .port, .model, .project, .status:
            false
        }
    }
}

public enum OptionalColumn: String, CaseIterable, Identifiable, Sendable {
    case agent = "Owner"
    case harness = "Harness"
    case model = "Model"
    case port = "Port"
    case project = "Project"
    case uptime = "Uptime"
    case diskIO = "Disk I/O"
    case pid = "PID"
    case threads = "Threads"
    case status = "Status"

    public var id: String { rawValue }
}

public enum PieChartMode: String, CaseIterable, Identifiable, Sendable {
    case processes = "Processes"
    case agents = "Agents"
    case models = "Models"

    public var id: String { rawValue }
}

public struct CPUPieSlice: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let value: Double        // Percentage points of total system capacity (0...100)
    public let colorIndex: Int
    public let isOther: Bool
    public let isIdle: Bool
    public let formattedValue: String?
    public let customColor: Color?

    public init(
        id: String,
        label: String,
        value: Double,
        colorIndex: Int,
        isOther: Bool,
        isIdle: Bool,
        formattedValue: String? = nil,
        customColor: Color? = nil
    ) {
        self.id = id
        self.label = label
        self.value = value
        self.colorIndex = colorIndex
        self.isOther = isOther
        self.isIdle = isIdle
        self.formattedValue = formattedValue
        self.customColor = customColor
    }

    public var color: Color {
        if let customColor { return customColor }
        if isIdle { return Palette.idle }
        if isOther { return Palette.system }
        return Palette.chartColor(at: colorIndex)
    }
}

public struct ProcessHistoryPoint: Identifiable, Sendable, Equatable {
    public let id: Int
    public let timestamp: Date
    public let cpuPercent: Double   // Normalized 0...100 across all cores
    public let memoryBytes: UInt64
}

/// Groups all listening ports owned by a single AI process so chips show `:49194 +1`.
public struct GroupedPortEntry: Identifiable, Hashable, Sendable {
    public var id: ProcessIdentity { process.identity }
    public let process: MonitoredProcess
    public let primaryPort: ListeningPort
    public let allPorts: [ListeningPort]

    public var extraPortCount: Int { max(0, allPorts.count - 1) }

    public var badgeText: String {
        extraPortCount > 0 ? ":\(String(primaryPort.port)) +\(extraPortCount)" : ":\(String(primaryPort.port))"
    }
}

/// Intent-first display label for a monitored process (e.g. `next :3000 · checkout-web`).
public struct ProcessPresentation: Sendable, Equatable {
    public let title: String
    public let subtitle: String
    public let causeTitle: String
    public let causeSubtitle: String?
    public let harnessLabel: String?
    public let portBadge: String?
    public let projectLabel: String?
    public let modelLabel: String?
    public let isOrphaned: Bool
}

/// Level-2 categorized non-agent service bucket inside a Harness in the default 3-level tree view.
public struct HarnessServiceBucket: Identifiable, Hashable, Sendable {
    public let id: String
    public let harnessID: String
    public let harnessName: String
    public let kind: HarnessServiceBucketKind
    public let processes: [MonitoredProcess]

    public var totalCPUPercent: Double {
        processes.reduce(0) { $0 + $1.cpuPercent }
    }

    public var totalMemoryBytes: UInt64 {
        processes.reduce(0) { $0 + $1.memoryBytes }
    }

    public var totalDiskBytesPerSec: Double {
        processes.reduce(0) { $0 + $1.diskTotalBytesPerSec }
    }

    public var allPorts: [ListeningPort] {
        var seen = Set<ListeningPort>()
        var out: [ListeningPort] = []
        for p in processes {
            for port in p.listeningPorts where seen.insert(port).inserted {
                out.append(port)
            }
        }
        return out.sorted { $0.port < $1.port }
    }

    public var hasOrphans: Bool {
        processes.contains { $0.role == .orphaned }
    }
}

/// Level-1 Harness / Host node in the unified 3-level hierarchy:
/// Level 1 = Harness (or Host/Local LLM/Unattributed),
/// Level 2 = Agents + categorized non-agent service buckets (Core Runtime, MCP & Language Servers, Dev Servers, Build & Test, UI & Helpers, Orphaned, Other Services),
/// Level 3 = Each Agent's Self process + Spawned services, or each Service Bucket's processes.
public struct HarnessTreeGroup: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let badgeText: String
    public let agentKind: AgentKind?
    public let hostAppName: String?
    public let fallbackCategory: ProcessCategory
    public let primarySession: AgentSessionSummary?
    public let agents: [AgentSessionSummary]
    public let serviceBuckets: [HarnessServiceBucket]
    public let isOrphanGroup: Bool
    public let isWorkspaceHarness: Bool

    public var totalCPUPercent: Double {
        let aCPU = agents.reduce(0.0) { $0 + $1.totalCPUPercent }
        let bCPU = serviceBuckets.reduce(0.0) { $0 + $1.totalCPUPercent }
        return aCPU + bCPU
    }

    public var selfMemoryBytes: UInt64 {
        let aSelf = agents.reduce(UInt64(0)) { $0 + $1.selfMemoryBytes }
        let coreMem = serviceBuckets
            .filter { $0.kind == .coreRuntime }
            .reduce(UInt64(0)) { $0 + $1.totalMemoryBytes }
        return aSelf + coreMem
    }

    public var spawnedMemoryBytes: UInt64 {
        let aSpawned = agents.reduce(UInt64(0)) { $0 + $1.spawnedMemoryBytes }
        let otherMem = serviceBuckets
            .filter { $0.kind != .coreRuntime }
            .reduce(UInt64(0)) { $0 + $1.totalMemoryBytes }
        return aSpawned + otherMem
    }

    public var totalMemoryBytes: UInt64 { selfMemoryBytes + spawnedMemoryBytes }

    public var totalDiskBytesPerSec: Double {
        let aDisk = agents.reduce(0.0) { $0 + $1.totalDiskReadPerSec + $1.totalDiskWritePerSec }
        let bDisk = serviceBuckets.reduce(0.0) { $0 + $1.totalDiskBytesPerSec }
        return aDisk + bDisk
    }

    public var allProcesses: [MonitoredProcess] {
        var out: [MonitoredProcess] = []
        for s in agents {
            if let sp = s.selfProcess { out.append(sp) }
            out.append(contentsOf: s.spawnedProcesses)
        }
        for b in serviceBuckets {
            out.append(contentsOf: b.processes)
        }
        return out
    }

    public var totalProcessCount: Int { allProcesses.count }

    public var allPorts: [ListeningPort] {
        var seen = Set<ListeningPort>()
        var out: [ListeningPort] = []
        for p in allProcesses {
            for port in p.listeningPorts where seen.insert(port).inserted {
                out.append(port)
            }
        }
        return out.sorted { $0.port < $1.port }
    }

    public var distinctModels: [String] {
        var out: [String] = []
        if let p = primarySession, p.model.confidence != .unknown {
            out.append(p.model.displayName)
        }
        for s in agents where s.model.confidence != .unknown {
            let name = s.model.displayName
            if !out.contains(name) { out.append(name) }
        }
        return out
    }

    public var workingDirectory: String {
        if let p = primarySession, !p.workingDirectory.isEmpty, p.workingDirectory != "/" {
            return p.workingDirectory
        }
        if let firstAgentDir = agents.first(where: { !$0.workingDirectory.isEmpty && $0.workingDirectory != "/" })?.workingDirectory {
            return firstAgentDir
        }
        return allProcesses.first(where: { !$0.workingDirectory.isEmpty && $0.workingDirectory != "/" })?.workingDirectory ?? ""
    }

    public var startDate: Date? {
        primarySession?.startDate ?? agents.compactMap(\.startDate).min() ?? allProcesses.compactMap(\.startDate).min()
    }

    public var hasChildren: Bool {
        !agents.isEmpty || !serviceBuckets.isEmpty
    }
}

/// Top-level Agents-view branch: either a workspace harness (e.g. Herdr, T3 Code, Cursor, Antigravity)
/// containing nested agent sessions, or a standalone agent session. Zero double-counting across rolled-up metrics.
public struct HarnessTreeBranch: Identifiable, Hashable, Sendable {
    public var id: String { primarySession.id }
    public let primarySession: AgentSessionSummary
    public let nestedAgentSessions: [AgentSessionSummary]

    public var isHarnessContainer: Bool { !nestedAgentSessions.isEmpty }
    public var allSessions: [AgentSessionSummary] { [primarySession] + nestedAgentSessions }

    public var totalCPUPercent: Double {
        primarySession.totalCPUPercent + nestedAgentSessions.reduce(0) { $0 + $1.totalCPUPercent }
    }

    public var selfMemoryBytes: UInt64 {
        primarySession.selfMemoryBytes + nestedAgentSessions.reduce(0) { $0 + $1.selfMemoryBytes }
    }

    public var spawnedMemoryBytes: UInt64 {
        primarySession.spawnedMemoryBytes + nestedAgentSessions.reduce(0) { $0 + $1.spawnedMemoryBytes }
    }

    public var totalMemoryBytes: UInt64 { selfMemoryBytes + spawnedMemoryBytes }

    public var totalDiskBytesPerSec: Double {
        primarySession.totalDiskReadPerSec + primarySession.totalDiskWritePerSec +
            nestedAgentSessions.reduce(0) { $0 + $1.totalDiskReadPerSec + $1.totalDiskWritePerSec }
    }

    public var totalSpawnedCount: Int {
        allSessions.reduce(0) { $0 + $1.spawnedProcesses.count }
    }

    public var totalProcessCount: Int {
        allSessions.reduce(0) { $0 + ($1.selfProcess == nil ? 0 : 1) + $1.spawnedProcesses.count }
    }

    public var allPorts: [ListeningPort] {
        var seen = Set<ListeningPort>()
        var out: [ListeningPort] = []
        for s in allSessions {
            for p in s.allPorts where seen.insert(p).inserted {
                out.append(p)
            }
        }
        return out.sorted { $0.port < $1.port }
    }

    public var hasOrphans: Bool {
        allSessions.contains { $0.isOrphanGroup }
    }

    public var distinctModels: [String] {
        var out: [String] = []
        for s in allSessions where s.model.confidence != .unknown {
            let name = s.model.displayName
            if !out.contains(name) { out.append(name) }
        }
        return out
    }
}

/// Live model rollup built directly from `snapshot.aiProcesses` so totals always reconcile.
public struct ModelGroup: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let isIdentified: Bool
    public let agentNames: [String]
    public let processes: [MonitoredProcess]
    public let totalCPUPercent: Double
    public let totalMemoryBytes: UInt64
    public let selfMemoryBytes: UInt64
    public let spawnedMemoryBytes: UInt64
    public let totalDiskBytesPerSec: Double
    public let hasOrphans: Bool
}

/// Background sampling worker isolating `libproc`/`sysctl` calls off the main actor.
actor SamplingEngine {
    private let processSampler = ProcessSampler()
    private let systemSampler = SystemMetricsSampler()
    private let snapshotBuilder = SnapshotBuilder()

    func capture(readSessionLogs: Bool, includePorts: Bool) -> MonitorSnapshot {
        let system = systemSampler.sample()
        let raw = processSampler.sampleAllProcesses(includePorts: includePorts)
        return snapshotBuilder.build(
            rawProcesses: raw,
            systemMetrics: system,
            timestamp: Date(),
            readSessionLogs: readSessionLogs
        )
    }

    func captureSystemOnly() -> SystemMetricsSnapshot {
        systemSampler.sample()
    }
}

@MainActor
@Observable
public final class MonitorStore {
    // Live data
    public private(set) var snapshot: MonitorSnapshot = .empty
    public private(set) var history: [HistoryPoint] = []
    public private(set) var savedHistorySummaries: [SavedHistorySummary] = []
    public var loadedHistoryArchive: SavedHistoryArchive? = nil
    public var historySelectedTimestamp: Date? = nil
    public var historySelectedOwnerID: String? = nil
    public var historySelectedProcessID: String? = nil
    public var historyBreakdownMode: HistoryBreakdownMode = .owners
    public var historySortByMemory: Bool = false
    public private(set) var lastError: String?
    public private(set) var statusMessage: String?
    public private(set) var statusAction: StatusToastAction?
    public private(set) var recentRunawayAlerts: [RunawayCPUAlert] = []
    public private(set) var activeRunawayAlert: RunawayCPUAlert?

    // Termination escalation & freeze states (`SIGTERM` -> wait 2s -> `Force Quit`; `SIGSTOP`/`SIGCONT`)
    public private(set) var stoppingIdentities: Set<ProcessIdentity> = []
    public private(set) var forceKillReadyIdentities: Set<ProcessIdentity> = []
    public private(set) var simulatedFrozenIdentities: Set<ProcessIdentity> = [] {
        didSet {
            let newFrozen = snapshot.aiProcesses.filter { $0.isSuspended || simulatedFrozenIdentities.contains($0.identity) }.count
            if cachedFrozenCount != newFrozen {
                cachedFrozenCount = newFrozen
            }
        }
    }
    public private(set) var recentEvents: [ActivityEvent] = []
    private var previousLiveAIByID: [ProcessIdentity: MonitoredProcess] = [:]
    private var processPeakCPUCache: [ProcessIdentity: Double] = [:]

    // Navigation, selection & workspace preferences
    public var selectedTab: MonitorTab = .agents
    public var popoverTab: PopoverTab = .services
    public var popoverCollapsedAgentIDs: Set<String> = []
    public var popoverExpandedSubgroupIDs: Set<String> = []
    public var popoverExpandedAllChildAgentIDs: Set<String> = []
    public var popoverUnknownExpanded: Bool = false
    public var windowCollapsedGroupIDs: Set<String> = []
    public var windowExpandedSubgroupIDs: Set<String> = []
    public var windowUnknownExpanded: Bool = false
    public var windowShowIdleProcesses: Bool = false
    public var selectedCategoryFilter: ProcessCategory? = nil {
        didSet {
            if selectedCategoryFilter != oldValue {
                invalidateDerivedCache()
            }
        }
    }
    public var telemetryWindow: TelemetryWindow = .oneMin
    public var showCommandPalette: Bool = false
    public var showSidebar: Bool = true
    public var sidebarWidth: CGFloat = 368 {
        didSet { UserDefaults.standard.set(Double(sidebarWidth), forKey: Keys.sidebarWidth) }
    }
    public var tablePreset: TablePreset = .focused {
        didSet { UserDefaults.standard.set(tablePreset.rawValue, forKey: Keys.tablePreset) }
    }
    public var rowDensity: RowDensity = .comfortable {
        didSet { UserDefaults.standard.set(rowDensity.rawValue, forKey: Keys.rowDensity) }
    }
    public var showStripedRows: Bool = true {
        didSet { UserDefaults.standard.set(showStripedRows, forKey: Keys.showStripedRows) }
    }
    public var showBottomStatusBar: Bool = true {
        didSet { UserDefaults.standard.set(showBottomStatusBar, forKey: Keys.showBottomStatusBar) }
    }

    // Multi-select & Inspector drill-down stack
    public var selectedProcessIDs: Set<ProcessIdentity> = []
    public var inspectorTarget: InspectorTarget? = nil {
        didSet {
            if case .process(let id) = inspectorTarget {
                if selectedProcessID != id { selectedProcessID = id }
            } else if selectedProcessID != nil {
                selectedProcessID = nil
            }
        }
    }
    public private(set) var inspectorBackStack: [InspectorTarget] = []
    public private(set) var inspectorTransitionForward: Bool = true

    /// Synced with `sortColumn`/`sortAscending` for popover compatibility (`CPU` / `RAM`).
    public var sortOrder: ProcessSortOrder = .cpu {
        didSet {
            guard !isSyncingSort else { return }
            isSyncingSort = true
            switch sortOrder {
            case .cpu:
                sortColumn = .cpu
                sortAscending = false
            case .memory:
                sortColumn = .memory
                sortAscending = false
            }
            isSyncingSort = false
            invalidateDerivedCache()
        }
    }

    public var sortColumn: SortColumn = .cpu {
        didSet {
            guard !isSyncingSort else { return }
            isSyncingSort = true
            if sortColumn == .cpu {
                sortOrder = .cpu
            } else if sortColumn == .memory {
                sortOrder = .memory
            }
            isSyncingSort = false
            invalidateDerivedCache()
        }
    }

    public var sortAscending: Bool = false {
        didSet {
            if sortAscending != oldValue {
                invalidateDerivedCache()
            }
        }
    }

    public var hiddenColumns: Set<OptionalColumn> = [] {
        didSet {
            let raw = hiddenColumns.map(\.rawValue).sorted()
            UserDefaults.standard.set(raw, forKey: Keys.hiddenColumns)
        }
    }

    public var selectedProcessID: ProcessIdentity? {
        didSet {
            if let id = selectedProcessID {
                if inspectorTarget != .process(id) {
                    inspectorTarget = .process(id)
                }
            } else if case .process = inspectorTarget {
                inspectorTarget = nil
            }
        }
    }
    public var hoveredSliceID: String?
    public var hoveredProcessID: ProcessIdentity?
    public var hoveredGroupID: String?
    public var searchQuery: String = "" {
        didSet {
            if searchQuery != oldValue {
                invalidateDerivedCache()
            }
        }
    }
    public var isMonitorWindowVisible: Bool = false
    public var isPopoverVisible: Bool = false

    public var hasVisibleSurface: Bool {
        isMonitorWindowVisible || isPopoverVisible
    }

    // Preferences & Watchdogs
    public var showWindowOnLaunch: Bool = true {
        didSet { UserDefaults.standard.set(showWindowOnLaunch, forKey: Keys.showWindowOnLaunch) }
    }
    public var pollingInterval: Double {
        didSet { UserDefaults.standard.set(pollingInterval, forKey: Keys.pollingInterval) }
    }
    public var menuBarMode: MenuBarDisplayMode {
        didSet { UserDefaults.standard.set(menuBarMode.rawValue, forKey: Keys.menuBarMode) }
    }
    public var menuBarAlertDot: Bool = true {
        didSet { UserDefaults.standard.set(menuBarAlertDot, forKey: Keys.menuBarAlertDot) }
    }
    public var isPaused: Bool = false
    public var readSessionLogs: Bool {
        didSet { UserDefaults.standard.set(readSessionLogs, forKey: Keys.readSessionLogs) }
    }
    public var watchdogOrphanAlertEnabled: Bool = false {
        didSet { UserDefaults.standard.set(watchdogOrphanAlertEnabled, forKey: Keys.watchdogOrphanAlert) }
    }
    public var watchdogOrphanDelayMinutes: Int = 5 {
        didSet { UserDefaults.standard.set(watchdogOrphanDelayMinutes, forKey: Keys.watchdogOrphanDelay) }
    }
    public var watchdogRunawayCPUEnabled: Bool = true {
        didSet { UserDefaults.standard.set(watchdogRunawayCPUEnabled, forKey: Keys.watchdogRunawayCPU) }
    }
    public var watchdogRunawayCPUThreshold: Double = 60 {
        didSet { UserDefaults.standard.set(watchdogRunawayCPUThreshold, forKey: Keys.watchdogRunawayThreshold) }
    }
    public var watchdogRunawaySustainMinutes: Int = 5 {
        didSet { UserDefaults.standard.set(watchdogRunawaySustainMinutes, forKey: Keys.watchdogRunawaySustainMinutes) }
    }
    public var watchdogRunawaySoundEnabled: Bool = false {
        didSet { UserDefaults.standard.set(watchdogRunawaySoundEnabled, forKey: Keys.watchdogRunawaySound) }
    }
    public var watchdogAutoCleanOrphans: Bool = false {
        didSet { UserDefaults.standard.set(watchdogAutoCleanOrphans, forKey: Keys.watchdogAutoClean) }
    }
    public var showDemoData: Bool = false {
        didSet {
            if showDemoData != oldValue {
                history.removeAll()
                processHistory.removeAll()
                recentEvents.removeAll()
                recentRunawayAlerts.removeAll()
                activeRunawayAlert = nil
                previousLiveAIByID.removeAll()
                simulatedFrozenIdentities.removeAll()
                selectedProcessIDs.removeAll()
                inspectorTarget = nil
                inspectorBackStack.removeAll()
                historySelectedTimestamp = nil
                historySelectedOwnerID = nil
                historySelectedProcessID = nil
                watchdogEngine.reset()
                Task { await self.refreshNow(forcePorts: true) }
            }
        }
    }

    private let engine = SamplingEngine()
    private let watchdogEngine = WatchdogEngine()
    private let historyStorage = HistoryLibraryStorage()
    private var pollingTask: Task<Void, Never>?
    private var demoTick: Int = 0
    private var pollTick: Int = 0
    private var processHistorySeq: Int = 0
    private var snapshotGeneration: Int = 0
    private var isSyncingSort: Bool = false
    @ObservationIgnored private var isRefreshing: Bool = false
    @ObservationIgnored private var pendingRefreshForcePorts: Bool? = nil
    private var messageClearTask: Task<Void, Never>?
    private var escalationTasks: [ProcessIdentity: Task<Void, Never>] = [:]
    private var processHistory: [ProcessIdentity: [ProcessHistoryPoint]] = [:]
    private let maxProcessHistoryPoints = 600
    @ObservationIgnored private var lastRollingCheckpointAt: Date = .distantPast
    @ObservationIgnored private var pendingNotificationRoute: WatchdogNotificationRoute? = nil

    private struct DerivedCacheKey: Equatable {
        let generation: Int
        let sortColumn: SortColumn
        let sortAscending: Bool
        let query: String
        let category: ProcessCategory?
    }

    private struct DerivedCache {
        let key: DerivedCacheKey
        let namesByPID: [Int32: String]
        let processesByPID: [Int32: MonitoredProcess]
        let descendantsByPID: [Int32: [MonitoredProcess]]
        let presentationsByID: [ProcessIdentity: ProcessPresentation]
        let filteredAIProcesses: [MonitoredProcess]
        let knownAgentSessions: [AgentSessionSummary]
        let harnessTreeBranches: [HarnessTreeBranch]
        let harnessTreeGroups: [HarnessTreeGroup]
        let unfilteredHarnessTreeGroups: [HarnessTreeGroup]
        let serviceBucketsByID: [String: HarnessServiceBucket]
        let unknownAIProcesses: [MonitoredProcess]
        let projectGroups: [ProjectGroup]
        let modelGroups: [ModelGroup]
        let filteredPorts: [PortEntry]
        let groupedPorts: [GroupedPortEntry]
        let unfilteredGroupedPorts: [GroupedPortEntry]
        let categoryCounts: [(category: ProcessCategory, count: Int)]
    }

    @ObservationIgnored private var derivedCache: DerivedCache?
    @ObservationIgnored private var activeMenuTrackingDepth: Int = 0
    @ObservationIgnored private var menuObservers: [NSObjectProtocol] = []
    public private(set) var cachedFrozenCount: Int = 0

    private enum Keys {
        static let showWindowOnLaunch = "whatsup.showWindowOnLaunch"
        static let pollingInterval = "whatsup.pollingInterval"
        static let menuBarMode = "whatsup.menuBarMode"
        static let menuBarAlertDot = "whatsup.menuBarAlertDot"
        static let readSessionLogs = "whatsup.readSessionLogs"
        static let hiddenColumns = "whatsup.hiddenColumns"
        static let tablePreset = "whatsup.tablePreset"
        static let rowDensity = "whatsup.rowDensity"
        static let showStripedRows = "whatsup.showStripedRows"
        static let showBottomStatusBar = "whatsup.showBottomStatusBar"
        static let sidebarWidth = "whatsup.sidebarWidth"
        static let watchdogOrphanAlert = "whatsup.watchdogOrphanAlert"
        static let watchdogOrphanDelay = "whatsup.watchdogOrphanDelay"
        static let watchdogRunawayCPU = "whatsup.watchdogRunawayCPU"
        static let watchdogRunawayThreshold = "whatsup.watchdogRunawayThreshold"
        static let watchdogRunawaySustainMinutes = "whatsup.watchdogRunawaySustainMinutes"
        static let watchdogRunawaySound = "whatsup.watchdogRunawaySound"
        static let watchdogAutoClean = "whatsup.watchdogAutoClean"
    }

    public init() {
        if UserDefaults.standard.object(forKey: Keys.showWindowOnLaunch) != nil {
            self.showWindowOnLaunch = UserDefaults.standard.bool(forKey: Keys.showWindowOnLaunch)
        }

        let savedInterval = UserDefaults.standard.double(forKey: Keys.pollingInterval)
        self.pollingInterval = savedInterval > 0 ? savedInterval : 1.5

        if let rawMode = UserDefaults.standard.string(forKey: Keys.menuBarMode),
           let mode = MenuBarDisplayMode(rawValue: rawMode) {
            self.menuBarMode = mode
        } else {
            self.menuBarMode = .iconAndBoth
        }

        if UserDefaults.standard.object(forKey: Keys.menuBarAlertDot) != nil {
            self.menuBarAlertDot = UserDefaults.standard.bool(forKey: Keys.menuBarAlertDot)
        }

        if UserDefaults.standard.object(forKey: Keys.readSessionLogs) != nil {
            self.readSessionLogs = UserDefaults.standard.bool(forKey: Keys.readSessionLogs)
        } else {
            self.readSessionLogs = true
        }

        if let rawHidden = UserDefaults.standard.stringArray(forKey: Keys.hiddenColumns) {
            self.hiddenColumns = Set(rawHidden.compactMap { raw in
                if raw == "Agent" { return .agent }
                return OptionalColumn(rawValue: raw)
            })
        }

        if let rawPreset = UserDefaults.standard.string(forKey: Keys.tablePreset),
           let preset = TablePreset(rawValue: rawPreset) {
            self.tablePreset = preset
        }

        if let rawDensity = UserDefaults.standard.string(forKey: Keys.rowDensity),
           let density = RowDensity(rawValue: rawDensity) {
            self.rowDensity = density
        }

        if UserDefaults.standard.object(forKey: Keys.showStripedRows) != nil {
            self.showStripedRows = UserDefaults.standard.bool(forKey: Keys.showStripedRows)
        }

        if UserDefaults.standard.object(forKey: Keys.showBottomStatusBar) != nil {
            self.showBottomStatusBar = UserDefaults.standard.bool(forKey: Keys.showBottomStatusBar)
        }

        let savedWidth = UserDefaults.standard.double(forKey: Keys.sidebarWidth)
        if savedWidth >= 290 && savedWidth <= 460 {
            self.sidebarWidth = min(450, max(328, CGFloat(savedWidth)))
        }

        self.watchdogOrphanAlertEnabled = UserDefaults.standard.bool(forKey: Keys.watchdogOrphanAlert)
        let savedDelay = UserDefaults.standard.integer(forKey: Keys.watchdogOrphanDelay)
        if savedDelay > 0 { self.watchdogOrphanDelayMinutes = savedDelay }
        if UserDefaults.standard.object(forKey: Keys.watchdogRunawayCPU) != nil {
            self.watchdogRunawayCPUEnabled = UserDefaults.standard.bool(forKey: Keys.watchdogRunawayCPU)
        } else {
            self.watchdogRunawayCPUEnabled = true
        }
        let savedThresh = UserDefaults.standard.double(forKey: Keys.watchdogRunawayThreshold)
        if savedThresh > 0 { self.watchdogRunawayCPUThreshold = savedThresh }
        let savedSustain = UserDefaults.standard.integer(forKey: Keys.watchdogRunawaySustainMinutes)
        if savedSustain > 0 { self.watchdogRunawaySustainMinutes = savedSustain }
        self.watchdogRunawaySoundEnabled = UserDefaults.standard.bool(forKey: Keys.watchdogRunawaySound)
        self.watchdogAutoCleanOrphans = UserDefaults.standard.bool(forKey: Keys.watchdogAutoClean)

        observeMenuTracking()
        observeAppTermination()
        restorePersistedHistoryAndLibrary()
        startPolling()
    }

    private func observeAppTermination() {
        let termObs = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.checkpointRollingHistoryNow()
            }
        }
        menuObservers.append(termObs)
    }

    private func restorePersistedHistoryAndLibrary() {
        Task { [weak self] in
            guard let self else { return }
            let restored = await self.historyStorage.loadRollingHistory(
                maxAgeSeconds: HistoryRetention.maxRetentionSeconds
            )
            let saved = await self.historyStorage.listSavedArchives()
            self.savedHistorySummaries = saved
            if !self.showDemoData, !restored.isEmpty {
                var merged = restored + self.history
                merged.sort { $0.timestamp < $1.timestamp }
                // Deduplicate identical timestamps
                var deduped: [HistoryPoint] = []
                deduped.reserveCapacity(merged.count)
                for pt in merged {
                    if let last = deduped.last, abs(pt.timestamp.timeIntervalSince(last.timestamp)) < 0.25 {
                        continue
                    }
                    deduped.append(pt)
                }
                HistoryRetention.pruneAndCompact(&deduped)
                self.history = deduped
            }
            if !self.history.isEmpty, let pending = self.pendingNotificationRoute {
                self.pendingNotificationRoute = nil
                self.handleNotificationRoute(pending)
            }
        }
    }

    public func checkpointRollingHistoryNow() {
        guard !showDemoData, !history.isEmpty else { return }
        let pointsCopy = history
        lastRollingCheckpointAt = Date()
        Task.detached(priority: .utility) { [storage = self.historyStorage] in
            try? await storage.saveRollingHistory(pointsCopy)
        }
    }

    private func observeMenuTracking() {
        let beginObs = NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.activeMenuTrackingDepth += 1
            }
        }
        let endObs = NotificationCenter.default.addObserver(
            forName: NSMenu.didEndTrackingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.activeMenuTrackingDepth = max(0, self.activeMenuTrackingDepth - 1)
            }
        }
        menuObservers = [beginObs, endObs]
    }

    public func toggleSort(_ column: SortColumn) {
        if sortColumn == column {
            sortAscending.toggle()
        } else {
            sortColumn = column
            sortAscending = column.defaultAscending
        }
    }

    public func isColumnVisible(_ column: OptionalColumn) -> Bool {
        !hiddenColumns.contains(column)
    }

    public func toggleColumnVisibility(_ column: OptionalColumn) {
        if hiddenColumns.contains(column) {
            hiddenColumns.remove(column)
        } else {
            hiddenColumns.insert(column)
        }
    }

    public func startPolling() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            await self?.refreshNow(forcePorts: true)
            try? await Task.sleep(for: .milliseconds(350))
            await self?.refreshNow(forcePorts: true)

            while !Task.isCancelled {
                let visible = self?.hasVisibleSurface ?? false
                let baseInterval = self?.pollingInterval ?? 1.5
                let sleepDuration = visible ? max(0.5, baseInterval) : max(3.0, baseInterval)
                try? await Task.sleep(for: .seconds(sleepDuration))
                if Task.isCancelled { break }
                if self?.isPaused == false && (self?.activeMenuTrackingDepth ?? 0) == 0 {
                    await self?.refreshNow()
                }
            }
        }
    }

    public func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    public func refreshNow(forcePorts: Bool = false) async {
        if !forcePorts && activeMenuTrackingDepth > 0 { return }
        if isRefreshing {
            pendingRefreshForcePorts = (pendingRefreshForcePorts ?? false) || forcePorts
            return
        }
        isRefreshing = true
        defer {
            isRefreshing = false
            if let queuedForce = pendingRefreshForcePorts {
                pendingRefreshForcePorts = nil
                Task { [weak self] in
                    await self?.refreshNow(forcePorts: queuedForce)
                }
            }
        }

        pollTick &+= 1
        let includePorts = forcePorts || hasVisibleSurface || pollTick <= 2 || pollTick % 4 == 0
        let requestedDemo = showDemoData

        let newSnapshot: MonitorSnapshot
        if requestedDemo {
            demoTick += 1
            let sys = await engine.captureSystemOnly()
            newSnapshot = DemoSnapshotGenerator.makeSnapshot(tick: demoTick, baseSystem: sys)
            guard showDemoData == requestedDemo else { return }
            if history.isEmpty {
                seedDemoHistory(baseSystem: sys)
            }
        } else {
            newSnapshot = await engine.capture(readSessionLogs: readSessionLogs, includePorts: includePorts)
            guard showDemoData == requestedDemo else { return }
        }
        if !forcePorts && activeMenuTrackingDepth > 0 { return }
        snapshot = newSnapshot
        snapshotGeneration &+= 1
        invalidateDerivedCache()
        let newFrozen = newSnapshot.aiProcesses.filter { $0.isSuspended || simulatedFrozenIdentities.contains($0.identity) }.count
        if cachedFrozenCount != newFrozen {
            cachedFrozenCount = newFrozen
        }
        appendHistoryPoint(from: newSnapshot)
        appendProcessHistory(from: newSnapshot)
        recordActivityEvents(from: newSnapshot)
        reconcileTerminatingStates(with: newSnapshot)
        evaluateWatchdogs(with: newSnapshot)
    }

    // MARK: - Proactive Watchdogs & Local Notifications

    public static var supportsUserNotifications: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    public func requestWatchdogNotificationPermission() {
        guard Self.supportsUserNotifications else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func evaluateWatchdogs(with snap: MonitorSnapshot) {
        let sustainSeconds = TimeInterval(max(1, watchdogRunawaySustainMinutes) * 60)
        let config = WatchdogConfig(
            orphanAlertEnabled: watchdogOrphanAlertEnabled,
            orphanGraceSeconds: TimeInterval(max(1, watchdogOrphanDelayMinutes) * 60),
            autoCleanIdleOrphans: watchdogAutoCleanOrphans,
            runawayCPUEnabled: watchdogRunawayCPUEnabled,
            runawayCPUThresholdPercent: watchdogRunawayCPUThreshold,
            runawaySustainSeconds: sustainSeconds,
            runawayCooldownSeconds: 600
        )
        let actions = watchdogEngine.evaluate(snapshot: snap, config: config, now: snap.timestamp)
        for action in actions {
            switch action {
            case .autoCleanOrphans(let orphans):
                let pids = orderedPIDsForTermination(orphans)
                let errors = ProcessController.terminatePIDs(pids, force: false)
                let count = orphans.count
                let summary = count == 1 ? (orphans[0].name) : "\(count) idle orphans"
                if errors.isEmpty {
                    appendActivityEvent(ActivityEvent(
                        timestamp: snap.timestamp,
                        kind: .exited,
                        title: "Auto-cleaned \(summary)",
                        detail: "Orphan Guard",
                        processIdentity: nil,
                        historyJumpTimestamp: snap.timestamp
                    ))
                    showToast("Orphan Guard cleaned \(summary)")
                    postLocalNotification(
                        title: "Orphan Guard Cleaned \(summary)",
                        body: "Stopped \(count) idle detached AI process\(count == 1 ? "" : "es") after \(watchdogOrphanDelayMinutes)m.",
                        soundEnabled: false,
                        categoryIdentifier: WatchdogNotificationRoute.orphanCategoryIdentifier,
                        userInfo: WatchdogNotificationRoute.orphan(
                            timestamp: snap.timestamp,
                            processName: orphans.first?.name,
                            processPID: orphans.first?.pid
                        ).toUserInfo()
                    )
                }

            case .notifyOrphans(let orphans):
                let count = orphans.count
                let names = orphans.prefix(2).map(\.name).joined(separator: ", ")
                appendActivityEvent(ActivityEvent(
                    timestamp: snap.timestamp,
                    kind: .orphaned,
                    title: "\(count) orphan\(count == 1 ? "" : "s") persisting",
                    detail: names,
                    processIdentity: orphans.first?.identity,
                    historyJumpTimestamp: snap.timestamp,
                    culpritProcessName: orphans.first?.name,
                    culpritProcessPID: orphans.first?.pid
                ))
                if hasVisibleSurface {
                    showToast("Orphan Guard: \(count) detached AI process\(count == 1 ? "" : "es")")
                }
                if !snap.isDemoData {
                    postLocalNotification(
                        title: "\(count) Orphaned AI Process\(count == 1 ? "" : "es") Running",
                        body: "\(names) persisted for \(watchdogOrphanDelayMinutes)+ minutes after the agent exited.",
                        soundEnabled: false,
                        categoryIdentifier: WatchdogNotificationRoute.orphanCategoryIdentifier,
                        userInfo: WatchdogNotificationRoute.orphan(
                            timestamp: snap.timestamp,
                            processName: orphans.first?.name,
                            processPID: orphans.first?.pid
                        ).toUserInfo()
                    )
                }

            case .notifyRunawayCPU(let alert):
                if !snap.isDemoData {
                    recordAndDeliverRunawayAlert(alert, postSystemNotification: true)
                }
            }
        }
    }

    private func recordAndDeliverRunawayAlert(
        _ alert: RunawayCPUAlert,
        postSystemNotification: Bool,
        isTest: Bool = false
    ) {
        let cutoff = alert.triggeredAt.addingTimeInterval(-HistoryRetention.maxRetentionSeconds)
        recentRunawayAlerts.removeAll { $0.spikeTimestamp < cutoff }
        recentRunawayAlerts.insert(alert, at: 0)
        if recentRunawayAlerts.count > 12 {
            recentRunawayAlerts.removeLast(recentRunawayAlerts.count - 12)
        }
        activeRunawayAlert = alert

        if !showDemoData {
            checkpointRollingHistoryNow()
        }

        let peakPct = MetricFormat.cpu(alert.peakCPUPercent)
        let mins = max(1, Int((alert.sustainedSeconds / 60.0).rounded()))
        let culpritParts = [alert.topOwnerName, alert.topProcessName].compactMap { $0 }.filter { !$0.isEmpty }
        let culpritSummary = culpritParts.isEmpty ? "AI workloads" : culpritParts.joined(separator: " · ")

        let matchingLiveID = alert.topProcessPID.flatMap { pid in
            snapshot.aiProcesses.first(where: { $0.pid == pid })?.identity
        } ?? snapshot.aiProcesses.max(by: { $0.cpuPercent < $1.cpuPercent })?.identity

        appendActivityEvent(ActivityEvent(
            timestamp: alert.triggeredAt,
            kind: .runawayCPU,
            title: "High AI CPU (\(peakPct))",
            detail: "\(culpritSummary) · \(mins)m+ sustained",
            processIdentity: matchingLiveID,
            historyJumpTimestamp: alert.spikeTimestamp,
            culpritProcessName: alert.topProcessName,
            culpritProcessPID: alert.topProcessPID
        ))

        if hasVisibleSurface || isTest {
            showToast(
                "Sustained AI CPU \(peakPct) (\(mins)m+)",
                action: StatusToastAction(label: "Inspect Spike") { [weak self] in
                    self?.inspectRunawayAlertInHistory(alert)
                },
                durationSeconds: 7.0
            )
        }

        if postSystemNotification {
            let route = WatchdogNotificationRoute.runawayCPU(
                spikeTimestamp: alert.spikeTimestamp,
                alertTimestamp: alert.triggeredAt,
                sustainedSeconds: alert.sustainedSeconds,
                peakCPUPercent: alert.peakCPUPercent,
                topProcessName: alert.topProcessName,
                topProcessPID: alert.topProcessPID,
                topOwnerName: alert.topOwnerName
            )
            let titlePrefix = isTest ? "Test Alert · " : ""
            let bodyText = "\(culpritSummary) stayed above \(Int(alert.thresholdPercent))% for \(mins)m. Click to jump to this spike in History."
            postLocalNotification(
                title: "\(titlePrefix)Sustained High AI CPU (\(peakPct))",
                body: bodyText,
                soundEnabled: watchdogRunawaySoundEnabled,
                categoryIdentifier: WatchdogNotificationRoute.runawayCategoryIdentifier,
                userInfo: route.toUserInfo()
            )
        }
    }

    /// Sends a test runaway-CPU alert pointing at the current History CPU peak so users can
    /// verify macOS notification permissions and click straight into that spike in History.
    public func sendTestRunawayAlert() {
        let targetPoint = HistoryAnalyzer.summarize(history).peakCPUPoint ?? history.last
        let now = Date()
        let spikeTs = targetPoint?.timestamp ?? now
        let peakCPU = targetPoint?.aiTotalCPUPercent ?? max(snapshot.aiNormalizedCPUPercent, watchdogRunawayCPUThreshold)
        let topProc = targetPoint?.processes.max(by: { $0.cpuPercent < $1.cpuPercent })
        let topOwner = targetPoint?.owners.max(by: { $0.cpuPercent < $1.cpuPercent })
        let sustainSec = TimeInterval(max(1, watchdogRunawaySustainMinutes) * 60)

        let alert = RunawayCPUAlert(
            aiCPUPercent: peakCPU,
            peakCPUPercent: peakCPU,
            startedAt: spikeTs.addingTimeInterval(-sustainSec),
            spikeTimestamp: spikeTs,
            triggeredAt: now,
            sustainedSeconds: sustainSec,
            thresholdPercent: watchdogRunawayCPUThreshold,
            topProcessName: topProc?.name ?? snapshot.aiProcesses.max(by: { $0.cpuPercent < $1.cpuPercent })?.name,
            topProcessPID: topProc?.pid ?? snapshot.aiProcesses.max(by: { $0.cpuPercent < $1.cpuPercent })?.pid,
            topOwnerName: topOwner?.title ?? snapshot.aiProcesses.max(by: { $0.cpuPercent < $1.cpuPercent })?.harnessName
        )

        recordAndDeliverRunawayAlert(alert, postSystemNotification: true, isTest: true)
        if !Self.supportsUserNotifications {
            showToast(
                "Run WhatsUp.app for macOS banners · Test alert ready",
                action: StatusToastAction(label: "Inspect Spike") { [weak self] in
                    self?.inspectRunawayAlertInHistory(alert)
                },
                durationSeconds: 6.0
            )
        }
    }

    public func dismissActiveRunawayAlert() {
        activeRunawayAlert = nil
    }

    public func inspectRunawayAlertInHistory(_ alert: RunawayCPUAlert) {
        if activeRunawayAlert?.id == alert.id || activeRunawayAlert?.spikeTimestamp == alert.spikeTimestamp {
            activeRunawayAlert = nil
        }
        if statusAction != nil {
            clearStatusToast()
        }
        jumpToHistorySpike(
            at: alert.spikeTimestamp,
            sustainedSeconds: alert.sustainedSeconds,
            processName: alert.topProcessName,
            pid: alert.topProcessPID,
            ownerName: alert.topOwnerName
        )
    }

    public func handleNotificationRoute(_ route: WatchdogNotificationRoute) {
        switch route {
        case let .runawayCPU(spikeTimestamp, _, sustainedSeconds, _, topProcessName, topProcessPID, topOwnerName):
            if history.isEmpty && !showDemoData {
                pendingNotificationRoute = route
                loadedHistoryArchive = nil
                selectedTab = .history
                showSidebar = true
                return
            }
            activeRunawayAlert = nil
            jumpToHistorySpike(
                at: spikeTimestamp,
                sustainedSeconds: sustainedSeconds,
                processName: topProcessName,
                pid: topProcessPID,
                ownerName: topOwnerName
            )

        case let .orphan(timestamp, processName, processPID):
            if let pid = processPID,
               let live = snapshot.allProcesses.first(where: { $0.pid == pid }) {
                selectedTab = .processes
                showSidebar = true
                inspect(.process(live.identity))
            } else {
                if history.isEmpty && !showDemoData {
                    pendingNotificationRoute = route
                    loadedHistoryArchive = nil
                    selectedTab = .history
                    showSidebar = true
                    return
                }
                jumpToHistorySpike(
                    at: timestamp,
                    sustainedSeconds: 60,
                    processName: processName,
                    pid: processPID,
                    ownerName: nil
                )
            }
        }
    }

    /// Switches straight to the History tab, adjusts the timeframe window to frame the spike,
    /// pins the scrubber onto the exact spike sample, and selects the offending process/owner.
    public func jumpToHistorySpike(
        at spikeTimestamp: Date,
        sustainedSeconds: TimeInterval = 300,
        processName: String? = nil,
        pid: Int32? = nil,
        ownerName: String? = nil
    ) {
        loadedHistoryArchive = nil
        searchQuery = ""
        selectedTab = .history
        showSidebar = true

        guard !history.isEmpty else {
            historySelectedTimestamp = spikeTimestamp
            return
        }

        let latestTs = history.last?.timestamp ?? Date()
        let age = max(0, latestTs.timeIntervalSince(spikeTimestamp))
        let desiredSpan = max(age + 60, sustainedSeconds + 60)
        if desiredSpan <= TelemetryWindow.oneMin.seconds {
            telemetryWindow = .oneMin
        } else if desiredSpan <= TelemetryWindow.fiveMin.seconds {
            telemetryWindow = .fiveMin
        } else if desiredSpan <= TelemetryWindow.fifteenMin.seconds {
            telemetryWindow = .fifteenMin
        } else {
            telemetryWindow = .thirtyMin
        }

        let points = activeHistoryPoints
        guard let nearest = nearestHistoryPoint(to: spikeTimestamp, in: points) else {
            historySelectedTimestamp = spikeTimestamp
            return
        }

        let drift = abs(nearest.timestamp.timeIntervalSince(spikeTimestamp))
        if drift > 120 {
            let fallback = activeHistorySummary.peakCPUPoint ?? nearest
            historySelectedTimestamp = fallback.timestamp
            historyBreakdownMode = .owners
            historySelectedOwnerID = fallback.owners.max(by: { $0.cpuPercent < $1.cpuPercent })?.id
            historySelectedProcessID = nil
            let df = DateFormatter()
            df.dateFormat = "HH:mm"
            showToast("Spike from \(df.string(from: spikeTimestamp)) aged out of 30m buffer")
            return
        }

        historySelectedTimestamp = nearest.timestamp

        let matchedProc: HistoricalProcessSample? = {
            if let pid, let exact = nearest.processes.first(where: { $0.pid == pid }) {
                return exact
            }
            if let processName, !processName.isEmpty {
                let matches = nearest.processes.filter {
                    $0.name.caseInsensitiveCompare(processName) == .orderedSame ||
                        $0.displayTitle.localizedCaseInsensitiveContains(processName)
                }
                if let best = matches.max(by: { $0.cpuPercent < $1.cpuPercent }) {
                    return best
                }
            }
            return nearest.processes.max(by: { $0.cpuPercent < $1.cpuPercent })
        }()

        let matchedOwner: HistoricalOwnerSample? = {
            if let ownerName, !ownerName.isEmpty {
                if let exact = nearest.owners.first(where: { $0.title.caseInsensitiveCompare(ownerName) == .orderedSame }) {
                    return exact
                }
                if let nested = nearest.owners.first(where: { $0.agentNames.contains { $0.caseInsensitiveCompare(ownerName) == .orderedSame } }) {
                    return nested
                }
            }
            if let proc = matchedProc {
                if let hk = proc.harnessKind, let match = nearest.owners.first(where: { $0.agentKind == hk }) {
                    return match
                }
                if let ak = proc.agentKind, let match = nearest.owners.first(where: { $0.agentKind == ak }) {
                    return match
                }
            }
            return nearest.owners.max(by: { $0.cpuPercent < $1.cpuPercent })
        }()

        historySelectedOwnerID = matchedOwner?.id
        if let proc = matchedProc {
            historyBreakdownMode = .processes
            historySelectedProcessID = proc.id
        } else {
            historyBreakdownMode = .owners
            historySelectedProcessID = nil
        }
    }

    /// Runaway CPU alerts whose spike timestamp falls inside the currently active History window.
    public var runawayAlertsInActiveWindow: [RunawayCPUAlert] {
        guard loadedHistoryArchive == nil,
              let start = activeHistoryPoints.first?.timestamp,
              let end = activeHistoryPoints.last?.timestamp else { return [] }
        let lo = start.addingTimeInterval(-5)
        let hi = end.addingTimeInterval(5)
        return recentRunawayAlerts.filter { $0.spikeTimestamp >= lo && $0.spikeTimestamp <= hi }
    }

    private func postLocalNotification(
        title: String,
        body: String,
        soundEnabled: Bool,
        categoryIdentifier: String,
        userInfo: [String: String]
    ) {
        guard Self.supportsUserNotifications else { return }
        Task { @MainActor in
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            let canDeliver: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                canDeliver = true
            case .notDetermined:
                canDeliver = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            case .denied:
                canDeliver = false
            @unknown default:
                canDeliver = false
            }
            guard canDeliver else { return }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = soundEnabled ? .default : nil
            content.categoryIdentifier = categoryIdentifier
            content.userInfo = userInfo

            let req = UNNotificationRequest(
                identifier: "whatsup-\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            try? await center.add(req)
        }
    }

    private func appendActivityEvent(_ event: ActivityEvent) {
        recentEvents.insert(event, at: 0)
        if recentEvents.count > 40 {
            recentEvents.removeLast(recentEvents.count - 40)
        }
    }

    private func invalidateDerivedCache() {
        derivedCache = nil
    }

    private func seedDemoHistory(baseSystem: SystemMetricsSnapshot) {
        let now = Date()
        let seeded = DemoSnapshotGenerator.makeDemoHistory(
            now: now,
            baseSystem: baseSystem,
            titleResolver: { [self] proc in
                self.presentation(for: proc).title
            }
        )
        var seededByProc: [ProcessIdentity: [ProcessHistoryPoint]] = [:]
        for pt in seeded.suffix(48) {
            processHistorySeq &+= 1
            let seq = processHistorySeq
            for proc in pt.processes {
                let sample = ProcessHistoryPoint(
                    id: seq,
                    timestamp: pt.timestamp,
                    cpuPercent: proc.cpuPercent,
                    memoryBytes: proc.memoryBytes
                )
                seededByProc[proc.processIdentity, default: []].append(sample)
            }
        }
        history = seeded
        processHistory = seededByProc
    }

    private func appendHistoryPoint(from snap: MonitorSnapshot) {
        let isFirstColdLivePoint = !snap.isDemoData && history.isEmpty && snap.system.cpuTotalPercent == 0
        if isFirstColdLivePoint { return }

        let point = HistoryPointBuilder.build(
            from: snap,
            titleResolver: { [self] proc in
                self.presentation(for: proc).title
            }
        )
        HistoryRetention.append(point, to: &history)

        if let pending = pendingNotificationRoute {
            pendingNotificationRoute = nil
            handleNotificationRoute(pending)
        }

        if !snap.isDemoData && Date().timeIntervalSince(lastRollingCheckpointAt) >= 30 {
            checkpointRollingHistoryNow()
        }
    }

    private func appendProcessHistory(from snap: MonitorSnapshot) {
        let isFirstColdLivePoint = !snap.isDemoData && history.isEmpty && snap.system.cpuTotalPercent == 0
        if isFirstColdLivePoint { return }
        let cores = Double(max(1, snap.system.coreCount))
        processHistorySeq &+= 1
        let seq = processHistorySeq
        let aliveAI = Set(snap.aiProcesses.map(\.identity))
        for proc in snap.aiProcesses {
            let normCPU = min(100, max(0, proc.cpuPercent / cores))
            var ring = processHistory[proc.identity] ?? []
            ring.append(
                ProcessHistoryPoint(
                    id: seq,
                    timestamp: snap.timestamp,
                    cpuPercent: normCPU,
                    memoryBytes: proc.memoryBytes
                )
            )
            if ring.count > maxProcessHistoryPoints {
                ring.removeFirst(ring.count - maxProcessHistoryPoints)
            }
            processHistory[proc.identity] = ring
            let recentPeak = ring.suffix(12).map(\.cpuPercent).max() ?? normCPU
            processPeakCPUCache[proc.identity] = recentPeak
        }
        if processHistory.count > aliveAI.count + 24 {
            for id in processHistory.keys where !aliveAI.contains(id) {
                processHistory.removeValue(forKey: id)
                processPeakCPUCache.removeValue(forKey: id)
            }
        }
    }

    private func recordActivityEvents(from snap: MonitorSnapshot) {
        let currentByID = Dictionary(snap.aiProcesses.map { ($0.identity, $0) }, uniquingKeysWith: { first, _ in first })

        if previousLiveAIByID.isEmpty {
            previousLiveAIByID = currentByID
            if snap.isDemoData && recentEvents.isEmpty {
                let now = snap.timestamp
                recentEvents = [
                    ActivityEvent(timestamp: now.addingTimeInterval(-18), kind: .spawned, title: "cargo test", detail: "Codex · T3 Code", processIdentity: snap.aiProcesses.first(where: { $0.name == "cargo" })?.identity),
                    ActivityEvent(timestamp: now.addingTimeInterval(-95), kind: .boundPort, title: "next bound :3000", detail: "Claude Code · Herdr", processIdentity: snap.aiProcesses.first(where: { $0.listeningPorts.contains(where: { $0.port == 3000 }) })?.identity),
                    ActivityEvent(timestamp: now.addingTimeInterval(-240), kind: .orphaned, title: "vite :5173 detached", detail: "Claude Code exited", processIdentity: snap.orphanedProcesses.first?.identity)
                ]
            }
            return
        }

        let now = snap.timestamp
        var appended: [ActivityEvent] = []

        for (id, proc) in currentByID {
            if let prev = previousLiveAIByID[id] {
                if prev.role != .orphaned && proc.role == .orphaned {
                    let title = presentation(for: proc).title.components(separatedBy: " · ").first ?? proc.name
                    appended.append(ActivityEvent(
                        timestamp: now,
                        kind: .orphaned,
                        title: "\(title) detached",
                        detail: "\(proc.agentKind?.displayName ?? "AI agent") exited",
                        processIdentity: id
                    ))
                }
                let prevPorts = Set(prev.listeningPorts.map(\.port))
                for port in proc.listeningPorts where !prevPorts.contains(port.port) {
                    let title = presentation(for: proc).title.components(separatedBy: " · ").first ?? proc.name
                    appended.append(ActivityEvent(
                        timestamp: now,
                        kind: .boundPort,
                        title: "\(title) bound :\(String(port.port))",
                        detail: proc.agentKind?.displayName ?? "AI",
                        processIdentity: id
                    ))
                }
            } else {
                let title = presentation(for: proc).title.components(separatedBy: " · ").first ?? proc.name
                appended.append(ActivityEvent(
                    timestamp: now,
                    kind: .spawned,
                    title: "\(title) started",
                    detail: proc.agentKind?.displayName ?? "AI",
                    processIdentity: id
                ))
            }
        }

        for (id, prev) in previousLiveAIByID where currentByID[id] == nil {
            let peak = processPeakCPUCache[id] ?? normalizedCPU(for: prev)
            if peak >= 1.5 || prev.memoryBytes >= 80_000_000 || !prev.listeningPorts.isEmpty || prev.role == .agentCore {
                let title = prev.name
                let detail = peak >= 1.5
                    ? "Peak \(MetricFormat.cpu(peak)) · \(MetricFormat.bytesCompact(prev.memoryBytes))"
                    : MetricFormat.bytesCompact(prev.memoryBytes)
                appended.append(ActivityEvent(
                    timestamp: now,
                    kind: .exited,
                    title: "\(title) exited",
                    detail: detail,
                    processIdentity: nil
                ))
            }
        }

        if !appended.isEmpty {
            recentEvents.insert(contentsOf: appended.prefix(6), at: 0)
            if recentEvents.count > 40 {
                recentEvents.removeLast(recentEvents.count - 40)
            }
        }
        previousLiveAIByID = currentByID
    }

    public func peakCPU(for process: MonitoredProcess) -> Double {
        processPeakCPUCache[process.identity] ?? normalizedCPU(for: process)
    }

    public var filteredHistory: [HistoryPoint] {
        guard let last = history.last else { return history }
        let cutoff = last.timestamp.addingTimeInterval(-telemetryWindow.seconds)
        let slice = history.filter { $0.timestamp >= cutoff }
        return slice.count >= 2 ? slice : Array(history.suffix(min(history.count, 40)))
    }

    /// Downsampled slice for compact Overview sidebar sparklines so Swift Charts renders in <2ms even at 30m.
    public var overviewSparklineHistory: [HistoryPoint] {
        HistoryAnalyzer.downsampleForCharts(filteredHistory, maxPoints: 96)
    }

    /// Active points displayed in the dedicated History tab (either a loaded saved recording or the live rolling window).
    public var activeHistoryPoints: [HistoryPoint] {
        if let archive = loadedHistoryArchive {
            return archive.points
        }
        guard let last = history.last else { return history }
        let cutoff = last.timestamp.addingTimeInterval(-telemetryWindow.seconds)
        let slice = history.filter { $0.timestamp >= cutoff }
        return slice.isEmpty ? history : slice
    }

    public var activeHistoryTotalMemoryBytes: UInt64 {
        if let archive = loadedHistoryArchive, archive.totalMemoryBytes > 0 {
            return archive.totalMemoryBytes
        }
        return snapshot.system.totalMemoryBytes
    }

    public var activeHistorySummary: HistoryWindowSummary {
        HistoryAnalyzer.summarize(activeHistoryPoints)
    }

    public var activeHistoryEvents: [HistoricalActivityEvent] {
        if let archive = loadedHistoryArchive {
            return archive.events
        }
        guard let start = activeHistoryPoints.first?.timestamp else { return [] }
        return recentEvents
            .filter { $0.timestamp >= start }
            .map {
                HistoricalActivityEvent(
                    id: $0.id,
                    timestamp: $0.timestamp,
                    kind: $0.kind.rawValue,
                    title: $0.title,
                    detail: $0.detail,
                    jumpTimestamp: $0.historyJumpTimestamp,
                    culpritProcessName: $0.culpritProcessName,
                    culpritProcessPID: $0.culpritProcessPID
                )
            }
    }

    /// Resolves the currently pinned/selected `HistoryPoint` (nearest sample to `historySelectedTimestamp`, or latest sample).
    public var selectedHistoryPoint: HistoryPoint? {
        let pts = activeHistoryPoints
        guard !pts.isEmpty else { return nil }
        guard let target = historySelectedTimestamp else { return pts.last }
        return nearestHistoryPoint(to: target, in: pts)
    }

    public func nearestHistoryPoint(to target: Date, in points: [HistoryPoint]) -> HistoryPoint? {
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

    public func selectHistoryMoment(_ timestamp: Date?, clearCulprit: Bool = false) {
        historySelectedTimestamp = timestamp
        if clearCulprit {
            historySelectedOwnerID = nil
            historySelectedProcessID = nil
        }
    }

    public func jumpToPeakCPUInHistory() {
        guard let peak = activeHistorySummary.peakCPUPoint else { return }
        historySelectedTimestamp = peak.timestamp
        if let topOwner = peak.owners.max(by: { $0.cpuPercent < $1.cpuPercent }) {
            historySelectedOwnerID = topOwner.id
        }
        historySelectedProcessID = nil
    }

    public func jumpToPeakRAMInHistory() {
        guard let peak = activeHistorySummary.peakRAMPoint else { return }
        historySelectedTimestamp = peak.timestamp
        if let topOwner = peak.owners.max(by: { $0.totalMemoryBytes < $1.totalMemoryBytes }) {
            historySelectedOwnerID = topOwner.id
        }
        historySelectedProcessID = nil
    }

    // MARK: - Save, Load & Export History

    public func buildHistoryArchive(
        name: String? = nil,
        note: String? = nil,
        useFullBuffer: Bool = true
    ) -> SavedHistoryArchive {
        if let loaded = loadedHistoryArchive {
            let customName = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            let customNote = (note?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            return SavedHistoryArchive(
                id: UUID(),
                name: customName ?? loaded.name,
                note: customNote ?? loaded.note,
                savedAt: Date(),
                windowDurationSeconds: loaded.windowDurationSeconds,
                chipName: loaded.chipName,
                coreCount: loaded.coreCount,
                totalMemoryBytes: loaded.totalMemoryBytes,
                isDemoData: loaded.isDemoData,
                points: loaded.points,
                events: loaded.events
            )
        }

        let pts = useFullBuffer ? history : activeHistoryPoints
        let now = Date()
        let df = DateFormatter()
        df.dateFormat = "MMM d, HH:mm"
        let spanMinutes: Int = {
            guard let first = pts.first?.timestamp, let last = pts.last?.timestamp else { return 0 }
            return max(1, Int((last.timeIntervalSince(first) / 60.0).rounded()))
        }()
        let defaultName = spanMinutes > 0
            ? "\(df.string(from: now)) (\(spanMinutes)m)"
            : "Snapshot · \(df.string(from: now))"
        let cleanName = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? defaultName
        let cleanNote = (note?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }

        let cutoff = pts.first?.timestamp ?? now.addingTimeInterval(-HistoryRetention.maxRetentionSeconds)
        let evs = recentEvents
            .filter { $0.timestamp >= cutoff }
            .map {
                HistoricalActivityEvent(
                    id: $0.id,
                    timestamp: $0.timestamp,
                    kind: $0.kind.rawValue,
                    title: $0.title,
                    detail: $0.detail,
                    jumpTimestamp: $0.historyJumpTimestamp,
                    culpritProcessName: $0.culpritProcessName,
                    culpritProcessPID: $0.culpritProcessPID
                )
            }

        return SavedHistoryArchive(
            name: cleanName,
            note: cleanNote,
            savedAt: now,
            windowDurationSeconds: useFullBuffer ? HistoryRetention.maxRetentionSeconds : telemetryWindow.seconds,
            chipName: snapshot.system.chipName,
            coreCount: snapshot.system.coreCount,
            totalMemoryBytes: snapshot.system.totalMemoryBytes,
            isDemoData: snapshot.isDemoData,
            points: pts,
            events: evs
        )
    }

    public func saveHistoryToLibrary(
        name: String? = nil,
        note: String? = nil,
        useFullBuffer: Bool = true
    ) {
        let archive = buildHistoryArchive(name: name, note: note, useFullBuffer: useFullBuffer)
        guard !archive.points.isEmpty else {
            showToast("No history samples collected yet")
            return
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                let summary = try await self.historyStorage.saveArchive(archive)
                self.savedHistorySummaries = await self.historyStorage.listSavedArchives()
                self.showToast("Saved \"\(summary.name)\"")
            } catch {
                self.showToast("Failed to save history: \(error.localizedDescription)")
            }
        }
    }

    public func loadSavedArchiveFromLibrary(id: UUID) {
        Task { [weak self] in
            guard let self else { return }
            do {
                let archive = try await self.historyStorage.loadArchive(id: id)
                self.loadedHistoryArchive = archive
                self.selectedTab = .history
                let summary = HistoryAnalyzer.summarize(archive.points)
                self.historySelectedTimestamp = summary.peakCPUPoint?.timestamp ?? archive.points.last?.timestamp
                self.historySelectedOwnerID = summary.peakCPUPoint?.owners.first?.id
                self.historySelectedProcessID = nil
                self.showToast("Loaded \"\(archive.name)\"")
            } catch {
                self.showToast("Could not load recording: \(error.localizedDescription)")
            }
        }
    }

    public func deleteSavedArchiveFromLibrary(id: UUID) {
        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.historyStorage.deleteArchive(id: id)
                if self.loadedHistoryArchive?.id == id {
                    self.loadedHistoryArchive = nil
                    self.historySelectedTimestamp = nil
                    self.historySelectedOwnerID = nil
                    self.historySelectedProcessID = nil
                }
                self.savedHistorySummaries = await self.historyStorage.listSavedArchives()
                self.showToast("Deleted saved recording")
            } catch {
                self.showToast("Failed to delete recording")
            }
        }
    }

    public func returnToLiveHistory() {
        loadedHistoryArchive = nil
        historySelectedTimestamp = nil
        historySelectedOwnerID = nil
        historySelectedProcessID = nil
    }

    public func revealSavedHistoryFolder() {
        let dir = historyStorage.savedHistoryDirectoryURL()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([dir])
    }

    public func exportHistoryToDisk(
        format: HistoryExportFormat,
        name: String? = nil,
        note: String? = nil,
        useFullBuffer: Bool = true
    ) {
        let archive = buildHistoryArchive(name: name, note: note, useFullBuffer: useFullBuffer)
        guard !archive.points.isEmpty else {
            showToast("No history samples collected yet")
            return
        }

        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd-HHmm"
        let stamp = df.string(from: archive.savedAt)

        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        switch format {
        case .json:
            panel.title = "Save History Recording"
            panel.nameFieldStringValue = "WhatsUp-History-\(stamp).json"
            panel.allowedContentTypes = [.json]
        case .markdown:
            panel.title = "Export History Report (Markdown)"
            panel.nameFieldStringValue = "WhatsUp-History-\(stamp).md"
            panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        case .csv:
            panel.title = "Export History Timeline (CSV)"
            panel.nameFieldStringValue = "WhatsUp-History-\(stamp).csv"
            panel.allowedContentTypes = [.commaSeparatedText]
        }

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data: Data
            switch format {
            case .json:
                data = try HistoryExporter.encodeJSON(archive)
            case .markdown:
                data = Data(HistoryExporter.exportMarkdown(archive).utf8)
            case .csv:
                data = Data(HistoryExporter.exportCSV(archive).utf8)
            }
            try data.write(to: url, options: [.atomic])
            showToast("Saved \(url.lastPathComponent)")
        } catch {
            showToast("Export failed: \(error.localizedDescription)")
        }
    }

    public func openHistoryFileFromDisk() {
        let panel = NSOpenPanel()
        panel.title = "Open WhatsUp History Recording"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let archive = try HistoryExporter.decodeJSON(data)
            loadedHistoryArchive = archive
            selectedTab = .history
            let summary = HistoryAnalyzer.summarize(archive.points)
            historySelectedTimestamp = summary.peakCPUPoint?.timestamp ?? archive.points.last?.timestamp
            historySelectedOwnerID = summary.peakCPUPoint?.owners.first?.id
            historySelectedProcessID = nil
            showToast("Opened \(url.lastPathComponent)")
        } catch {
            showToast("Invalid history file: \(error.localizedDescription)")
        }
    }

    public func combinedHistory(for processes: [MonitoredProcess]) -> [ProcessHistoryPoint] {
        guard !processes.isEmpty else { return [] }
        let histories = processes.compactMap { processHistory[$0.identity] }.filter { !$0.isEmpty }
        guard let longest = histories.max(by: { $0.count < $1.count }) else { return [] }
        var bySeq: [Int: (timestamp: Date, cpu: Double, mem: UInt64)] = [:]
        for series in histories {
            for pt in series {
                if let existing = bySeq[pt.id] {
                    bySeq[pt.id] = (existing.timestamp, min(100, existing.cpu + pt.cpuPercent), existing.mem &+ pt.memoryBytes)
                } else {
                    bySeq[pt.id] = (pt.timestamp, pt.cpuPercent, pt.memoryBytes)
                }
            }
        }
        return longest.compactMap { pt in
            guard let agg = bySeq[pt.id] else { return nil }
            return ProcessHistoryPoint(id: pt.id, timestamp: agg.timestamp, cpuPercent: agg.cpu, memoryBytes: agg.mem)
        }
    }

    public func history(for process: MonitoredProcess) -> [ProcessHistoryPoint] {
        processHistory[process.identity] ?? []
    }

    private func reconcileTerminatingStates(with snap: MonitorSnapshot) {
        let alive = Set(snap.allProcesses.map(\.identity))
        for id in stoppingIdentities where !alive.contains(id) {
            stoppingIdentities.remove(id)
            escalationTasks[id]?.cancel()
            escalationTasks.removeValue(forKey: id)
        }
        for id in forceKillReadyIdentities where !alive.contains(id) {
            forceKillReadyIdentities.remove(id)
            escalationTasks[id]?.cancel()
            escalationTasks.removeValue(forKey: id)
        }
        if let selected = selectedProcessID, !alive.contains(selected) {
            selectedProcessID = nil
        }
        inspectorBackStack = inspectorBackStack.filter { target in
            if case .process(let id) = target {
                return alive.contains(id)
            }
            return true
        }
        selectedProcessIDs = selectedProcessIDs.filter { alive.contains($0) }
        simulatedFrozenIdentities = simulatedFrozenIdentities.filter { alive.contains($0) }
    }

    // MARK: - Computed Views

    public var menuBarTitle: String {
        let mem = MetricFormat.bytesCompact(snapshot.aiTotalMemoryBytes)
        let cpu = MetricFormat.cpuCompact(snapshot.aiNormalizedCPUPercent)
        switch menuBarMode {
        case .iconAndBoth: return "\(mem) · \(cpu)"
        case .iconAndMemory: return mem
        case .iconAndCPU: return cpu
        case .miniGraph: return ""
        case .iconOnly: return ""
        }
    }

    public var trimmedSearchQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    public func matchesSearch(_ proc: MonitoredProcess, query: String? = nil) -> Bool {
        let q = query ?? trimmedSearchQuery
        guard !q.isEmpty else { return true }
        let cleanedPortQuery = q.hasPrefix(":") ? String(q.dropFirst()) : q
        return proc.name.lowercased().contains(q) ||
            proc.commandLine.lowercased().contains(q) ||
            proc.projectName.lowercased().contains(q) ||
            (proc.agentKind?.displayName.lowercased().contains(q) ?? false) ||
            (proc.harnessName?.lowercased().contains(q) ?? false) ||
            (proc.paneIdentifier?.lowercased().contains(q) ?? false) ||
            (proc.sessionName?.lowercased().contains(q) ?? false) ||
            (proc.hostAppName?.lowercased().contains(q) ?? false) ||
            (proc.model?.displayName.lowercased().contains(q) ?? false) ||
            String(proc.pid).contains(q) ||
            proc.listeningPorts.contains { String($0.port).contains(cleanedPortQuery) }
    }

    // MARK: - Memoized Derived Cache

    private func currentDerived() -> DerivedCache {
        // Touch tracked @Observable properties so SwiftUI re-renders when any input changes.
        let _ = snapshot.timestamp
        let _ = sortColumn
        let _ = sortAscending
        let _ = selectedCategoryFilter
        let q = trimmedSearchQuery
        let cat = selectedCategoryFilter

        let key = DerivedCacheKey(
            generation: snapshotGeneration,
            sortColumn: sortColumn,
            sortAscending: sortAscending,
            query: q,
            category: cat
        )
        if let cache = derivedCache, cache.key == key {
            return cache
        }

        let allProcs = snapshot.allProcesses
        let aiProcs = snapshot.aiProcesses
        let namesByPID = Dictionary(allProcs.map { ($0.pid, $0.name) }, uniquingKeysWith: { first, _ in first })
        let processesByPID = Dictionary(allProcs.map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })

        var catCountMap: [ProcessCategory: Int] = [:]
        for p in aiProcs {
            catCountMap[p.category, default: 0] += 1
        }
        let categoryCounts: [(category: ProcessCategory, count: Int)] = ProcessCategory.allCases.compactMap { c in
            guard let count = catCountMap[c], count > 0 else { return nil }
            return (c, count)
        }

        let childrenByPPID = Dictionary(grouping: aiProcs, by: \.ppid)
        var descendantsByPID: [Int32: [MonitoredProcess]] = [:]
        for proc in aiProcs {
            var visited = Set<Int32>([proc.pid])
            var ordered: [MonitoredProcess] = []
            func visit(parentPID: Int32) {
                for child in childrenByPPID[parentPID] ?? [] {
                    guard visited.insert(child.pid).inserted else { continue }
                    visit(parentPID: child.pid)
                    ordered.append(child)
                }
            }
            visit(parentPID: proc.pid)
            if !ordered.isEmpty {
                descendantsByPID[proc.pid] = ordered
            }
        }

        var presentationsByID: [ProcessIdentity: ProcessPresentation] = [:]
        presentationsByID.reserveCapacity(aiProcs.count)
        for p in aiProcs {
            presentationsByID[p.identity] = computePresentation(for: p, namesByPID: namesByPID)
        }

        let baseFilteredAI = aiProcs.filter { proc in
            let matchesQuery = q.isEmpty || matchesSearch(proc, query: q)
            let matchesCat = (cat == nil) || (proc.category == cat)
            return matchesQuery && matchesCat
        }
        let filteredAI = sortProcessesInternal(baseFilteredAI, namesByPID: namesByPID, presentationsByID: presentationsByID)

        let allKnownSessions = snapshot.agentSessions
            .filter { $0.agentKind != .unknownAI }

        let sessionMatches: (AgentSessionSummary, String) -> Bool = { session, query in
            guard !query.isEmpty else { return true }
            return session.agentKind.displayName.lowercased().contains(query) ||
                (session.harnessName?.lowercased().contains(query) ?? false) ||
                (session.paneIdentifier?.lowercased().contains(query) ?? false) ||
                (session.sessionName?.lowercased().contains(query) ?? false) ||
                session.model.displayName.lowercased().contains(query) ||
                session.projectName.lowercased().contains(query) ||
                (session.hostAppName?.lowercased().contains(query) ?? false) ||
                (session.selfProcess.map { self.matchesSearch($0, query: query) } ?? false) ||
                session.spawnedProcesses.contains { self.matchesSearch($0, query: query) }
        }

        let sessions = allKnownSessions
            .filter { sessionMatches($0, q) }
            .sorted { lhs, rhs in
                if lhs.isOrphanGroup != rhs.isOrphanGroup { return !lhs.isOrphanGroup }
                return compareSessions(lhs, rhs)
            }

        // Build unified Harness -> Nested Agent hierarchy (zero double-counting)
        let knownIDs = Set(allKnownSessions.map(\.id))
        var childrenByHarnessID: [String: [AgentSessionSummary]] = [:]
        var topLevelRaw: [AgentSessionSummary] = []
        for s in allKnownSessions {
            if let parentID = s.parentHarnessSessionID, knownIDs.contains(parentID) {
                childrenByHarnessID[parentID, default: []].append(s)
            } else {
                topLevelRaw.append(s)
            }
        }

        var branches: [HarnessTreeBranch] = []
        for root in topLevelRaw {
            let rawChildren = (childrenByHarnessID[root.id] ?? []).sorted { lhs, rhs in
                if lhs.isOrphanGroup != rhs.isOrphanGroup { return !lhs.isOrphanGroup }
                return compareSessions(lhs, rhs)
            }
            if q.isEmpty {
                branches.append(HarnessTreeBranch(primarySession: root, nestedAgentSessions: rawChildren))
            } else {
                let rootMatches = sessionMatches(root, q)
                let matchingChildren = rawChildren.filter { sessionMatches($0, q) }
                if rootMatches {
                    branches.append(HarnessTreeBranch(primarySession: root, nestedAgentSessions: rawChildren))
                } else if !matchingChildren.isEmpty {
                    branches.append(HarnessTreeBranch(primarySession: root, nestedAgentSessions: matchingChildren))
                }
            }
        }
        branches.sort { lhs, rhs in
            if lhs.primarySession.isOrphanGroup != rhs.primarySession.isOrphanGroup {
                return !lhs.primarySession.isOrphanGroup
            }
            return compareBranches(lhs, rhs)
        }

        let unknownBase = aiProcs.filter { $0.agentKind == nil || $0.agentKind == .unknownAI }
        let unfilteredUnknownAI = sortProcessesInternal(unknownBase, namesByPID: namesByPID, presentationsByID: presentationsByID)
        let unknownAI = q.isEmpty
            ? unfilteredUnknownAI
            : sortProcessesInternal(unknownBase.filter { matchesSearch($0, query: q) }, namesByPID: namesByPID, presentationsByID: presentationsByID)

        // Build unified 3-level Harness Tree:
        // Level 1: Harnesses / Local LLMs / Terminal Hosts / Exited Orphans / Background AI
        // Level 2: Agents + Categorized non-agent Service Buckets
        // Level 3: Agent Self + Spawned services, or Service Bucket processes
        func buildBuckets(harnessID: String, harnessName: String, procs: [MonitoredProcess]) -> [HarnessServiceBucket] {
            guard !procs.isEmpty else { return [] }
            let groupedByKind = Dictionary(grouping: procs, by: \.serviceBucketKind)
            var out: [HarnessServiceBucket] = []
            for kind in HarnessServiceBucketKind.allCases {
                guard let rawList = groupedByKind[kind], !rawList.isEmpty else { continue }
                let sortedList = sortProcessesInternal(rawList, namesByPID: namesByPID, presentationsByID: presentationsByID)
                out.append(
                    HarnessServiceBucket(
                        id: "\(harnessID)::bucket::\(kind.rawValue)",
                        harnessID: harnessID,
                        harnessName: harnessName,
                        kind: kind,
                        processes: sortedList
                    )
                )
            }
            return out
        }

        func buildTreeGroups(query filterQ: String, unknownList: [MonitoredProcess]) -> [HarnessTreeGroup] {
            var groups: [HarnessTreeGroup] = []
            var standaloneByHost: [String: [AgentSessionSummary]] = [:]
            var standaloneOrder: [String] = []

            for root in topLevelRaw {
                let nestedAgents = (childrenByHarnessID[root.id] ?? []).sorted { lhs, rhs in
                    if lhs.isOrphanGroup != rhs.isOrphanGroup { return !lhs.isOrphanGroup }
                    return compareSessions(lhs, rhs)
                }

                if root.isOrphanGroup {
                    let rawProcs = (root.selfProcess.map { [$0] } ?? []) + root.spawnedProcesses
                    let matchingProcs = filterQ.isEmpty || sessionMatches(root, filterQ) ? rawProcs : rawProcs.filter { matchesSearch($0, query: filterQ) }
                    guard !matchingProcs.isEmpty else { continue }
                    let title = "\(root.agentKind.displayName) (Exited)"
                    let buckets = buildBuckets(harnessID: root.id, harnessName: title, procs: matchingProcs)
                    groups.append(
                        HarnessTreeGroup(
                            id: root.id,
                            title: title,
                            badgeText: "Orphan",
                            agentKind: root.agentKind,
                            hostAppName: root.hostAppName,
                            fallbackCategory: .orphan,
                            primarySession: root,
                            agents: [],
                            serviceBuckets: buckets,
                            isOrphanGroup: true,
                            isWorkspaceHarness: false
                        )
                    )
                } else if root.agentKind.isWorkspaceHarness || root.agentKind.isLocalInference {
                    let rawNonAgent = (root.selfProcess.map { [$0] } ?? []) + root.spawnedProcesses
                    let filteredAgents: [AgentSessionSummary]
                    let filteredNonAgent: [MonitoredProcess]
                    if filterQ.isEmpty {
                        filteredAgents = nestedAgents
                        filteredNonAgent = rawNonAgent
                    } else {
                        let rootTitleMatches = root.agentKind.displayName.lowercased().contains(filterQ)
                            || (root.harnessName?.lowercased().contains(filterQ) ?? false)
                        let matchingAgents = nestedAgents.filter { sessionMatches($0, filterQ) }
                        let matchingNonAgent = rawNonAgent.filter { matchesSearch($0, query: filterQ) }
                        if rootTitleMatches {
                            filteredAgents = nestedAgents
                            filteredNonAgent = rawNonAgent
                        } else if !matchingAgents.isEmpty || !matchingNonAgent.isEmpty {
                            filteredAgents = matchingAgents
                            filteredNonAgent = matchingNonAgent
                        } else {
                            continue
                        }
                    }
                    let title = root.agentKind.displayName
                    let buckets = buildBuckets(harnessID: root.id, harnessName: title, procs: filteredNonAgent)
                    groups.append(
                        HarnessTreeGroup(
                            id: root.id,
                            title: title,
                            badgeText: root.agentKind.isLocalInference ? "Local LLM" : root.agentKind.categoryLabel,
                            agentKind: root.agentKind,
                            hostAppName: root.hostAppName,
                            fallbackCategory: root.agentKind.isLocalInference ? .localLLM : .harness,
                            primarySession: root,
                            agents: filteredAgents,
                            serviceBuckets: buckets,
                            isOrphanGroup: false,
                            isWorkspaceHarness: root.agentKind.isWorkspaceHarness
                        )
                    )
                } else {
                    guard filterQ.isEmpty || sessionMatches(root, filterQ) else { continue }
                    let hostKey = (root.hostAppName?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Standalone"
                    if standaloneByHost[hostKey] == nil {
                        standaloneOrder.append(hostKey)
                    }
                    standaloneByHost[hostKey, default: []].append(root)
                }
            }

            for hostKey in standaloneOrder {
                guard let hostAgents = standaloneByHost[hostKey], !hostAgents.isEmpty else { continue }
                let sortedAgents = hostAgents.sorted { lhs, rhs in
                    if lhs.isOrphanGroup != rhs.isOrphanGroup { return !lhs.isOrphanGroup }
                    return compareSessions(lhs, rhs)
                }
                let gid = "host-\(hostKey.lowercased())"
                let isRealHost = hostKey != "Standalone"
                groups.append(
                    HarnessTreeGroup(
                        id: gid,
                        title: isRealHost ? hostKey : "Standalone Agents",
                        badgeText: isRealHost ? "Terminal" : "Standalone",
                        agentKind: nil,
                        hostAppName: isRealHost ? hostKey : nil,
                        fallbackCategory: .agent,
                        primarySession: nil,
                        agents: sortedAgents,
                        serviceBuckets: [],
                        isOrphanGroup: false,
                        isWorkspaceHarness: false
                    )
                )
            }

            if !unknownList.isEmpty {
                let buckets = buildBuckets(harnessID: "__unknown_ai__", harnessName: "Background AI", procs: unknownList)
                groups.append(
                    HarnessTreeGroup(
                        id: "__unknown_ai__",
                        title: "Background AI",
                        badgeText: "Unattributed",
                        agentKind: .unknownAI,
                        hostAppName: nil,
                        fallbackCategory: .runtime,
                        primarySession: nil,
                        agents: [],
                        serviceBuckets: buckets,
                        isOrphanGroup: unknownList.contains { $0.role == .orphaned },
                        isWorkspaceHarness: false
                    )
                )
            }

            groups.sort { lhs, rhs in
                if (lhs.id == "__unknown_ai__") != (rhs.id == "__unknown_ai__") {
                    return lhs.id != "__unknown_ai__"
                }
                if lhs.isOrphanGroup != rhs.isOrphanGroup {
                    return !lhs.isOrphanGroup
                }
                return compareTreeGroups(lhs, rhs)
            }
            return groups
        }

        let unfilteredTreeGroups = buildTreeGroups(query: "", unknownList: unfilteredUnknownAI)
        let treeGroups = q.isEmpty ? unfilteredTreeGroups : buildTreeGroups(query: q, unknownList: unknownAI)

        var serviceBucketsByID: [String: HarnessServiceBucket] = [:]
        for g in unfilteredTreeGroups {
            for b in g.serviceBuckets {
                serviceBucketsByID[b.id] = b
            }
        }
        for g in treeGroups {
            for b in g.serviceBuckets {
                serviceBucketsByID[b.id] = b
            }
        }

        let modelSource = q.isEmpty ? aiProcs : aiProcs.filter { matchesSearch($0, query: q) }
        var buckets: [String: (identified: Bool, procs: [MonitoredProcess])] = [:]
        for proc in modelSource {
            if let model = proc.model, model.confidence != .unknown, !model.modelName.isEmpty {
                var entry = buckets[model.modelName] ?? (true, [])
                entry.procs.append(proc)
                buckets[model.modelName] = entry
            } else {
                let mkey = "__unidentified_model__"
                var entry = buckets[mkey] ?? (false, [])
                entry.procs.append(proc)
                buckets[mkey] = entry
            }
        }
        let models = buckets.map { mkey, value -> ModelGroup in
            let procs = sortProcessesInternal(value.procs, namesByPID: namesByPID, presentationsByID: presentationsByID)
            let totalCPU = procs.reduce(0.0) { $0 + $1.cpuPercent }
            let selfMem = procs.filter { $0.role == .agentCore }.reduce(UInt64(0)) { $0 + $1.memoryBytes }
            let spawnedMem = procs.filter { $0.role != .agentCore }.reduce(UInt64(0)) { $0 + $1.memoryBytes }
            let totalDisk = procs.reduce(0.0) { $0 + $1.diskTotalBytesPerSec }
            var agents: [String] = []
            for p in procs {
                let label = (p.agentKind == nil || p.agentKind == .unknownAI) ? "Unknown AI" : p.agentKind!.displayName
                if !agents.contains(label) { agents.append(label) }
            }
            return ModelGroup(
                id: mkey,
                displayName: value.identified ? mkey : "Unidentified model",
                isIdentified: value.identified,
                agentNames: agents,
                processes: procs,
                totalCPUPercent: totalCPU,
                totalMemoryBytes: selfMem + spawnedMem,
                selfMemoryBytes: selfMem,
                spawnedMemoryBytes: spawnedMem,
                totalDiskBytesPerSec: totalDisk,
                hasOrphans: procs.contains { $0.role == .orphaned }
            )
        }.sorted { lhs, rhs in
            if lhs.isIdentified != rhs.isIdentified { return lhs.isIdentified }
            return compareModelGroups(lhs, rhs)
        }

        func groupPorts(_ entries: [PortEntry]) -> [GroupedPortEntry] {
            var groupedByProc: [ProcessIdentity: (proc: MonitoredProcess, ports: [ListeningPort])] = [:]
            for entry in entries {
                var bucket = groupedByProc[entry.process.identity] ?? (entry.process, [])
                if !bucket.ports.contains(entry.port) {
                    bucket.ports.append(entry.port)
                }
                groupedByProc[entry.process.identity] = bucket
            }
            return groupedByProc.values.compactMap { item -> GroupedPortEntry? in
                let ordered = item.ports.sorted { $0.port < $1.port }
                guard let first = ordered.first else { return nil }
                return GroupedPortEntry(process: item.proc, primaryPort: first, allPorts: ordered)
            }.sorted { lhs, rhs in
                if lhs.process.role == .orphaned && rhs.process.role != .orphaned { return true }
                if rhs.process.role == .orphaned && lhs.process.role != .orphaned { return false }
                return lhs.primaryPort.port < rhs.primaryPort.port
            }
        }

        let cleanPortQ = q.hasPrefix(":") ? String(q.dropFirst()) : q
        let portsBase = q.isEmpty
            ? snapshot.aiPorts
            : snapshot.aiPorts.filter { matchesSearch($0.process, query: q) || String($0.port.port).contains(cleanPortQ) }
        let sortedPorts = portsBase.sorted { lhs, rhs in
            comparePortEntries(lhs, rhs, presentationsByID: presentationsByID)
        }
        let unfilteredGroupedPorts = groupPorts(snapshot.aiPorts)
        let groupedPorts = q.isEmpty ? unfilteredGroupedPorts : groupPorts(sortedPorts)

        let projectSource = q.isEmpty ? aiProcs : aiProcs.filter { matchesSearch($0, query: q) }
        var projectBuckets: [String: (name: String, dir: String, procs: [MonitoredProcess])] = [:]
        for proc in projectSource {
            let label = cleanProjectLabel(for: proc)
            let pKey = label ?? "__general_workspace__"
            let display = label ?? "General / Home"
            let dir = label != nil ? proc.workingDirectory : ""
            var entry = projectBuckets[pKey] ?? (display, dir, [])
            entry.procs.append(proc)
            if entry.dir.isEmpty && !dir.isEmpty { entry.dir = dir }
            projectBuckets[pKey] = entry
        }
        let projectGroups = projectBuckets.map { pKey, val -> ProjectGroup in
            let procs = sortProcessesInternal(val.procs, namesByPID: namesByPID, presentationsByID: presentationsByID)
            let totalCPU = procs.reduce(0.0) { $0 + $1.cpuPercent }
            let selfMem = procs.filter { $0.role == .agentCore }.reduce(UInt64(0)) { $0 + $1.memoryBytes }
            let spawnedMem = procs.filter { $0.role != .agentCore }.reduce(UInt64(0)) { $0 + $1.memoryBytes }
            let totalDisk = procs.reduce(0.0) { $0 + $1.diskTotalBytesPerSec }
            var agents: [String] = []
            for p in procs {
                let lbl = (p.agentKind == nil || p.agentKind == .unknownAI) ? "Unknown AI" : p.agentKind!.displayName
                if !agents.contains(lbl) { agents.append(lbl) }
            }
            var seenPorts = Set<ListeningPort>()
            var allPorts: [ListeningPort] = []
            for p in procs {
                for port in p.listeningPorts where seenPorts.insert(port).inserted {
                    allPorts.append(port)
                }
            }
            allPorts.sort { $0.port < $1.port }
            return ProjectGroup(
                id: pKey,
                displayName: val.name,
                workingDirectory: val.dir,
                agentNames: agents,
                processes: procs,
                totalCPUPercent: totalCPU,
                totalMemoryBytes: selfMem + spawnedMem,
                selfMemoryBytes: selfMem,
                spawnedMemoryBytes: spawnedMem,
                totalDiskBytesPerSec: totalDisk,
                ports: allPorts,
                hasOrphans: procs.contains { $0.role == .orphaned }
            )
        }.sorted { lhs, rhs in
            if (lhs.id == "__general_workspace__") != (rhs.id == "__general_workspace__") {
                return lhs.id != "__general_workspace__"
            }
            return compareProjectGroups(lhs, rhs)
        }

        let built = DerivedCache(
            key: key,
            namesByPID: namesByPID,
            processesByPID: processesByPID,
            descendantsByPID: descendantsByPID,
            presentationsByID: presentationsByID,
            filteredAIProcesses: filteredAI,
            knownAgentSessions: sessions,
            harnessTreeBranches: branches,
            harnessTreeGroups: treeGroups,
            unfilteredHarnessTreeGroups: unfilteredTreeGroups,
            serviceBucketsByID: serviceBucketsByID,
            unknownAIProcesses: unknownAI,
            projectGroups: projectGroups,
            modelGroups: models,
            filteredPorts: sortedPorts,
            groupedPorts: groupedPorts,
            unfilteredGroupedPorts: unfilteredGroupedPorts,
            categoryCounts: categoryCounts
        )
        derivedCache = built
        return built
    }

    private func compareTreeGroups(_ lhs: HarnessTreeGroup, _ rhs: HarnessTreeGroup) -> Bool {
        let asc = sortAscending
        switch sortColumn {
        case .name, .agent, .harness:
            let l = lhs.title.lowercased()
            let r = rhs.title.lowercased()
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .memory:
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes {
                return asc ? lhs.totalMemoryBytes < rhs.totalMemoryBytes : lhs.totalMemoryBytes > rhs.totalMemoryBytes
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .diskIO:
            if abs(lhs.totalDiskBytesPerSec - rhs.totalDiskBytesPerSec) > 1 {
                return asc ? lhs.totalDiskBytesPerSec < rhs.totalDiskBytesPerSec : lhs.totalDiskBytesPerSec > rhs.totalDiskBytesPerSec
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .uptime:
            let l = lhs.startDate?.timeIntervalSince1970 ?? .greatestFiniteMagnitude
            let r = rhs.startDate?.timeIntervalSince1970 ?? .greatestFiniteMagnitude
            if abs(l - r) > 1 { return asc ? l > r : l < r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .port:
            let l = lhs.allPorts.first?.port ?? UInt16.max
            let r = rhs.allPorts.first?.port ?? UInt16.max
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .model:
            let l = lhs.distinctModels.first?.lowercased() ?? "zzz"
            let r = rhs.distinctModels.first?.lowercased() ?? "zzz"
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .status:
            if lhs.totalProcessCount != rhs.totalProcessCount {
                return asc ? lhs.totalProcessCount < rhs.totalProcessCount : lhs.totalProcessCount > rhs.totalProcessCount
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        default:
            if abs(lhs.totalCPUPercent - rhs.totalCPUPercent) > 0.05 {
                let cmp = lhs.totalCPUPercent > rhs.totalCPUPercent
                return sortColumn == .cpu && asc ? !cmp : cmp
            }
            return lhs.totalMemoryBytes > rhs.totalMemoryBytes
        }
    }

    private func compareProjectGroups(_ lhs: ProjectGroup, _ rhs: ProjectGroup) -> Bool {
        let asc = sortAscending
        switch sortColumn {
        case .name, .project:
            let l = lhs.displayName.lowercased()
            let r = rhs.displayName.lowercased()
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .agent:
            let l = lhs.agentNames.joined(separator: ", ").lowercased()
            let r = rhs.agentNames.joined(separator: ", ").lowercased()
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .memory:
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes {
                return asc ? lhs.totalMemoryBytes < rhs.totalMemoryBytes : lhs.totalMemoryBytes > rhs.totalMemoryBytes
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .diskIO:
            if abs(lhs.totalDiskBytesPerSec - rhs.totalDiskBytesPerSec) > 1 {
                return asc ? lhs.totalDiskBytesPerSec < rhs.totalDiskBytesPerSec : lhs.totalDiskBytesPerSec > rhs.totalDiskBytesPerSec
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .port:
            let l = lhs.ports.first?.port ?? UInt16.max
            let r = rhs.ports.first?.port ?? UInt16.max
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        default:
            if abs(lhs.totalCPUPercent - rhs.totalCPUPercent) > 0.05 {
                let cmp = lhs.totalCPUPercent > rhs.totalCPUPercent
                return sortColumn == .cpu && asc ? !cmp : cmp
            }
            return lhs.totalMemoryBytes > rhs.totalMemoryBytes
        }
    }

    private func comparePortEntries(
        _ lhs: PortEntry,
        _ rhs: PortEntry,
        presentationsByID: [ProcessIdentity: ProcessPresentation]
    ) -> Bool {
        let asc = sortAscending
        switch sortColumn {
        case .port:
            if lhs.port.port != rhs.port.port {
                return asc ? lhs.port.port < rhs.port.port : lhs.port.port > rhs.port.port
            }
        case .name:
            let l = (presentationsByID[lhs.process.identity]?.title ?? lhs.process.name).lowercased()
            let r = (presentationsByID[rhs.process.identity]?.title ?? rhs.process.name).lowercased()
            if l != r { return asc ? l < r : l > r }
        case .agent:
            let l = (lhs.process.agentKind?.displayName ?? "Unknown AI").lowercased()
            let r = (rhs.process.agentKind?.displayName ?? "Unknown AI").lowercased()
            if l != r { return asc ? l < r : l > r }
        case .cpu:
            if abs(lhs.process.cpuPercent - rhs.process.cpuPercent) > 0.05 {
                return asc ? lhs.process.cpuPercent < rhs.process.cpuPercent : lhs.process.cpuPercent > rhs.process.cpuPercent
            }
        case .memory:
            if lhs.process.memoryBytes != rhs.process.memoryBytes {
                return asc ? lhs.process.memoryBytes < rhs.process.memoryBytes : lhs.process.memoryBytes > rhs.process.memoryBytes
            }
        default:
            if lhs.process.role == .orphaned && rhs.process.role != .orphaned { return true }
            if rhs.process.role == .orphaned && lhs.process.role != .orphaned { return false }
            if lhs.port.port != rhs.port.port { return lhs.port.port < rhs.port.port }
        }
        if lhs.process.role == .orphaned && rhs.process.role != .orphaned { return true }
        if rhs.process.role == .orphaned && lhs.process.role != .orphaned { return false }
        return lhs.port.port < rhs.port.port
    }

    private func compareSessions(_ lhs: AgentSessionSummary, _ rhs: AgentSessionSummary) -> Bool {
        let asc = sortAscending
        let cmp: Bool
        switch sortColumn {
        case .name, .agent:
            let l = lhs.agentKind.displayName.lowercased()
            let r = rhs.agentKind.displayName.lowercased()
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .memory:
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes {
                return asc ? lhs.totalMemoryBytes < rhs.totalMemoryBytes : lhs.totalMemoryBytes > rhs.totalMemoryBytes
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .diskIO:
            let l = lhs.totalDiskReadPerSec + lhs.totalDiskWritePerSec
            let r = rhs.totalDiskReadPerSec + rhs.totalDiskWritePerSec
            if abs(l - r) > 1 { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .harness:
            let l = (displayHarnessLabel(for: lhs) ?? "").lowercased()
            let r = (displayHarnessLabel(for: rhs) ?? "").lowercased()
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .uptime:
            let l = lhs.startDate?.timeIntervalSince1970 ?? .greatestFiniteMagnitude
            let r = rhs.startDate?.timeIntervalSince1970 ?? .greatestFiniteMagnitude
            if abs(l - r) > 1 { return asc ? l > r : l < r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        default:
            if abs(lhs.totalCPUPercent - rhs.totalCPUPercent) > 0.05 {
                cmp = lhs.totalCPUPercent > rhs.totalCPUPercent
                return sortColumn == .cpu && asc ? !cmp : cmp
            }
            return lhs.totalMemoryBytes > rhs.totalMemoryBytes
        }
    }

    private func compareBranches(_ lhs: HarnessTreeBranch, _ rhs: HarnessTreeBranch) -> Bool {
        let asc = sortAscending
        switch sortColumn {
        case .name, .agent, .harness:
            let l = lhs.primarySession.agentKind.displayName.lowercased()
            let r = rhs.primarySession.agentKind.displayName.lowercased()
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .memory:
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes {
                return asc ? lhs.totalMemoryBytes < rhs.totalMemoryBytes : lhs.totalMemoryBytes > rhs.totalMemoryBytes
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .diskIO:
            if abs(lhs.totalDiskBytesPerSec - rhs.totalDiskBytesPerSec) > 1 {
                return asc ? lhs.totalDiskBytesPerSec < rhs.totalDiskBytesPerSec : lhs.totalDiskBytesPerSec > rhs.totalDiskBytesPerSec
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .uptime:
            let l = lhs.primarySession.startDate?.timeIntervalSince1970 ?? .greatestFiniteMagnitude
            let r = rhs.primarySession.startDate?.timeIntervalSince1970 ?? .greatestFiniteMagnitude
            if abs(l - r) > 1 { return asc ? l > r : l < r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        default:
            if abs(lhs.totalCPUPercent - rhs.totalCPUPercent) > 0.05 {
                let cmp = lhs.totalCPUPercent > rhs.totalCPUPercent
                return sortColumn == .cpu && asc ? !cmp : cmp
            }
            return lhs.totalMemoryBytes > rhs.totalMemoryBytes
        }
    }

    private func compareModelGroups(_ lhs: ModelGroup, _ rhs: ModelGroup) -> Bool {
        let asc = sortAscending
        switch sortColumn {
        case .name, .model:
            let l = lhs.displayName.lowercased()
            let r = rhs.displayName.lowercased()
            if l != r { return asc ? l < r : l > r }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .memory:
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes {
                return asc ? lhs.totalMemoryBytes < rhs.totalMemoryBytes : lhs.totalMemoryBytes > rhs.totalMemoryBytes
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        case .diskIO:
            if abs(lhs.totalDiskBytesPerSec - rhs.totalDiskBytesPerSec) > 1 {
                return asc ? lhs.totalDiskBytesPerSec < rhs.totalDiskBytesPerSec : lhs.totalDiskBytesPerSec > rhs.totalDiskBytesPerSec
            }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        default:
            if abs(lhs.totalCPUPercent - rhs.totalCPUPercent) > 0.05 {
                return sortColumn == .cpu && asc
                    ? lhs.totalCPUPercent < rhs.totalCPUPercent
                    : lhs.totalCPUPercent > rhs.totalCPUPercent
            }
            return lhs.totalMemoryBytes > rhs.totalMemoryBytes
        }
    }

    /// AI-only processes matching search query, ordered by current `sortColumn`/`sortAscending`.
    public var filteredAIProcesses: [MonitoredProcess] {
        currentDerived().filteredAIProcesses
    }

    /// Splits `filteredAIProcesses` into active vs. collapsible idle rows (CPU desc sort only).
    public var processRowsPartition: (active: [MonitoredProcess], idle: [MonitoredProcess]) {
        let all = filteredAIProcesses
        guard sortColumn == .cpu, !sortAscending, trimmedSearchQuery.isEmpty else {
            return (all, [])
        }
        var active: [MonitoredProcess] = []
        var idle: [MonitoredProcess] = []
        for proc in all {
            if isCollapsibleIdle(proc) {
                idle.append(proc)
            } else {
                active.append(proc)
            }
        }
        guard !active.isEmpty, idle.count >= 2 else {
            return (all, [])
        }
        return (active, idle)
    }

    public func isCollapsibleIdle(_ proc: MonitoredProcess) -> Bool {
        normalizedCPU(for: proc) < 0.1 &&
            proc.role != .orphaned &&
            proc.listeningPorts.isEmpty &&
            !stoppingIdentities.contains(proc.identity) &&
            !forceKillReadyIdentities.contains(proc.identity) &&
            selectedProcessID != proc.identity
    }

    /// AI-owned listening ports filtered by current search query.
    public var filteredPorts: [PortEntry] {
        currentDerived().filteredPorts
    }

    /// Listening ports grouped per process so multi-port servers show `:49194 +1`.
    public var groupedPorts: [GroupedPortEntry] {
        currentDerived().groupedPorts
    }

    /// Unfiltered listening ports grouped per process for the menu bar popover (independent of window search).
    public var unfilteredGroupedPorts: [GroupedPortEntry] {
        currentDerived().unfilteredGroupedPorts
    }

    /// AI-related processes only, ordered by current `sortOrder` (for popover compatibility).
    public var aiServicesRankedByCPU: [MonitoredProcess] {
        snapshot.aiProcesses.sorted {
            switch sortOrder {
            case .cpu:
                if abs($0.cpuPercent - $1.cpuPercent) > 0.05 { return $0.cpuPercent > $1.cpuPercent }
                if $0.memoryBytes != $1.memoryBytes { return $0.memoryBytes > $1.memoryBytes }
                return $0.pid < $1.pid
            case .memory:
                if $0.memoryBytes != $1.memoryBytes { return $0.memoryBytes > $1.memoryBytes }
                if abs($0.cpuPercent - $1.cpuPercent) > 0.05 { return $0.cpuPercent > $1.cpuPercent }
                return $0.pid < $1.pid
            }
        }
    }

    /// Sessions whose AI agent kind is known (excludes `.unknownAI`), ordered by current sort.
    public var knownAgentSessions: [AgentSessionSummary] {
        currentDerived().knownAgentSessions
    }

    /// Top-level Harness -> Nested Agent hierarchy for the `Agents` view and popover tree (zero double-counting).
    public var harnessTreeBranches: [HarnessTreeBranch] {
        currentDerived().harnessTreeBranches
    }

    /// Unified 3-level hierarchy: Level 1 Harnesses -> Level 2 Agents & Categorized Service Buckets -> Level 3 Processes.
    public var harnessTreeGroups: [HarnessTreeGroup] {
        currentDerived().harnessTreeGroups
    }

    /// Unfiltered 3-level hierarchy for the menu bar popover (independent of main window search/category filter).
    public var unfilteredHarnessTreeGroups: [HarnessTreeGroup] {
        currentDerived().unfilteredHarnessTreeGroups
    }

    public func serviceBucket(id: String) -> HarnessServiceBucket? {
        currentDerived().serviceBucketsByID[id]
    }

    /// Processes spawned by or due to AI where the owning agent couldn't be identified.
    public var unknownAIProcessesRankedByCPU: [MonitoredProcess] {
        currentDerived().unknownAIProcesses
    }

    /// Groups all AI processes by project / working directory.
    public var projectGroups: [ProjectGroup] {
        currentDerived().projectGroups
    }

    /// Live count of AI processes per semantic `ProcessCategory`.
    public var categoryCounts: [(category: ProcessCategory, count: Int)] {
        currentDerived().categoryCounts
    }

    /// Groups all AI processes by LLM model name so totals reconcile 1-to-1 with `Processes` and `Agents`.
    public var modelGroups: [ModelGroup] {
        currentDerived().modelGroups
    }

    public func sortProcesses(_ processes: [MonitoredProcess]) -> [MonitoredProcess] {
        let d = currentDerived()
        return sortProcessesInternal(processes, namesByPID: d.namesByPID, presentationsByID: d.presentationsByID)
    }

    private func sortProcessesInternal(
        _ processes: [MonitoredProcess],
        namesByPID: [Int32: String],
        presentationsByID: [ProcessIdentity: ProcessPresentation] = [:]
    ) -> [MonitoredProcess] {
        let asc = sortAscending
        let col = sortColumn
        return processes.sorted { lhs, rhs in
            switch col {
            case .cpu:
                if abs(lhs.cpuPercent - rhs.cpuPercent) > 0.05 {
                    return asc ? lhs.cpuPercent < rhs.cpuPercent : lhs.cpuPercent > rhs.cpuPercent
                }
            case .memory:
                if lhs.memoryBytes != rhs.memoryBytes {
                    return asc ? lhs.memoryBytes < rhs.memoryBytes : lhs.memoryBytes > rhs.memoryBytes
                }
            case .diskIO:
                if abs(lhs.diskTotalBytesPerSec - rhs.diskTotalBytesPerSec) > 1 {
                    return asc ? lhs.diskTotalBytesPerSec < rhs.diskTotalBytesPerSec : lhs.diskTotalBytesPerSec > rhs.diskTotalBytesPerSec
                }
            case .uptime:
                // Older startDate == longer uptime
                let l = lhs.startDate?.timeIntervalSince1970
                let r = rhs.startDate?.timeIntervalSince1970
                switch (l, r) {
                case let (a?, b?) where abs(a - b) > 1:
                    return asc ? a > b : a < b
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    break
                }
            case .name:
                let l = (presentationsByID[lhs.identity]?.title ?? lhs.name).lowercased()
                let r = (presentationsByID[rhs.identity]?.title ?? rhs.name).lowercased()
                if l != r { return asc ? l < r : l > r }
            case .agent:
                let l = ((lhs.agentKind == nil || lhs.agentKind == .unknownAI) ? "Unknown AI" : lhs.agentKind!.displayName).lowercased()
                let r = ((rhs.agentKind == nil || rhs.agentKind == .unknownAI) ? "Unknown AI" : rhs.agentKind!.displayName).lowercased()
                if l != r { return asc ? l < r : l > r }
            case .port:
                let l = lhs.listeningPorts.map(\.port).min()
                let r = rhs.listeningPorts.map(\.port).min()
                switch (l, r) {
                case let (a?, b?) where a != b:
                    return asc ? a < b : a > b
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    break
                }
            case .model:
                let l = lhs.model.flatMap { $0.confidence != .unknown ? $0.displayName.lowercased() : nil }
                let r = rhs.model.flatMap { $0.confidence != .unknown ? $0.displayName.lowercased() : nil }
                switch (l, r) {
                case let (a?, b?) where a != b:
                    return asc ? a < b : a > b
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    break
                }
            case .project:
                let l = cleanProjectLabel(for: lhs)?.lowercased()
                let r = cleanProjectLabel(for: rhs)?.lowercased()
                switch (l, r) {
                case let (a?, b?) where a != b:
                    return asc ? a < b : a > b
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    break
                }
            case .harness:
                let l = displayHarnessLabel(for: lhs)?.lowercased()
                let r = displayHarnessLabel(for: rhs)?.lowercased()
                switch (l, r) {
                case let (a?, b?) where a != b:
                    return asc ? a < b : a > b
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    break
                }
            case .pid:
                if lhs.pid != rhs.pid {
                    return asc ? lhs.pid < rhs.pid : lhs.pid > rhs.pid
                }
            case .threads:
                if lhs.threadCount != rhs.threadCount {
                    return asc ? lhs.threadCount < rhs.threadCount : lhs.threadCount > rhs.threadCount
                }
            case .status:
                let l = statusLabel(for: lhs)
                let r = statusLabel(for: rhs)
                if l != r { return asc ? l < r : l > r }
            }

            // Deterministic tie-breakers
            if abs(lhs.cpuPercent - rhs.cpuPercent) > 0.05 { return lhs.cpuPercent > rhs.cpuPercent }
            if lhs.memoryBytes != rhs.memoryBytes { return lhs.memoryBytes > rhs.memoryBytes }
            let lName = namesByPID[lhs.pid] ?? lhs.name
            let rName = namesByPID[rhs.pid] ?? rhs.name
            if lName != rName { return lName < rName }
            return lhs.pid < rhs.pid
        }
    }

    public func statusLabel(for proc: MonitoredProcess) -> String {
        if isFrozen(proc) { return "Frozen" }
        if proc.role == .orphaned { return "Orphaned" }
        if proc.role == .agentCore {
            if let kind = proc.agentKind, kind.isWorkspaceHarness { return "Harness" }
            if let kind = proc.agentKind, kind.isLocalInference { return "Local LLM" }
            return "Agent"
        }
        if normalizedCPU(for: proc) < 0.1 && proc.listeningPorts.isEmpty { return "Idle" }
        return proc.category.shortLabel
    }

    /// Clean user-facing harness name for a process:
    /// - Hosted coding agent (e.g. Claude Code in Herdr, Codex in T3 Code) -> `"Herdr"`, `"T3 Code"`, `"Cursor"`, `"Antigravity"`
    /// - Workspace/IDE harness itself -> its own name (`"Herdr"`, `"T3 Code"`, `"Antigravity"`, `"Cursor"`)
    /// - Standalone coding agent -> its host terminal/IDE if known (`"Ghostty"`, `"VS Code"`), else its own harness name.
    public func displayHarnessLabel(for proc: MonitoredProcess) -> String? {
        if let hKind = proc.harnessKind, hKind != proc.agentKind, hKind != .unknownAI {
            return proc.harnessName ?? hKind.displayName
        }
        if let kind = proc.agentKind, kind.isWorkspaceHarness {
            return kind.displayName
        }
        if let host = proc.hostAppName, !host.isEmpty {
            return host
        }
        if let hName = proc.harnessName, !hName.isEmpty, hName != "Unknown AI" {
            return hName
        }
        return nil
    }

    public func displayHarnessLabel(for session: AgentSessionSummary) -> String? {
        if let hKind = session.harnessKind, hKind != session.agentKind, hKind != .unknownAI {
            return session.harnessName ?? hKind.displayName
        }
        if session.agentKind.isWorkspaceHarness {
            return session.agentKind.displayName
        }
        if let host = session.hostAppName, !host.isEmpty {
            return host
        }
        if let hName = session.harnessName, !hName.isEmpty, hName != "Unknown AI" {
            return hName
        }
        return nil
    }

    public func cleanProjectLabel(for proc: MonitoredProcess) -> String? {
        guard let label = proc.cleanProjectLabel else { return nil }
        let comps = URL(fileURLWithPath: proc.workingDirectory).pathComponents
        if comps.count == 3 && comps[1] == "Users" { return nil }
        if proc.workingDirectory == NSHomeDirectory() { return nil }
        return label
    }

    public var unknownAINormalizedCPUPercent: Double {
        let raw = unknownAIProcessesRankedByCPU.reduce(0.0) { $0 + $1.cpuPercent }
        return normalizedCPU(raw: raw)
    }

    public var unknownAITotalMemoryBytes: UInt64 {
        unknownAIProcessesRankedByCPU.reduce(0) { $0 + $1.memoryBytes }
    }

    public var processNamesByPID: [Int32: String] {
        currentDerived().namesByPID
    }

    /// Direct and transitive AI child processes spawned by `proc`, bottom-up for safe tree termination.
    public func descendants(of proc: MonitoredProcess) -> [MonitoredProcess] {
        currentDerived().descendantsByPID[proc.pid] ?? []
    }

    /// Resolves lineage breadcrumbs to matching live AI processes so ancestors are clickable.
    public func lineageTargets(for proc: MonitoredProcess) -> [(label: String, process: MonitoredProcess?)] {
        let byPID = currentDerived().processesByPID
        var chain: [MonitoredProcess] = []
        var cursor: MonitoredProcess? = proc
        var seen = Set<Int32>()
        while let current = cursor, seen.insert(current.pid).inserted {
            chain.append(current)
            cursor = byPID[current.ppid]
        }
        let reversedChain = chain.reversed()

        return proc.lineage.map { token in
            let lower = token.lowercased()
            let match = reversedChain.first { candidate in
                guard candidate.role.isAIRelated, candidate.identity != proc.identity else { return false }
                let cName = candidate.name.lowercased()
                let aName = candidate.agentKind?.displayName.lowercased() ?? ""
                let sName = candidate.agentKind?.shortName.lowercased() ?? ""
                return cName == lower || aName == lower || sName == lower ||
                    cName.contains(lower) || lower.contains(cName)
            }
            return (token, match)
        }
    }

    /// Top 3 AI processes for Overview insights (RAM-first when AI CPU is calm, CPU-first when busy).
    public func topInsightProcesses(limit: Int = 3) -> (title: String, isMemory: Bool, items: [MonitoredProcess]) {
        let ai = snapshot.aiProcesses
        if snapshot.aiNormalizedCPUPercent < 0.8 {
            let items = Array(ai.sorted {
                if $0.memoryBytes != $1.memoryBytes { return $0.memoryBytes > $1.memoryBytes }
                return $0.cpuPercent > $1.cpuPercent
            }.prefix(limit))
            return ("Top RAM", true, items)
        } else {
            let items = Array(ai.sorted {
                if abs($0.cpuPercent - $1.cpuPercent) > 0.05 { return $0.cpuPercent > $1.cpuPercent }
                return $0.memoryBytes > $1.memoryBytes
            }.prefix(limit))
            return ("Top CPU", false, items)
        }
    }

    // MARK: - Intent-First Presentation Naming

    /// Clean base name disambiguating Electron helpers, Herdr/Codex/Hermes/T3 sub-services,
    /// Node/Python-wrapped coding agents (`pi`, `claude`, `codex`, `hermes`), and MCP servers.
    private func smartBaseName(for proc: MonitoredProcess) -> (name: String, runtimeHint: String?) {
        let lowerName = proc.name.lowercased()
        let lowerCmd = proc.commandLine.lowercased()
        let genericRuntimes: Set<String> = ["node", "python", "python3", "bun", "deno", "ruby", "go", "java", "uvicorn", "gunicorn", "uv"]
        let isGeneric = genericRuntimes.contains(lowerName)

        // 1. Agent core launched through a generic JS/Python runtime (e.g. `node .../pi-coding-agent/...` -> `pi`)
        if proc.role == .agentCore, isGeneric, let kind = proc.agentKind {
            switch kind {
            case .pi: return ("pi", proc.name)
            case .claudeCode: return ("claude", proc.name)
            case .codex: return ("codex", proc.name)
            case .hermes:
                if lowerCmd.contains("gateway") { return ("hermes gateway", proc.name) }
                return ("hermes", proc.name)
            case .t3Code:
                if lowerCmd.contains("serve") { return ("t3 serve", proc.name) }
                return ("t3code", proc.name)
            case .cursor: return ("cursor-agent", proc.name)
            case .geminiCLI: return ("gemini", proc.name)
            case .aider: return ("aider", proc.name)
            case .openCode: return ("opencode", proc.name)
            default: break
            }
        }

        // 2. Named agent subcommands (codex app-server, hermes gateway, t3 serve, herdr-core modes)
        if lowerName == "herdr-core" {
            if lowerCmd.contains("--hc-launchd") { return ("herdr-core (daemon)", nil) }
            if lowerCmd.contains(" hold") { return ("herdr-core (pty host)", nil) }
            if lowerCmd.contains(" connect") { return ("herdr-core (client)", nil) }
            return ("herdr-core", nil)
        }
        if lowerName == "ssh", lowerCmd.contains("herdr-core") {
            if let remoteHost = extractSSHRemoteHost(from: proc.arguments) {
                return ("herdr-core · \(remoteHost)", "ssh")
            }
            return ("herdr-core (remote)", "ssh")
        }
        if lowerName == "codex", lowerCmd.contains("app-server") {
            return ("codex app-server", nil)
        }
        if lowerName == "hermes", lowerCmd.contains("gateway") {
            return ("hermes gateway", nil)
        }
        if (lowerName == "t3" || lowerName == "t3code"), lowerCmd.contains("serve") {
            return ("t3 serve", nil)
        }

        // 3. Electron / IDE Helper disambiguation (Antigravity, Cursor, Codex, T3 Code, Windsurf)
        if lowerName.contains("helper") {
            let appPrefix: String = {
                if lowerName.contains("antigravity") { return "Antigravity" }
                if lowerName.contains("cursor") { return "Cursor" }
                if lowerName.contains("codex") { return "Codex" }
                if lowerName.contains("t3") { return "T3 Code" }
                if lowerName.contains("windsurf") { return "Windsurf" }
                return proc.agentKind?.shortName ?? proc.name
            }()
            if lowerCmd.contains("sidecar_sdk") { return ("\(appPrefix) Sidecar", nil) }
            if lowerCmd.contains("--type=gpu-process") { return ("\(appPrefix) GPU", nil) }
            if lowerCmd.contains("network.mojom") || lowerCmd.contains("service-sandbox-type=network") {
                return ("\(appPrefix) Network", nil)
            }
            if lowerCmd.contains("extensionhost") || lowerName.contains("plugin") {
                return ("\(appPrefix) Plugin", nil)
            }
            if lowerCmd.contains("--type=renderer") || lowerName.contains("renderer") {
                return ("\(appPrefix) Renderer", nil)
            }
            if lowerCmd.contains("--type=utility") {
                return ("\(appPrefix) Utility", nil)
            }
        }

        // 4. Generic runtimes executing dev servers, tests, AI proxies, or MCP servers
        if isGeneric {
            if lowerCmd.contains("claude-openai-proxy") {
                return ("claude-openai-proxy", proc.name)
            }
            if lowerCmd.contains("modelcontextprotocol") || lowerCmd.contains("mcp-server") || lowerCmd.contains("fastmcp") {
                if let mcpName = extractMCPServerName(from: proc.commandLine) {
                    return (mcpName, proc.name)
                }
                return ("mcp-server", proc.name)
            }
            let knownTasks: [(needle: String, label: String)] = [
                ("vitest", "vitest"),
                ("playwright", "playwright"),
                ("storybook", "storybook"),
                ("turbopack", "turbo"),
                ("jest", "jest"),
                ("pytest", "pytest"),
                ("uvicorn", "uvicorn"),
                ("gunicorn", "gunicorn"),
                ("fastapi", "fastapi"),
                ("flask", "flask"),
                ("django", "django"),
                ("rails", "rails"),
                ("webpack", "webpack"),
                ("esbuild", "esbuild"),
                ("next dev", "next"),
                ("/next ", "next"),
                (".bin/next", "next"),
                ("vite", "vite"),
                (".bin/tsc", "tsc"),
                ("eslint", "eslint"),
                ("ts-node", "ts-node"),
                ("tsx ", "tsx")
            ]
            if let hit = knownTasks.first(where: { lowerCmd.contains($0.needle) }) {
                return (hit.label, proc.name)
            }
        }

        // 5. Ollama with identified model
        if lowerName == "ollama", let model = proc.model, model.confidence != .unknown {
            return ("ollama · \(model.displayName)", nil)
        }

        return (proc.name, nil)
    }

    private func extractSSHRemoteHost(from arguments: [String]) -> String? {
        // Scan ssh args skipping flags (`-S <sock>`, `-o <opt>`, `-T`, etc.) to pick the host target.
        let flagsWithValue: Set<String> = ["-S", "-o", "-p", "-i", "-l", "-F", "-J", "-W", "-L", "-R", "-D", "-b", "-c", "-E"]
        var i = 1
        while i < arguments.count {
            let arg = arguments[i]
            if flagsWithValue.contains(arg) {
                i += 2
                continue
            }
            if arg.hasPrefix("-") {
                i += 1
                continue
            }
            if !arg.isEmpty && !arg.contains(" ") && !arg.contains("/") {
                return arg
            }
            break
        }
        return nil
    }

    private func extractMCPServerName(from commandLine: String) -> String? {
        for token in commandLine.split(separator: " ") {
            let s = String(token)
            if let range = s.range(of: "server-") {
                let tail = String(s[range.upperBound...])
                    .components(separatedBy: CharacterSet(charactersIn: "/@\"' "))
                    .first ?? ""
                if !tail.isEmpty { return "mcp-\(tail)" }
            }
            if let range = s.range(of: "mcp-server-") {
                let tail = String(s[range.upperBound...])
                    .components(separatedBy: CharacterSet(charactersIn: "/@\"' "))
                    .first ?? ""
                if !tail.isEmpty { return "mcp-\(tail)" }
            }
        }
        return nil
    }

    public func popoverDisplayName(for proc: MonitoredProcess) -> String {
        let base = smartBaseName(for: proc).name
        if let port = proc.listeningPorts.sorted(by: { $0.port < $1.port }).first {
            let lower = proc.name.lowercased()
            let genericNames: Set<String> = ["node", "python", "python3", "bun", "deno", "ruby", "go", "uvicorn", "gunicorn", "java"]
            if genericNames.contains(lower) || lower == "language_server" {
                return "\(base) :\(String(port.port))"
            }
        }
        return base
    }

    public func presentation(for proc: MonitoredProcess, namesByPID: [Int32: String]? = nil) -> ProcessPresentation {
        if let cached = currentDerived().presentationsByID[proc.identity] {
            return cached
        }
        return computePresentation(for: proc, namesByPID: namesByPID)
    }

    private func computePresentation(for proc: MonitoredProcess, namesByPID: [Int32: String]? = nil) -> ProcessPresentation {
        let smart = smartBaseName(for: proc)
        let primaryBase = smart.name

        let sortedPorts = proc.listeningPorts.sorted { $0.port < $1.port }
        let portBadge: String? = {
            guard let first = sortedPorts.first else { return nil }
            let extra = sortedPorts.count - 1
            return extra > 0 ? ":\(String(first.port)) +\(extra)" : ":\(String(first.port))"
        }()
        let project = cleanProjectLabel(for: proc)
        let modelLabel = proc.model.flatMap { $0.confidence != .unknown ? $0.displayName : nil }
        let harnessLabel = displayHarnessLabel(for: proc)
        let includeProject: Bool = {
            guard let project else { return false }
            return !primaryBase.lowercased().contains(project.lowercased())
        }()

        var titleParts: [String] = [primaryBase]
        if let portBadge { titleParts[0] += " \(portBadge)" }
        if includeProject, let project { titleParts.append(project) }
        let title = titleParts.joined(separator: " · ")

        var subParts: [String] = []
        if let hint = smart.runtimeHint {
            subParts.append(hint)
        }
        if proc.depthFromAgent > 1, proc.lineage.count >= 2 {
            let via = proc.lineage[proc.lineage.count - 2]
            if !via.isEmpty && via != proc.name {
                subParts.append("via \(via)")
            }
        }
        if let start = proc.startDate {
            let elapsed = Date().timeIntervalSince(start)
            if elapsed >= 60 {
                subParts.append(MetricFormat.uptime(since: start))
            }
        }
        if subParts.isEmpty {
            subParts.append("PID \(String(proc.pid))")
        }

        let causeTitle: String
        let causeSubtitle: String?
        if proc.role == .orphaned {
            causeTitle = proc.agentKind.map { $0.displayName } ?? "Unknown AI"
            causeSubtitle = modelLabel.map { "Exited · \($0)" } ?? "Exited"
        } else if let kind = proc.agentKind, kind != .unknownAI {
            causeTitle = kind.displayName
            if let hKind = proc.harnessKind, hKind != kind, let hName = proc.harnessName {
                causeSubtitle = "via \(hName)"
            } else if kind.isWorkspaceHarness {
                causeSubtitle = modelLabel ?? kind.categoryLabel
            } else {
                causeSubtitle = modelLabel ?? proc.hostAppName
            }
        } else {
            causeTitle = "Unknown AI"
            let lookup = namesByPID ?? processNamesByPID
            causeSubtitle = parentFallbackLabel(ppid: proc.ppid, namesByPID: lookup)
        }

        return ProcessPresentation(
            title: title,
            subtitle: subParts.joined(separator: " · "),
            causeTitle: causeTitle,
            causeSubtitle: causeSubtitle,
            harnessLabel: harnessLabel,
            portBadge: portBadge,
            projectLabel: project,
            modelLabel: modelLabel,
            isOrphaned: proc.role == .orphaned
        )
    }

    public func spawnerLabel(for proc: MonitoredProcess, namesByPID: [Int32: String]) -> String {
        switch proc.role {
        case .orphaned:
            if let kind = proc.agentKind {
                return "\(kind.displayName) (exited)"
            }
            return "Unknown AI (exited)"
        case .spawned:
            if let kind = proc.agentKind, kind != .unknownAI {
                if let hKind = proc.harnessKind, hKind != kind, let hName = proc.harnessName {
                    return "\(kind.displayName) · \(hName)"
                }
                return kind.displayName
            }
            return parentFallbackLabel(ppid: proc.ppid, namesByPID: namesByPID)
        case .agentCore:
            if let kind = proc.agentKind, kind != .unknownAI {
                if let hKind = proc.harnessKind, hKind != kind, let hName = proc.harnessName {
                    return "\(kind.displayName) · \(hName)"
                }
                if kind.isWorkspaceHarness || kind.isLocalInference {
                    return kind.categoryLabel
                }
            }
            if let host = proc.hostAppName, !host.isEmpty {
                return host
            }
            return parentFallbackLabel(ppid: proc.ppid, namesByPID: namesByPID)
        case .system:
            return parentFallbackLabel(ppid: proc.ppid, namesByPID: namesByPID)
        }
    }

    private func parentFallbackLabel(ppid: Int32, namesByPID: [Int32: String]) -> String {
        if let parentName = namesByPID[ppid], !parentName.isEmpty {
            return parentName
        }
        if ppid == 1 {
            return "launchd"
        }
        return "Unknown"
    }

    // MARK: - CPU Math & Pie Cross-Highlighting

    public func normalizedCPU(for proc: MonitoredProcess) -> Double {
        let cores = Double(max(1, snapshot.system.coreCount))
        return min(100, max(0, proc.cpuPercent / cores))
    }

    public func normalizedCPU(raw: Double) -> Double {
        let cores = Double(max(1, snapshot.system.coreCount))
        return min(100, max(0, raw / cores))
    }

    /// Total CPU percentage guaranteed consistent with pie slices.
    public var displayTotalCPUPercent: Double {
        let active = cpuPieSlices(mode: .processes, limit: 5)
            .filter { !$0.isIdle }
            .reduce(0.0) { $0 + $1.value }
        return min(100, max(snapshot.system.cpuTotalPercent, active))
    }

    /// Cross-highlight lookup: returns the donut slice ID corresponding to a given process under `mode`
    /// if present in either the CPU donut or the RAM donut.
    public func sliceID(for proc: MonitoredProcess, mode: PieChartMode, limit: Int = 5) -> String? {
        let candidate: String
        switch mode {
        case .processes:
            candidate = "proc-\(proc.pid)-\(proc.identity.startTimeSec)"
        case .agents:
            if let rootID = proc.agentRootIdentity,
               let branch = harnessTreeBranches.first(where: { b in
                   b.allSessions.contains { $0.rootIdentity == rootID }
               }) {
                candidate = "agent-\(branch.id)"
            } else {
                candidate = "agent-none"
            }
        case .models:
            if let model = proc.model, model.confidence != .unknown, !model.modelName.isEmpty {
                candidate = "model-\(model.modelName)"
            } else {
                candidate = "model-__unidentified_model__"
            }
        }
        if cpuPieSlices(mode: mode, limit: limit).contains(where: { $0.id == candidate }) {
            return candidate
        }
        if ramPieSlices(mode: mode, limit: limit).contains(where: { $0.id == candidate }) {
            return candidate
        }
        return nil
    }

    public func sliceMatches(sliceID: String, process: MonitoredProcess, mode: PieChartMode) -> Bool {
        switch mode {
        case .processes:
            return sliceID == "proc-\(process.pid)-\(process.identity.startTimeSec)"
        case .agents:
            guard let rootID = process.agentRootIdentity,
                  let branch = harnessTreeBranches.first(where: { b in
                      b.allSessions.contains { $0.rootIdentity == rootID }
                  }) else {
                return false
            }
            return sliceID == "agent-\(branch.id)"
        case .models:
            let modelKey = (process.model?.confidence != .unknown ? process.model?.modelName : nil) ?? "__unidentified_model__"
            return sliceID == "model-\(modelKey)"
        }
    }

    public func cpuPieSlices(mode: PieChartMode, limit: Int = 5) -> [CPUPieSlice] {
        let cores = Double(max(1, snapshot.system.coreCount))
        var result: [CPUPieSlice] = []

        switch mode {
        case .processes:
            let ranked = snapshot.aiProcesses
                .filter { $0.cpuPercent > 0.05 }
                .sorted { $0.cpuPercent > $1.cpuPercent }

            let topSliceProcs = Array(ranked.prefix(limit))
            var nameCounts: [String: Int] = [:]
            for p in topSliceProcs {
                nameCounts[p.name, default: 0] += 1
            }

            for (idx, proc) in topSliceProcs.enumerated() {
                var label = proc.name
                if (nameCounts[proc.name] ?? 0) > 1 {
                    if let port = proc.listeningPorts.first {
                        label = "\(proc.name) :\(String(port.port))"
                    } else if proc.commandLine.lowercased().contains("vitest") {
                        label = "\(proc.name) (vitest)"
                    } else if proc.commandLine.lowercased().contains("next") {
                        label = "\(proc.name) (next)"
                    } else if proc.commandLine.lowercased().contains("vite") {
                        label = "\(proc.name) (vite)"
                    } else if let kind = proc.agentKind {
                        label = "\(proc.name) (\(kind.shortName))"
                    } else if let proj = proc.cleanProjectLabel {
                        label = "\(proc.name) (\(proj))"
                    }
                }
                result.append(
                    CPUPieSlice(
                        id: "proc-\(proc.pid)-\(proc.identity.startTimeSec)",
                        label: label,
                        value: proc.cpuPercent / cores,
                        colorIndex: idx,
                        isOther: false,
                        isIdle: false
                    )
                )
            }
            let topSum = topSliceProcs.reduce(0.0) { $0 + ($1.cpuPercent / cores) }
            let restProcSum = ranked.dropFirst(limit).reduce(0.0) { $0 + ($1.cpuPercent / cores) }
            let sysTarget = max(snapshot.system.cpuTotalPercent, topSum + restProcSum)
            let other = max(restProcSum, sysTarget - topSum)
            if other > 0.25 {
                result.append(
                    CPUPieSlice(
                        id: "other",
                        label: "Other",
                        value: other,
                        colorIndex: 0,
                        isOther: true,
                        isIdle: false
                    )
                )
            }

        case .agents:
            let ranked = harnessTreeBranches.sorted { $0.totalCPUPercent > $1.totalCPUPercent }
            let top = Array(ranked.prefix(limit))
            for (idx, branch) in top.enumerated() {
                result.append(
                    CPUPieSlice(
                        id: "agent-\(branch.id)",
                        label: branch.primarySession.agentKind.shortName,
                        value: max(0.05, branch.totalCPUPercent / cores),
                        colorIndex: idx,
                        isOther: false,
                        isIdle: false
                    )
                )
            }
            let tailAI = ranked.dropFirst(limit).reduce(0.0) { $0 + ($1.totalCPUPercent / cores) }
            let nonAI = max(0, snapshot.system.cpuTotalPercent - snapshot.aiNormalizedCPUPercent)
            let other = nonAI + tailAI
            if other > 0.3 {
                result.append(
                    CPUPieSlice(
                        id: "other",
                        label: "Other",
                        value: other,
                        colorIndex: 0,
                        isOther: true,
                        isIdle: false
                    )
                )
            }

        case .models:
            let top = Array(modelGroups.prefix(limit))
            for (idx, group) in top.enumerated() {
                result.append(
                    CPUPieSlice(
                        id: "model-\(group.id)",
                        label: group.displayName,
                        value: max(0.05, group.totalCPUPercent / cores),
                        colorIndex: idx,
                        isOther: false,
                        isIdle: false
                    )
                )
            }
            let tailAI = modelGroups.dropFirst(limit).reduce(0.0) { $0 + ($1.totalCPUPercent / cores) }
            let nonAI = max(0, snapshot.system.cpuTotalPercent - snapshot.aiNormalizedCPUPercent)
            let other = nonAI + tailAI
            if other > 0.3 {
                result.append(
                    CPUPieSlice(
                        id: "other",
                        label: "Other",
                        value: other,
                        colorIndex: 0,
                        isOther: true,
                        isIdle: false
                    )
                )
            }
        }

        let used = result.reduce(0.0) { $0 + $1.value }
        let idle = max(0, 100.0 - used)
        if idle > 0.5 || result.isEmpty {
            result.append(
                CPUPieSlice(
                    id: "idle",
                    label: "Idle",
                    value: result.isEmpty ? 100 : idle,
                    colorIndex: 0,
                    isOther: false,
                    isIdle: true
                )
            )
        }
        return result
    }

    /// RAM distribution donut sharing the exact slice IDs with `cpuPieSlices` for unified cross-highlighting.
    public func ramPieSlices(mode: PieChartMode, limit: Int = 5) -> [CPUPieSlice] {
        let totalMem = max(1.0, Double(snapshot.system.totalMemoryBytes))
        let usedMem = Double(snapshot.system.usedMemoryBytes)
        var result: [CPUPieSlice] = []
        var attributedBytes: Double = 0

        switch mode {
        case .processes:
            let ranked = snapshot.aiProcesses
                .filter { $0.memoryBytes > 0 }
                .sorted { $0.memoryBytes > $1.memoryBytes }
            let top = Array(ranked.prefix(limit))
            for (idx, proc) in top.enumerated() {
                let b = Double(proc.memoryBytes)
                attributedBytes += b
                result.append(
                    CPUPieSlice(
                        id: "proc-\(proc.pid)-\(proc.identity.startTimeSec)",
                        label: proc.name,
                        value: max(0.25, (b / totalMem) * 100.0),
                        colorIndex: idx,
                        isOther: false,
                        isIdle: false,
                        formattedValue: MetricFormat.bytesCompact(proc.memoryBytes)
                    )
                )
            }
            let restAI = ranked.dropFirst(limit).reduce(0.0) { $0 + Double($1.memoryBytes) }
            let otherBytes = max(restAI, usedMem - attributedBytes)
            if otherBytes > 0 {
                result.append(
                    CPUPieSlice(
                        id: "other",
                        label: "Other",
                        value: (otherBytes / totalMem) * 100.0,
                        colorIndex: 0,
                        isOther: true,
                        isIdle: false,
                        formattedValue: MetricFormat.bytesCompact(UInt64(max(0, otherBytes)))
                    )
                )
            }

        case .agents:
            let ranked = harnessTreeBranches
                .sorted { $0.totalMemoryBytes > $1.totalMemoryBytes }
            for (idx, branch) in ranked.prefix(limit).enumerated() {
                let b = Double(branch.totalMemoryBytes)
                attributedBytes += b
                result.append(
                    CPUPieSlice(
                        id: "agent-\(branch.id)",
                        label: branch.primarySession.agentKind.shortName,
                        value: max(0.25, (b / totalMem) * 100.0),
                        colorIndex: idx,
                        isOther: false,
                        isIdle: false,
                        formattedValue: MetricFormat.bytesCompact(branch.totalMemoryBytes)
                    )
                )
            }
            let restAI = ranked.dropFirst(limit).reduce(0.0) { $0 + Double($1.totalMemoryBytes) }
            let otherBytes = max(restAI, usedMem - attributedBytes)
            if otherBytes > 0 {
                result.append(
                    CPUPieSlice(
                        id: "other",
                        label: "Other",
                        value: (otherBytes / totalMem) * 100.0,
                        colorIndex: 0,
                        isOther: true,
                        isIdle: false,
                        formattedValue: MetricFormat.bytesCompact(UInt64(max(0, otherBytes)))
                    )
                )
            }

        case .models:
            let ranked = modelGroups
                .sorted { $0.totalMemoryBytes > $1.totalMemoryBytes }
            for (idx, group) in ranked.prefix(limit).enumerated() {
                let b = Double(group.totalMemoryBytes)
                attributedBytes += b
                result.append(
                    CPUPieSlice(
                        id: "model-\(group.id)",
                        label: group.displayName,
                        value: max(0.25, (b / totalMem) * 100.0),
                        colorIndex: idx,
                        isOther: false,
                        isIdle: false,
                        formattedValue: MetricFormat.bytesCompact(group.totalMemoryBytes)
                    )
                )
            }
            let restAI = ranked.dropFirst(limit).reduce(0.0) { $0 + Double($1.totalMemoryBytes) }
            let otherBytes = max(restAI, usedMem - attributedBytes)
            if otherBytes > 0 {
                result.append(
                    CPUPieSlice(
                        id: "other",
                        label: "Other",
                        value: (otherBytes / totalMem) * 100.0,
                        colorIndex: 0,
                        isOther: true,
                        isIdle: false,
                        formattedValue: MetricFormat.bytesCompact(UInt64(max(0, otherBytes)))
                    )
                )
            }
        }

        let usedPct = result.reduce(0.0) { $0 + $1.value }
        let freePct = max(0, 100.0 - usedPct)
        if freePct > 0.5 || result.isEmpty {
            let freeBytes = snapshot.system.totalMemoryBytes > snapshot.system.usedMemoryBytes
                ? snapshot.system.totalMemoryBytes - snapshot.system.usedMemoryBytes
                : 0
            result.append(
                CPUPieSlice(
                    id: "idle",
                    label: "Free",
                    value: result.isEmpty ? 100 : freePct,
                    colorIndex: 0,
                    isOther: false,
                    isIdle: true,
                    formattedValue: MetricFormat.bytesCompact(freeBytes)
                )
            )
        }
        return result
    }

    /// Restrained 3-slice CPU donut for Overview: AI (blue), Mac Other (subtle neutral), Idle (track).
    public func overviewCPUDonutSlices() -> [CPUPieSlice] {
        let ai = min(100, max(0, snapshot.aiNormalizedCPUPercent))
        let total = max(displayTotalCPUPercent, ai)
        let other = max(0, total - ai)
        let idle = max(0, 100.0 - ai - other)
        var out: [CPUPieSlice] = []
        if ai > 0.05 {
            out.append(CPUPieSlice(id: "ai-cpu", label: "AI", value: max(0.8, ai), colorIndex: 0, isOther: false, isIdle: false, customColor: Palette.cpu))
        }
        if other > 0.2 {
            out.append(CPUPieSlice(id: "mac-cpu", label: "Mac", value: other, colorIndex: 0, isOther: true, isIdle: false))
        }
        out.append(CPUPieSlice(id: "idle-cpu", label: "Idle", value: max(0.5, idle), colorIndex: 0, isOther: false, isIdle: true))
        return out
    }

    /// Restrained 3-slice Memory donut for Overview: AI (green), Mac Other (subtle neutral), Free (track).
    public func overviewRAMDonutSlices() -> [CPUPieSlice] {
        let totalMem = max(1.0, Double(snapshot.system.totalMemoryBytes))
        let usedMem = Double(snapshot.system.usedMemoryBytes)
        let aiMem = min(usedMem, Double(snapshot.aiTotalMemoryBytes))
        let otherMem = max(0, usedMem - aiMem)
        let aiPct = (aiMem / totalMem) * 100.0
        let otherPct = (otherMem / totalMem) * 100.0
        let freePct = max(0, 100.0 - aiPct - otherPct)
        var out: [CPUPieSlice] = []
        if aiPct > 0.1 {
            out.append(CPUPieSlice(id: "ai-ram", label: "AI", value: max(1.0, aiPct), colorIndex: 0, isOther: false, isIdle: false, customColor: Palette.memory))
        }
        if otherPct > 0.2 {
            out.append(CPUPieSlice(id: "mac-ram", label: "Mac", value: otherPct, colorIndex: 0, isOther: true, isIdle: false))
        }
        out.append(CPUPieSlice(id: "free-ram", label: "Free", value: max(0.5, freePct), colorIndex: 0, isOther: false, isIdle: true))
        return out
    }

    public var selectedProcess: MonitoredProcess? {
        guard let id = selectedProcessID else { return nil }
        return snapshot.allProcesses.first { $0.identity == id }
    }

    // MARK: - Actions (Graceful Stop -> Escalate to Force Quit after 2s)

    public func stop(process: MonitoredProcess, includeChildren: Bool = false) {
        let shouldForce = forceKillReadyIdentities.contains(process.identity)
        if shouldForce {
            terminate(process: process, force: true, includeChildren: includeChildren)
            return
        }
        terminate(process: process, force: false, includeChildren: includeChildren)
    }

    public func terminate(process: MonitoredProcess, force: Bool = false, includeChildren: Bool = false) {
        let children = includeChildren ? descendants(of: process) : []
        if snapshot.isDemoData {
            if !children.isEmpty {
                showToast("Simulated \(force ? "force quit" : "stop") for \(process.name) + \(children.count) children")
            } else {
                showToast("Simulated \(force ? "force quit" : "stop") for \(process.name)")
            }
            if !force {
                markStoppingAndEscalate(process.identity, simulate: true)
            } else {
                forceKillReadyIdentities.remove(process.identity)
                stoppingIdentities.remove(process.identity)
            }
            return
        }

        let targets = children.map(\.pid) + [process.pid]
        let errors = ProcessController.terminatePIDs(targets, force: force)
        if errors.isEmpty {
            if children.isEmpty {
                showToast(force ? "Force quit \(process.name)" : "Stopping \(process.name)…")
            } else {
                showToast(force ? "Force quit \(process.name) + \(children.count) children" : "Stopping \(process.name) + \(children.count) children…")
            }
            if !force {
                markStoppingAndEscalate(process.identity, simulate: false)
            } else {
                stoppingIdentities.remove(process.identity)
                forceKillReadyIdentities.remove(process.identity)
            }
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                await self.refreshNow()
            }
        } else {
            lastError = errors.first?.localizedDescription
            showToast(errors.first?.localizedDescription ?? "Failed to stop \(process.name)")
        }
    }

    private func markStoppingAndEscalate(_ id: ProcessIdentity, simulate: Bool) {
        stoppingIdentities.insert(id)
        forceKillReadyIdentities.remove(id)
        escalationTasks[id]?.cancel()
        escalationTasks[id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            let stillAlive = self.snapshot.allProcesses.contains { $0.identity == id }
            self.stoppingIdentities.remove(id)
            if stillAlive || simulate {
                self.forceKillReadyIdentities.insert(id)
            }
        }
    }

    public func stopAllOrphans() {
        let orphans = snapshot.orphanedProcesses
        guard !orphans.isEmpty else { return }
        if snapshot.isDemoData {
            showToast("Simulated stop for \(orphans.count) orphaned process\(orphans.count == 1 ? "" : "es")")
            return
        }
        let errors = ProcessController.terminatePIDs(orphans.map(\.pid), force: false)
        if errors.isEmpty {
            showToast("Stopping \(orphans.count) orphaned process\(orphans.count == 1 ? "" : "es")…")
        } else {
            showToast(errors.first?.localizedDescription ?? "Failed to stop orphans")
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            await self.refreshNow()
        }
    }

    public func terminateSession(_ session: AgentSessionSummary, includeAgentCore: Bool, force: Bool = false) {
        if snapshot.isDemoData {
            showToast("Simulated stop for \(session.agentKind.displayName)")
            return
        }
        let errors = ProcessController.terminateSession(session, includeAgentCore: includeAgentCore, force: force)
        if errors.isEmpty {
            showToast("Stopped \(includeAgentCore ? session.agentKind.displayName : "spawned processes")")
        } else {
            showToast(errors.first?.localizedDescription ?? "Failed to stop processes")
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            await self.refreshNow()
        }
    }

    public func terminateBranch(_ branch: HarnessTreeBranch, includeHarness: Bool, force: Bool = false) {
        if snapshot.isDemoData {
            showToast("Simulated stop for \(branch.primarySession.agentKind.displayName)")
            return
        }
        var allErrors: [Error] = []
        // Stop nested agents (children first, then agent cores)
        for nested in branch.nestedAgentSessions {
            allErrors.append(contentsOf: ProcessController.terminateSession(nested, includeAgentCore: true, force: force))
        }
        // Stop primary harness children (and harness core if requested)
        allErrors.append(contentsOf: ProcessController.terminateSession(branch.primarySession, includeAgentCore: includeHarness, force: force))
        if allErrors.isEmpty {
            showToast("Stopped \(includeHarness ? branch.primarySession.agentKind.displayName : "agents & spawned processes")")
        } else {
            showToast(allErrors.first?.localizedDescription ?? "Failed to stop processes")
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            await self.refreshNow()
        }
    }

    public func revealInFinder(path: String) {
        guard !path.isEmpty else { return }
        guard FileManager.default.fileExists(atPath: path) else {
            showToast(snapshot.isDemoData ? "Demo path not on disk" : "Folder no longer exists")
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    public func openPortInBrowser(_ port: ListeningPort) {
        guard let url = URL(string: "http://127.0.0.1:\(port.port)") else { return }
        NSWorkspace.shared.open(url)
    }

    public func copyToClipboard(_ text: String, label: String = "Copied") {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        showToast(label)
    }

    public func terminateGroup(_ group: HarnessTreeGroup, includeHarnessCore: Bool, force: Bool = false) {
        if snapshot.isDemoData {
            showToast("Simulated stop for \(group.title)")
            return
        }
        var allErrors: [Error] = []
        for agent in group.agents {
            allErrors.append(contentsOf: ProcessController.terminateSession(agent, includeAgentCore: true, force: force))
        }
        if let primary = group.primarySession {
            allErrors.append(contentsOf: ProcessController.terminateSession(primary, includeAgentCore: includeHarnessCore, force: force))
        } else {
            let pids = group.serviceBuckets.flatMap(\.processes).map(\.pid)
            if !pids.isEmpty {
                allErrors.append(contentsOf: ProcessController.terminatePIDs(pids, force: force))
            }
        }
        if allErrors.isEmpty {
            showToast("Stopped \(includeHarnessCore ? group.title : "agents & services")")
        } else {
            showToast(allErrors.first?.localizedDescription ?? "Failed to stop processes")
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            await self.refreshNow()
        }
    }

    public func terminateBucket(_ bucket: HarnessServiceBucket, force: Bool = false) {
        if snapshot.isDemoData {
            showToast("Simulated stop for \(bucket.kind.title) (\(bucket.processes.count))")
            return
        }
        let errors = ProcessController.terminatePIDs(bucket.processes.map(\.pid), force: force)
        if errors.isEmpty {
            showToast("Stopped \(bucket.kind.title)")
        } else {
            showToast(errors.first?.localizedDescription ?? "Failed to stop \(bucket.kind.title)")
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            await self.refreshNow()
        }
    }

    /// Orders PIDs deepest-descendants-first and spawned-before-agentCore for clean tree termination.
    private func orderedPIDsForTermination(_ procs: [MonitoredProcess]) -> [Int32] {
        procs
            .sorted { lhs, rhs in
                if (lhs.role == .agentCore) != (rhs.role == .agentCore) {
                    return lhs.role != .agentCore
                }
                if lhs.depthFromAgent != rhs.depthFromAgent {
                    return lhs.depthFromAgent > rhs.depthFromAgent
                }
                return lhs.pid > rhs.pid
            }
            .map(\.pid)
    }

    /// Safely terminates an arbitrary collection of processes (demo-safe, descendant-ordered, with toast + refresh).
    public func terminateProcesses(_ procs: [MonitoredProcess], label: String, force: Bool = false) {
        guard !procs.isEmpty else { return }
        if snapshot.isDemoData {
            showToast("Simulated \(force ? "force quit" : "stop") for \(label) (\(procs.count))")
            return
        }
        let pids = orderedPIDsForTermination(procs)
        let errors = ProcessController.terminatePIDs(pids, force: force)
        if errors.isEmpty {
            showToast(force ? "Force quit \(label)" : "Stopping \(label)…")
        } else {
            lastError = errors.first?.localizedDescription
            showToast(errors.first?.localizedDescription ?? "Failed to stop \(label)")
        }
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            await self.refreshNow()
        }
    }

    public func freezeProcesses(_ procs: [MonitoredProcess], label: String) {
        guard !procs.isEmpty else { return }
        if snapshot.isDemoData {
            for p in procs { simulatedFrozenIdentities.insert(p.identity) }
            showToast("Frozen \(label) (demo)")
            return
        }
        let errors = ProcessController.suspendPIDs(procs.map(\.pid))
        showToast(errors.isEmpty ? "Frozen \(label)" : (errors.first?.localizedDescription ?? "Failed to freeze"))
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            await self.refreshNow()
        }
    }

    public func resumeProcesses(_ procs: [MonitoredProcess], label: String) {
        let frozen = procs.filter { isFrozen($0) }
        guard !frozen.isEmpty else { return }
        if snapshot.isDemoData {
            for p in frozen { simulatedFrozenIdentities.remove(p.identity) }
            showToast("Resumed \(label) (demo)")
            return
        }
        let errors = ProcessController.resumePIDs(frozen.map(\.pid))
        showToast(errors.isEmpty ? "Resumed \(label)" : (errors.first?.localizedDescription ?? "Failed to resume"))
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            await self.refreshNow()
        }
    }

    public func areAllFrozen(_ procs: [MonitoredProcess]) -> Bool {
        !procs.isEmpty && procs.allSatisfy { isFrozen($0) }
    }

    // MARK: - Inspector Drill-Down Stack

    public func inspect(_ target: InspectorTarget, pushToStack: Bool = false) {
        inspectorTransitionForward = true
        if pushToStack, let current = inspectorTarget, current != target {
            inspectorBackStack.append(current)
        } else if !pushToStack {
            inspectorBackStack.removeAll()
        }
        inspectorTarget = target
        if !showSidebar { showSidebar = true }
    }

    public func popInspector() {
        inspectorTransitionForward = false
        if let prev = inspectorBackStack.popLast() {
            inspectorTarget = prev
        } else {
            inspectorTarget = nil
        }
    }

    public func clearInspector() {
        inspectorTransitionForward = false
        inspectorBackStack.removeAll()
        inspectorTarget = nil
    }

    // MARK: - Multi-Select Bulk Controls

    public func toggleMultiSelect(_ id: ProcessIdentity) {
        if selectedProcessIDs.contains(id) {
            selectedProcessIDs.remove(id)
        } else {
            selectedProcessIDs.insert(id)
        }
    }

    public func clearMultiSelect() {
        selectedProcessIDs.removeAll()
    }

    public var selectedMultiProcesses: [MonitoredProcess] {
        guard !selectedProcessIDs.isEmpty else { return [] }
        return snapshot.aiProcesses.filter { selectedProcessIDs.contains($0.identity) }
    }

    public func stopSelectedProcesses() {
        let targets = selectedMultiProcesses
        guard !targets.isEmpty else { return }
        if snapshot.isDemoData {
            showToast("Simulated stop for \(targets.count) processes")
            selectedProcessIDs.removeAll()
            return
        }
        let errors = ProcessController.terminatePIDs(targets.map(\.pid), force: false)
        showToast(errors.isEmpty ? "Stopping \(targets.count) processes…" : (errors.first?.localizedDescription ?? "Failed to stop"))
        selectedProcessIDs.removeAll()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            await self.refreshNow()
        }
    }

    public func freezeSelectedProcesses() {
        let targets = selectedMultiProcesses
        guard !targets.isEmpty else { return }
        if snapshot.isDemoData {
            for t in targets { simulatedFrozenIdentities.insert(t.identity) }
            showToast("Frozen \(targets.count) processes (demo)")
            selectedProcessIDs.removeAll()
            return
        }
        let errors = ProcessController.suspendPIDs(targets.map(\.pid))
        showToast(errors.isEmpty ? "Frozen \(targets.count) processes" : (errors.first?.localizedDescription ?? "Failed to freeze"))
        selectedProcessIDs.removeAll()
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            await self.refreshNow()
        }
    }

    // MARK: - Freeze & Thaw (SIGSTOP / SIGCONT) & Quiet Mode

    public func isFrozen(_ proc: MonitoredProcess) -> Bool {
        proc.isSuspended || simulatedFrozenIdentities.contains(proc.identity)
    }

    public var frozenProcesses: [MonitoredProcess] {
        snapshot.aiProcesses.filter { isFrozen($0) }
    }

    public var frozenCount: Int {
        frozenProcesses.count
    }

    public func freeze(process: MonitoredProcess, includeChildren: Bool = false) {
        let children = includeChildren ? descendants(of: process) : []
        let allTargets = children + [process]
        if snapshot.isDemoData {
            for t in allTargets { simulatedFrozenIdentities.insert(t.identity) }
            appendActivityEvent(ActivityEvent(kind: .frozen, title: "\(process.name) frozen", detail: "Simulated", processIdentity: process.identity))
            showToast("Frozen \(process.name)")
            return
        }
        let errors = ProcessController.suspendPIDs(allTargets.map(\.pid))
        if errors.isEmpty {
            appendActivityEvent(ActivityEvent(kind: .frozen, title: "\(process.name) frozen", detail: "SIGSTOP", processIdentity: process.identity))
            showToast(children.isEmpty ? "Frozen \(process.name)" : "Frozen \(process.name) + \(children.count)")
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                await self.refreshNow()
            }
        } else {
            showToast(errors.first?.localizedDescription ?? "Failed to freeze \(process.name)")
        }
    }

    public func resume(process: MonitoredProcess, includeChildren: Bool = false) {
        let children = includeChildren ? descendants(of: process) : []
        let allTargets = [process] + children
        if snapshot.isDemoData {
            for t in allTargets { simulatedFrozenIdentities.remove(t.identity) }
            appendActivityEvent(ActivityEvent(kind: .resumed, title: "\(process.name) resumed", detail: "Simulated", processIdentity: process.identity))
            showToast("Resumed \(process.name)")
            return
        }
        let errors = ProcessController.resumePIDs(allTargets.map(\.pid))
        if errors.isEmpty {
            appendActivityEvent(ActivityEvent(kind: .resumed, title: "\(process.name) resumed", detail: "SIGCONT", processIdentity: process.identity))
            showToast("Resumed \(process.name)")
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                await self.refreshNow()
            }
        } else {
            showToast(errors.first?.localizedDescription ?? "Failed to resume \(process.name)")
        }
    }

    public func freezeHeavySpawned() {
        let heavy = snapshot.aiProcesses.filter {
            ($0.category == .buildAndTest || $0.category == .localLLM || ($0.role == .spawned && normalizedCPU(for: $0) >= 3.0)) &&
            !isFrozen($0)
        }
        guard !heavy.isEmpty else {
            showToast("No heavy spawned AI workloads to freeze")
            return
        }
        if snapshot.isDemoData {
            for p in heavy { simulatedFrozenIdentities.insert(p.identity) }
            showToast("Quiet Mode: Frozen \(heavy.count) heavy AI process\(heavy.count == 1 ? "" : "es")")
            return
        }
        let errors = ProcessController.suspendPIDs(heavy.map(\.pid))
        showToast(errors.isEmpty ? "Quiet Mode: Frozen \(heavy.count) heavy process\(heavy.count == 1 ? "" : "es")" : (errors.first?.localizedDescription ?? "Failed to freeze"))
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            await self.refreshNow()
        }
    }

    public func resumeAllFrozen() {
        let frozen = frozenProcesses
        guard !frozen.isEmpty else { return }
        if snapshot.isDemoData {
            simulatedFrozenIdentities.removeAll()
            showToast("Resumed \(frozen.count) frozen process\(frozen.count == 1 ? "" : "es")")
            return
        }
        let errors = ProcessController.resumePIDs(frozen.map(\.pid))
        showToast(errors.isEmpty ? "Resumed \(frozen.count) frozen process\(frozen.count == 1 ? "" : "es")" : (errors.first?.localizedDescription ?? "Failed to resume"))
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            await self.refreshNow()
        }
    }

    // MARK: - Host App Focus, Terminal & Diagnostic Export

    public func focusHostApp(for proc: MonitoredProcess) {
        let candidates = [proc.harnessName, proc.hostAppName, proc.agentKind?.displayName].compactMap { $0 }
        for name in candidates {
            if focusApp(named: name) { return }
        }
        showToast("Could not locate running host app")
    }

    @discardableResult
    public func focusApp(named name: String) -> Bool {
        let lower = name.lowercased()
        let running = NSWorkspace.shared.runningApplications
        if let match = running.first(where: { app in
            guard let loc = app.localizedName?.lowercased() else { return false }
            return loc == lower || loc.contains(lower) || lower.contains(loc)
        }) {
            match.activate(options: [.activateAllWindows])
            showToast("Focused \(match.localizedName ?? name)")
            return true
        }
        return false
    }

    public func openInTerminal(path: String) {
        guard !path.isEmpty else { return }
        guard FileManager.default.fileExists(atPath: path) else {
            showToast(snapshot.isDemoData ? "Demo path not on disk" : "Folder no longer exists")
            return
        }
        let url = URL(fileURLWithPath: path)
        if let termURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
            let config = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([url], withApplicationAt: termURL, configuration: config)
            showToast("Opened in Terminal")
        } else {
            revealInFinder(path: path)
        }
    }

    public func exportDiagnosticMarkdown() -> String {
        let sys = snapshot.system
        var lines: [String] = [
            "# WhatsUp Diagnostic Snapshot",
            "- **Chip:** \(sys.chipName) (\(sys.coreCount) cores)",
            "- **Total CPU:** \(MetricFormat.cpu(displayTotalCPUPercent)) (AI: \(MetricFormat.cpu(snapshot.aiNormalizedCPUPercent)))",
            "- **Memory:** \(MetricFormat.bytesCompact(sys.usedMemoryBytes)) / \(MetricFormat.bytesCompact(sys.totalMemoryBytes)) (AI: \(MetricFormat.bytesCompact(snapshot.aiTotalMemoryBytes)), Pressure: \(sys.memoryPressureLevel.label))",
            "- **AI Processes:** \(snapshot.aiProcesses.count) · **Active Agents:** \(snapshot.activeAgentCount) · **Ports:** \(snapshot.aiPorts.count) · **Orphans:** \(snapshot.orphanedProcesses.count)",
            "",
            "## Top AI Processes"
        ]
        for proc in snapshot.aiProcesses.sorted(by: { $0.memoryBytes > $1.memoryBytes }).prefix(12) {
            let info = presentation(for: proc)
            lines.append("- `\(info.title)` [\(proc.category.rawValue)] — \(MetricFormat.cpu(normalizedCPU(for: proc))) CPU, \(MetricFormat.bytesCompact(proc.memoryBytes)) RAM (\(info.causeTitle))")
        }
        return lines.joined(separator: "\n")
    }

    /// Resolves whether a scrollable optional column should be visible under the active `tablePreset`.
    public func isColumnVisibleInCurrentPreset(_ column: OptionalColumn) -> Bool {
        switch tablePreset {
        case .focused:
            return column == .agent
        case .developer:
            return column == .agent || column == .model || column == .port || column == .project
        case .full:
            return isColumnVisible(column)
        }
    }

    public func clearStatusToast() {
        messageClearTask?.cancel()
        withAnimation(Motion.resolved(Motion.snappy)) {
            statusMessage = nil
            statusAction = nil
        }
    }

    private func showToast(
        _ text: String,
        action: StatusToastAction? = nil,
        durationSeconds: Double = 2.8
    ) {
        withAnimation(Motion.resolved(Motion.snappy)) {
            statusMessage = text
            statusAction = action
        }
        messageClearTask?.cancel()
        messageClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(durationSeconds))
            if !Task.isCancelled {
                withAnimation(Motion.resolved(Motion.snappy)) {
                    self?.statusMessage = nil
                    self?.statusAction = nil
                }
            }
        }
    }
}
