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
        runawayCPUEnabled: Bool = false,
        runawayCPUThresholdPercent: Double = 60,
        runawaySustainSeconds: TimeInterval = 20,
        runawayCooldownSeconds: TimeInterval = 300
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

public enum WatchdogAction: Equatable, Sendable {
    case notifyOrphans([MonitoredProcess])
    case autoCleanOrphans([MonitoredProcess])
    case notifyRunawayCPU(aiCPUPercent: Double, topProcessName: String?)
}

/// Stateful, pure evaluator for Orphan Guard and Runaway AI CPU Guard.
/// Tracks persistence windows, deduplicates per-process alerts, and enforces cooldowns.
public final class WatchdogEngine: @unchecked Sendable {
    private var orphanFirstSeen: [ProcessIdentity: Date] = [:]
    private var alertedOrphans: Set<ProcessIdentity> = []
    private var autoCleanedOrphans: Set<ProcessIdentity> = []
    private var highCPUStartedAt: Date?
    private var lastRunawayAlertAt: Date?

    public init() {}

    public func reset() {
        orphanFirstSeen.removeAll()
        alertedOrphans.removeAll()
        autoCleanedOrphans.removeAll()
        highCPUStartedAt = nil
        lastRunawayAlertAt = nil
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

        // 2. Sustained Runaway AI CPU Guard
        if config.runawayCPUEnabled {
            let aiCPU = snapshot.aiNormalizedCPUPercent
            if aiCPU >= config.runawayCPUThresholdPercent {
                if highCPUStartedAt == nil {
                    highCPUStartedAt = now
                }
                if let started = highCPUStartedAt,
                   now.timeIntervalSince(started) >= max(0, config.runawaySustainSeconds) {
                    let cooledDown = lastRunawayAlertAt.map { now.timeIntervalSince($0) >= config.runawayCooldownSeconds } ?? true
                    if cooledDown {
                        lastRunawayAlertAt = now
                        let topProc = snapshot.aiProcesses.max(by: { $0.cpuPercent < $1.cpuPercent })
                        actions.append(.notifyRunawayCPU(aiCPUPercent: aiCPU, topProcessName: topProc?.name))
                    }
                }
            } else {
                highCPUStartedAt = nil
            }
        } else {
            highCPUStartedAt = nil
        }

        return actions
    }
}
