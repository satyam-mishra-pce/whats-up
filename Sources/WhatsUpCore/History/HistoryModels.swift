import Foundation

/// Lightweight, serializable snapshot of a single AI process at a specific moment in history.
/// Never stores environment secrets or prompt contents.
public struct HistoricalProcessSample: Identifiable, Codable, Sendable, Hashable {
    public let id: String
    public let pid: Int32
    public let startTimeSec: UInt64
    public let startTimeUsec: UInt64
    public let name: String
    public let displayTitle: String
    public let category: ProcessCategory
    public let role: ProcessRole
    public let agentKind: AgentKind?
    public let harnessKind: AgentKind?
    public let harnessName: String?
    public let ownerLabel: String
    public let sessionName: String?
    public let paneIdentifier: String?
    public let hostAppName: String?
    public let modelName: String?
    public let projectName: String?
    public let workingDirectory: String?
    public let commandLine: String
    public let lineage: [String]
    public let ports: [UInt16]
    /// Normalized 0...100 CPU % relative to total machine core capacity.
    public let cpuPercent: Double
    /// Raw 1-core scale CPU % (Activity Monitor style).
    public let rawCPUPercent: Double
    public let memoryBytes: UInt64
    public let diskBytesPerSec: Double
    public let isSuspended: Bool

    public var processIdentity: ProcessIdentity {
        ProcessIdentity(pid: pid, startTimeSec: startTimeSec, startTimeUsec: startTimeUsec)
    }

    public var isOrphaned: Bool {
        role == .orphaned
    }

    public var fullAttributionLabel: String {
        var parts: [String] = []
        if let harness = harnessName, !harness.isEmpty {
            parts.append(harness)
        }
        if !ownerLabel.isEmpty && !parts.contains(ownerLabel) {
            parts.append(ownerLabel)
        }
        if parts.isEmpty {
            return isOrphaned ? "Orphaned AI" : "AI Process"
        }
        return parts.joined(separator: " · ")
    }

    public init(
        id: String,
        pid: Int32,
        startTimeSec: UInt64,
        startTimeUsec: UInt64,
        name: String,
        displayTitle: String,
        category: ProcessCategory,
        role: ProcessRole,
        agentKind: AgentKind?,
        harnessKind: AgentKind?,
        harnessName: String?,
        ownerLabel: String,
        sessionName: String? = nil,
        paneIdentifier: String? = nil,
        hostAppName: String? = nil,
        modelName: String? = nil,
        projectName: String? = nil,
        workingDirectory: String? = nil,
        commandLine: String,
        lineage: [String] = [],
        ports: [UInt16] = [],
        cpuPercent: Double,
        rawCPUPercent: Double,
        memoryBytes: UInt64,
        diskBytesPerSec: Double = 0,
        isSuspended: Bool = false
    ) {
        self.id = id
        self.pid = pid
        self.startTimeSec = startTimeSec
        self.startTimeUsec = startTimeUsec
        self.name = name
        self.displayTitle = displayTitle
        self.category = category
        self.role = role
        self.agentKind = agentKind
        self.harnessKind = harnessKind
        self.harnessName = harnessName
        self.ownerLabel = ownerLabel
        self.sessionName = sessionName
        self.paneIdentifier = paneIdentifier
        self.hostAppName = hostAppName
        self.modelName = modelName
        self.projectName = projectName
        self.workingDirectory = workingDirectory
        self.commandLine = commandLine
        self.lineage = lineage
        self.ports = ports
        self.cpuPercent = cpuPercent
        self.rawCPUPercent = rawCPUPercent
        self.memoryBytes = memoryBytes
        self.diskBytesPerSec = diskBytesPerSec
        self.isSuspended = isSuspended
    }
}

/// Rolled-up Harness / Agent / Local LLM / Orphan attribution bucket at a specific moment in history.
/// Guarantees zero double-counting across nested agents and spawned processes.
public struct HistoricalOwnerSample: Identifiable, Codable, Sendable, Hashable {
    public let id: String
    public let title: String
    public let kindLabel: String
    public let agentKind: AgentKind?
    public let hostAppName: String?
    public let isOrphanGroup: Bool
    public let agentNames: [String]
    public let modelNames: [String]
    public let projectNames: [String]
    /// Normalized 0...100 CPU % across all cores.
    public let cpuPercent: Double
    public let selfMemoryBytes: UInt64
    public let spawnedMemoryBytes: UInt64
    public let diskBytesPerSec: Double
    public let processCount: Int
    public let topProcessTitle: String?

    public var totalMemoryBytes: UInt64 {
        selfMemoryBytes &+ spawnedMemoryBytes
    }

    public init(
        id: String,
        title: String,
        kindLabel: String,
        agentKind: AgentKind? = nil,
        hostAppName: String? = nil,
        isOrphanGroup: Bool = false,
        agentNames: [String] = [],
        modelNames: [String] = [],
        projectNames: [String] = [],
        cpuPercent: Double,
        selfMemoryBytes: UInt64,
        spawnedMemoryBytes: UInt64,
        diskBytesPerSec: Double = 0,
        processCount: Int,
        topProcessTitle: String? = nil
    ) {
        self.id = id
        self.title = title
        self.kindLabel = kindLabel
        self.agentKind = agentKind
        self.hostAppName = hostAppName
        self.isOrphanGroup = isOrphanGroup
        self.agentNames = agentNames
        self.modelNames = modelNames
        self.projectNames = projectNames
        self.cpuPercent = cpuPercent
        self.selfMemoryBytes = selfMemoryBytes
        self.spawnedMemoryBytes = spawnedMemoryBytes
        self.diskBytesPerSec = diskBytesPerSec
        self.processCount = processCount
        self.topProcessTitle = topProcessTitle
    }
}

/// Serializable activity event captured alongside telemetry history.
public struct HistoricalActivityEvent: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let timestamp: Date
    public let kind: String
    public let title: String
    public let detail: String
    public let jumpTimestamp: Date?
    public let culpritProcessName: String?
    public let culpritProcessPID: Int32?

    public init(
        id: UUID = UUID(),
        timestamp: Date,
        kind: String,
        title: String,
        detail: String,
        jumpTimestamp: Date? = nil,
        culpritProcessName: String? = nil,
        culpritProcessPID: Int32? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.kind = kind
        self.title = title
        self.detail = detail
        self.jumpTimestamp = jumpTimestamp
        self.culpritProcessName = culpritProcessName
        self.culpritProcessPID = culpritProcessPID
    }
}

/// Self-contained saved telemetry archive (up to 30m) that can be exported to disk and reloaded later.
public struct SavedHistoryArchive: Identifiable, Codable, Sendable, Hashable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let id: UUID
    public let name: String
    public let note: String?
    public let savedAt: Date
    public let windowDurationSeconds: TimeInterval
    public let chipName: String
    public let coreCount: Int
    public let totalMemoryBytes: UInt64
    public let isDemoData: Bool
    public let points: [HistoryPoint]
    public let events: [HistoricalActivityEvent]

    public var startTimestamp: Date? { points.first?.timestamp }
    public var endTimestamp: Date? { points.last?.timestamp }

    public var coveredDurationSeconds: TimeInterval {
        guard let first = points.first?.timestamp, let last = points.last?.timestamp else { return 0 }
        return max(0, last.timeIntervalSince(first))
    }

    public init(
        schemaVersion: Int = SavedHistoryArchive.currentSchemaVersion,
        id: UUID = UUID(),
        name: String,
        note: String? = nil,
        savedAt: Date = Date(),
        windowDurationSeconds: TimeInterval,
        chipName: String,
        coreCount: Int,
        totalMemoryBytes: UInt64,
        isDemoData: Bool = false,
        points: [HistoryPoint],
        events: [HistoricalActivityEvent] = []
    ) {
        self.schemaVersion = schemaVersion
        self.id = id
        self.name = name
        self.note = note
        self.savedAt = savedAt
        self.windowDurationSeconds = windowDurationSeconds
        self.chipName = chipName
        self.coreCount = coreCount
        self.totalMemoryBytes = totalMemoryBytes
        self.isDemoData = isDemoData
        self.points = points
        self.events = events
    }
}

/// Lightweight metadata entry for browsing saved history snapshots in the library without loading full payloads.
public struct SavedHistorySummary: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let fileName: String
    public let name: String
    public let note: String?
    public let savedAt: Date
    public let startTimestamp: Date?
    public let endTimestamp: Date?
    public let sampleCount: Int
    public let peakAICPUPercent: Double
    public let peakAIRAMBytes: UInt64
    public let topCulpritSummary: String?
    public let isDemoData: Bool

    public var coveredDurationSeconds: TimeInterval {
        guard let s = startTimestamp, let e = endTimestamp else { return 0 }
        return max(0, e.timeIntervalSince(s))
    }

    public init(
        id: UUID,
        fileName: String,
        name: String,
        note: String? = nil,
        savedAt: Date,
        startTimestamp: Date?,
        endTimestamp: Date?,
        sampleCount: Int,
        peakAICPUPercent: Double,
        peakAIRAMBytes: UInt64,
        topCulpritSummary: String? = nil,
        isDemoData: Bool = false
    ) {
        self.id = id
        self.fileName = fileName
        self.name = name
        self.note = note
        self.savedAt = savedAt
        self.startTimestamp = startTimestamp
        self.endTimestamp = endTimestamp
        self.sampleCount = sampleCount
        self.peakAICPUPercent = peakAICPUPercent
        self.peakAIRAMBytes = peakAIRAMBytes
        self.topCulpritSummary = topCulpritSummary
        self.isDemoData = isDemoData
    }

    public static func from(archive: SavedHistoryArchive, fileName: String) -> SavedHistorySummary {
        let peakCPU = archive.points.max(by: { $0.aiTotalCPUPercent < $1.aiTotalCPUPercent })
        let peakRAM = archive.points.max(by: { $0.aiTotalMemoryBytes < $1.aiTotalMemoryBytes })
        let culprit: String? = {
            if let owner = peakCPU?.owners.first {
                if let proc = owner.topProcessTitle, !proc.isEmpty, proc != owner.title {
                    return "\(owner.title) · \(proc)"
                }
                return owner.title
            }
            if let agent = peakCPU?.topCulpritAgent, let name = peakCPU?.topCulpritName {
                return "\(agent) · \(name)"
            }
            return peakCPU?.topCulpritName ?? peakRAM?.owners.first?.title
        }()
        return SavedHistorySummary(
            id: archive.id,
            fileName: fileName,
            name: archive.name,
            note: archive.note,
            savedAt: archive.savedAt,
            startTimestamp: archive.startTimestamp,
            endTimestamp: archive.endTimestamp,
            sampleCount: archive.points.count,
            peakAICPUPercent: peakCPU?.aiTotalCPUPercent ?? 0,
            peakAIRAMBytes: peakRAM?.aiTotalMemoryBytes ?? 0,
            topCulpritSummary: culprit,
            isDemoData: archive.isDemoData
        )
    }
}
