import Foundation

public struct WatchdogConfig: Equatable, Sendable {
    public var orphanAlertEnabled: Bool
    public var orphanGraceSeconds: TimeInterval
    public var autoCleanIdleOrphans: Bool
    public var runawayCPUEnabled: Bool
    public var runawayCPUThresholdPercent: Double
    public var runawaySustainSeconds: TimeInterval
    public var runawayCooldownSeconds: TimeInterval

    public init(
        orphanAlertEnabled: Bool = false,
        orphanGraceSeconds: TimeInterval = 300,
        autoCleanIdleOrphans: Bool = false,
        runawayCPUEnabled: Bool = true,
        runawayCPUThresholdPercent: Double = 60,
        runawaySustainSeconds: TimeInterval = 300,
        runawayCooldownSeconds: TimeInterval = 600
    ) {
        self.orphanAlertEnabled = orphanAlertEnabled
        self.orphanGraceSeconds = orphanGraceSeconds
        self.autoCleanIdleOrphans = autoCleanIdleOrphans
        self.runawayCPUEnabled = runawayCPUEnabled
        self.runawayCPUThresholdPercent = runawayCPUThresholdPercent
        self.runawaySustainSeconds = runawaySustainSeconds
        self.runawayCooldownSeconds = runawayCooldownSeconds
    }
}

/// Captures the exact spike moment and top culprit of a sustained runaway AI CPU episode
/// so clicking an alert jumps straight to that spike in the 30-minute History timeline.
public struct RunawayCPUAlert: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public let aiCPUPercent: Double
    public let peakCPUPercent: Double
    public let startedAt: Date
    public let spikeTimestamp: Date
    public let triggeredAt: Date
    public let sustainedSeconds: TimeInterval
    public let thresholdPercent: Double
    public let topProcessName: String?
    public let topProcessPID: Int32?
    public let topOwnerName: String?

    public init(
        id: UUID = UUID(),
        aiCPUPercent: Double,
        peakCPUPercent: Double,
        startedAt: Date,
        spikeTimestamp: Date,
        triggeredAt: Date,
        sustainedSeconds: TimeInterval,
        thresholdPercent: Double,
        topProcessName: String?,
        topProcessPID: Int32? = nil,
        topOwnerName: String? = nil
    ) {
        self.id = id
        self.aiCPUPercent = aiCPUPercent
        self.peakCPUPercent = peakCPUPercent
        self.startedAt = startedAt
        self.spikeTimestamp = spikeTimestamp
        self.triggeredAt = triggeredAt
        self.sustainedSeconds = sustainedSeconds
        self.thresholdPercent = thresholdPercent
        self.topProcessName = topProcessName
        self.topProcessPID = topProcessPID
        self.topOwnerName = topOwnerName
    }

    /// Equatable ignoring random `id` when comparing deterministic watchdog outputs.
    public static func == (lhs: RunawayCPUAlert, rhs: RunawayCPUAlert) -> Bool {
        lhs.aiCPUPercent == rhs.aiCPUPercent &&
            lhs.peakCPUPercent == rhs.peakCPUPercent &&
            lhs.startedAt == rhs.startedAt &&
            lhs.spikeTimestamp == rhs.spikeTimestamp &&
            lhs.triggeredAt == rhs.triggeredAt &&
            lhs.sustainedSeconds == rhs.sustainedSeconds &&
            lhs.thresholdPercent == rhs.thresholdPercent &&
            lhs.topProcessName == rhs.topProcessName &&
            lhs.topProcessPID == rhs.topProcessPID &&
            lhs.topOwnerName == rhs.topOwnerName
    }
}

public enum WatchdogAction: Equatable, Sendable {
    case notifyOrphans([MonitoredProcess])
    case autoCleanOrphans([MonitoredProcess])
    case notifyRunawayCPU(RunawayCPUAlert)
}

/// Serializable deep-link payload embedded in local notifications so clicking an alert
/// opens WhatsUp straight to the offending spike in History (or orphan process).
public enum WatchdogNotificationRoute: Equatable, Hashable, Sendable {
    public static let runawayCategoryIdentifier = "WHATSUP_RUNAWAY_CPU"
    public static let orphanCategoryIdentifier = "WHATSUP_ORPHAN_GUARD"
    public static let inspectHistoryActionIdentifier = "WHATSUP_INSPECT_HISTORY"

    case runawayCPU(
        spikeTimestamp: Date,
        alertTimestamp: Date,
        sustainedSeconds: TimeInterval,
        peakCPUPercent: Double,
        topProcessName: String?,
        topProcessPID: Int32?,
        topOwnerName: String?
    )
    case orphan(
        timestamp: Date,
        processName: String?,
        processPID: Int32?
    )

    public func toUserInfo() -> [String: String] {
        switch self {
        case let .runawayCPU(spikeTimestamp, alertTimestamp, sustainedSeconds, peakCPUPercent, topProcessName, topProcessPID, topOwnerName):
            var dict: [String: String] = [
                "kind": "runaway_cpu",
                "spikeTs": String(spikeTimestamp.timeIntervalSince1970),
                "alertTs": String(alertTimestamp.timeIntervalSince1970),
                "sustainedSec": String(sustainedSeconds),
                "peakCPU": String(peakCPUPercent)
            ]
            if let topProcessName, !topProcessName.isEmpty { dict["procName"] = topProcessName }
            if let topProcessPID { dict["procPID"] = String(topProcessPID) }
            if let topOwnerName, !topOwnerName.isEmpty { dict["ownerName"] = topOwnerName }
            return dict

        case let .orphan(timestamp, processName, processPID):
            var dict: [String: String] = [
                "kind": "orphan",
                "ts": String(timestamp.timeIntervalSince1970)
            ]
            if let processName, !processName.isEmpty { dict["procName"] = processName }
            if let processPID { dict["procPID"] = String(processPID) }
            return dict
        }
    }

    public static func from(userInfo: [AnyHashable: Any]) -> WatchdogNotificationRoute? {
        func str(_ key: String) -> String? {
            userInfo[key] as? String
        }
        func dbl(_ key: String) -> Double? {
            if let d = userInfo[key] as? Double { return d }
            if let s = str(key) { return Double(s) }
            return nil
        }
        func pidVal(_ key: String) -> Int32? {
            if let n = userInfo[key] as? Int32 { return n }
            if let n = userInfo[key] as? Int { return Int32(n) }
            if let s = str(key) { return Int32(s) }
            return nil
        }

        switch str("kind") {
        case "runaway_cpu":
            guard let spikeSec = dbl("spikeTs") else { return nil }
            let alertSec = dbl("alertTs") ?? spikeSec
            let sustained = dbl("sustainedSec") ?? 300
            let peak = dbl("peakCPU") ?? 0
            return .runawayCPU(
                spikeTimestamp: Date(timeIntervalSince1970: spikeSec),
                alertTimestamp: Date(timeIntervalSince1970: alertSec),
                sustainedSeconds: sustained,
                peakCPUPercent: peak,
                topProcessName: str("procName"),
                topProcessPID: pidVal("procPID"),
                topOwnerName: str("ownerName")
            )
        case "orphan":
            guard let tsSec = dbl("ts") else { return nil }
            return .orphan(
                timestamp: Date(timeIntervalSince1970: tsSec),
                processName: str("procName"),
                processPID: pidVal("procPID")
            )
        default:
            return nil
        }
    }
}

/// Stateful, pure evaluator for Orphan Guard and Runaway AI CPU Guard.
/// Tracks persistence windows, captures exact peak spike timestamps for History deep-linking,
/// deduplicates per-process alerts, and enforces cooldowns.
public final class WatchdogEngine: @unchecked Sendable {
    private var orphanFirstSeen: [ProcessIdentity: Date] = [:]
    private var alertedOrphans: Set<ProcessIdentity> = []
    private var autoCleanedOrphans: Set<ProcessIdentity> = []
    private var highCPUStartedAt: Date?
    private var highCPUPeakPercent: Double = 0
    private var highCPUPeakTimestamp: Date?
    private var highCPUPeakProcessName: String?
    private var highCPUPeakProcessPID: Int32?
    private var highCPUPeakOwnerName: String?
    private var lastRunawayAlertAt: Date?

    public init() {}

    public func reset() {
        orphanFirstSeen.removeAll()
        alertedOrphans.removeAll()
        autoCleanedOrphans.removeAll()
        clearRunawayTracking()
        lastRunawayAlertAt = nil
    }

    private func clearRunawayTracking() {
        highCPUStartedAt = nil
        highCPUPeakPercent = 0
        highCPUPeakTimestamp = nil
        highCPUPeakProcessName = nil
        highCPUPeakProcessPID = nil
        highCPUPeakOwnerName = nil
    }

    public func evaluate(
        snapshot: MonitorSnapshot,
        config: WatchdogConfig,
        now: Date = Date()
    ) -> [WatchdogAction] {
        var actions: [WatchdogAction] = []

        // 1. Orphan tracking & grace period evaluation
        let liveOrphans = snapshot.orphanedProcesses
        let liveOrphanIDs = Set(liveOrphans.map(\.identity))
        orphanFirstSeen = orphanFirstSeen.filter { liveOrphanIDs.contains($0.key) }
        alertedOrphans = alertedOrphans.filter { liveOrphanIDs.contains($0) }
        autoCleanedOrphans = autoCleanedOrphans.filter { liveOrphanIDs.contains($0) }

        let grace = max(1, config.orphanGraceSeconds)
        let cores = Double(max(1, snapshot.system.coreCount))
        var toNotify: [MonitoredProcess] = []
        var toAutoClean: [MonitoredProcess] = []

        for orphan in liveOrphans {
            let firstSeen = orphanFirstSeen[orphan.identity] ?? now
            if orphanFirstSeen[orphan.identity] == nil {
                orphanFirstSeen[orphan.identity] = now
            }
            let elapsed = now.timeIntervalSince(firstSeen)
            guard elapsed >= grace else { continue }

            let normCPU = orphan.cpuPercent / cores
            let isIdle = normCPU < 1.0 && !orphan.isSuspended

            if config.autoCleanIdleOrphans && !snapshot.isDemoData && isIdle && !autoCleanedOrphans.contains(orphan.identity) {
                autoCleanedOrphans.insert(orphan.identity)
                alertedOrphans.insert(orphan.identity)
                toAutoClean.append(orphan)
            } else if config.orphanAlertEnabled && !alertedOrphans.contains(orphan.identity) {
                alertedOrphans.insert(orphan.identity)
                toNotify.append(orphan)
            }
        }

        if !toAutoClean.isEmpty {
            actions.append(.autoCleanOrphans(toAutoClean))
        }
        if !toNotify.isEmpty {
            actions.append(.notifyOrphans(toNotify))
        }

        // 2. Sustained Runaway AI CPU Guard (quiet by default: 5 minutes sustained)
        if config.runawayCPUEnabled {
            let aiCPU = snapshot.aiNormalizedCPUPercent
            if aiCPU >= config.runawayCPUThresholdPercent {
                let topProc = snapshot.aiProcesses.max(by: { $0.cpuPercent < $1.cpuPercent })
                let topOwner = topProc?.harnessName ?? topProc?.agentKind?.displayName

                if highCPUStartedAt == nil {
                    highCPUStartedAt = now
                    highCPUPeakPercent = aiCPU
                    highCPUPeakTimestamp = now
                    highCPUPeakProcessName = topProc?.name
                    highCPUPeakProcessPID = topProc?.pid
                    highCPUPeakOwnerName = topOwner
                } else if aiCPU > highCPUPeakPercent {
                    highCPUPeakPercent = aiCPU
                    highCPUPeakTimestamp = now
                    highCPUPeakProcessName = topProc?.name
                    highCPUPeakProcessPID = topProc?.pid
                    highCPUPeakOwnerName = topOwner
                }

                if let started = highCPUStartedAt,
                   now.timeIntervalSince(started) >= max(0, config.runawaySustainSeconds) {
                    let cooledDown = lastRunawayAlertAt.map { now.timeIntervalSince($0) >= config.runawayCooldownSeconds } ?? true
                    if cooledDown {
                        lastRunawayAlertAt = now
                        let alert = RunawayCPUAlert(
                            aiCPUPercent: aiCPU,
                            peakCPUPercent: max(aiCPU, highCPUPeakPercent),
                            startedAt: started,
                            spikeTimestamp: highCPUPeakTimestamp ?? now,
                            triggeredAt: now,
                            sustainedSeconds: now.timeIntervalSince(started),
                            thresholdPercent: config.runawayCPUThresholdPercent,
                            topProcessName: highCPUPeakProcessName ?? topProc?.name,
                            topProcessPID: highCPUPeakProcessPID ?? topProc?.pid,
                            topOwnerName: highCPUPeakOwnerName ?? topOwner
                        )
                        actions.append(.notifyRunawayCPU(alert))
                        // Reset peak window so any subsequent post-cooldown alert targets the new spike
                        highCPUPeakPercent = aiCPU
                        highCPUPeakTimestamp = now
                        highCPUPeakProcessName = topProc?.name
                        highCPUPeakProcessPID = topProc?.pid
                        highCPUPeakOwnerName = topOwner
                    }
                }
            } else {
                clearRunawayTracking()
            }
        } else {
            clearRunawayTracking()
        }

        return actions
    }
}
