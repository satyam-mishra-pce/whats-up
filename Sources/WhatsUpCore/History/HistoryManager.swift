import Foundation

// MARK: - History Point Builder

public enum HistoryPointBuilder {
    /// Captures a rich, self-contained `HistoryPoint` from a `MonitorSnapshot`, including rolled-up
    /// Harness / Agent / Local LLM / Orphan attribution and top contributing processes.
    public static func build(
        from snapshot: MonitorSnapshot,
        timestampOverride: Date? = nil,
        maxProcesses: Int = 28,
        titleResolver: ((MonitoredProcess) -> String)? = nil
    ) -> HistoryPoint {
        let cores = Double(max(1, snapshot.system.coreCount))
        let aiProcs = snapshot.aiProcesses
        let ts = timestampOverride ?? snapshot.timestamp

        let resolveTitle: (MonitoredProcess) -> String = { proc in
            if let titleResolver {
                return titleResolver(proc)
            }
            return defaultDisplayTitle(for: proc)
        }

        // Build top contributing process samples (union of highest CPU, highest RAM, and all orphans)
        let sortedByImpact = aiProcs.sorted { lhs, rhs in
            let lScore = impactScore(lhs, cores: cores)
            let rScore = impactScore(rhs, cores: cores)
            if abs(lScore - rScore) > 0.001 { return lScore > rScore }
            return lhs.pid < rhs.pid
        }

        var selectedIDs = Set<ProcessIdentity>()
        var selectedProcs: [MonitoredProcess] = []
        selectedProcs.reserveCapacity(min(aiProcs.count, maxProcesses))

        // Guarantee all orphans and top CPU/RAM processes are retained
        for proc in aiProcs where proc.role == .orphaned {
            if selectedIDs.insert(proc.identity).inserted {
                selectedProcs.append(proc)
            }
        }
        for proc in aiProcs.sorted(by: { $0.cpuPercent > $1.cpuPercent }).prefix(10) {
            if selectedProcs.count >= maxProcesses { break }
            if selectedIDs.insert(proc.identity).inserted {
                selectedProcs.append(proc)
            }
        }
        for proc in aiProcs.sorted(by: { $0.memoryBytes > $1.memoryBytes }).prefix(10) {
            if selectedProcs.count >= maxProcesses { break }
            if selectedIDs.insert(proc.identity).inserted {
                selectedProcs.append(proc)
            }
        }
        for proc in sortedByImpact {
            if selectedProcs.count >= maxProcesses { break }
            if selectedIDs.insert(proc.identity).inserted {
                selectedProcs.append(proc)
            }
        }

        selectedProcs.sort { lhs, rhs in
            let lCPU = lhs.cpuPercent / cores
            let rCPU = rhs.cpuPercent / cores
            if abs(lCPU - rCPU) > 0.25 { return lCPU > rCPU }
            if lhs.memoryBytes != rhs.memoryBytes { return lhs.memoryBytes > rhs.memoryBytes }
            return lhs.pid < rhs.pid
        }

        let processSamples: [HistoricalProcessSample] = selectedProcs.map { proc in
            let normCPU = min(100, max(0, proc.cpuPercent / cores))
            let title = resolveTitle(proc)
            let owner = ownerLabel(for: proc)
            let cleanModel: String? = {
                guard let m = proc.model, m.confidence != .unknown, !m.modelName.isEmpty else { return nil }
                return m.displayName
            }()
            let cleanProject: String? = {
                let dir = proc.workingDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !dir.isEmpty, dir != "/", dir != "." else { return nil }
                let comps = URL(fileURLWithPath: dir).pathComponents
                if comps.count == 3 && comps[1] == "Users" { return nil }
                let p = proc.projectName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !p.isEmpty, p != "/", p != "." else { return nil }
                return p
            }()
            let cleanCmd: String = {
                let raw = proc.commandLine
                if raw.count <= 240 { return raw }
                return String(raw.prefix(237)) + "…"
            }()
            return HistoricalProcessSample(
                id: "\(proc.pid)-\(proc.identity.startTimeSec)",
                pid: proc.pid,
                startTimeSec: proc.identity.startTimeSec,
                startTimeUsec: proc.identity.startTimeUsec,
                name: proc.name,
                displayTitle: title,
                category: proc.category,
                role: proc.role,
                agentKind: proc.agentKind,
                harnessKind: proc.harnessKind,
                harnessName: proc.harnessName,
                ownerLabel: owner,
                sessionName: proc.sessionName,
                paneIdentifier: proc.paneIdentifier,
                hostAppName: proc.hostAppName,
                modelName: cleanModel,
                projectName: cleanProject,
                workingDirectory: proc.workingDirectory.isEmpty ? nil : proc.workingDirectory,
                commandLine: cleanCmd,
                lineage: proc.lineage,
                ports: proc.listeningPorts.map(\.port).sorted(),
                cpuPercent: normCPU,
                rawCPUPercent: proc.cpuPercent,
                memoryBytes: proc.memoryBytes,
                diskBytesPerSec: proc.diskTotalBytesPerSec,
                isSuspended: proc.isSuspended
            )
        }

        // Build rolled-up owner buckets (Harnesses / Local LLMs / Standalone Agents / Orphans / Background AI)
        // Strictly partition every AI process into exactly one owner bucket -> zero double-counting!
        let owners = buildOwners(from: aiProcs, cores: cores, resolveTitle: resolveTitle)

        let topProc = aiProcs.max(by: { $0.cpuPercent < $1.cpuPercent })
        let topTitle = topProc.map { resolveTitle($0) }
        let topAgent = topProc?.harnessName ?? topProc?.agentKind?.shortName

        return HistoryPoint(
            timestamp: ts,
            systemCPUPercent: snapshot.system.cpuTotalPercent,
            aiSelfCPUPercent: min(100, snapshot.aiSelfCPUPercent / cores),
            aiSpawnedCPUPercent: min(100, snapshot.aiSpawnedCPUPercent / cores),
            systemUsedMemoryBytes: snapshot.system.usedMemoryBytes,
            systemTotalMemoryBytes: snapshot.system.totalMemoryBytes,
            aiSelfMemoryBytes: snapshot.aiSelfMemoryBytes,
            aiSpawnedMemoryBytes: snapshot.aiSpawnedMemoryBytes,
            swapUsedBytes: snapshot.system.swapUsedBytes,
            memoryPressureLevel: snapshot.system.memoryPressureLevel,
            thermalLevel: snapshot.system.thermalLevel,
            aiDiskBytesPerSec: snapshot.aiTotalDiskBytesPerSec,
            topCulpritName: topTitle,
            topCulpritAgent: topAgent,
            gpuUtilizationPercent: snapshot.system.gpuUtilizationPercent,
            activeAgentCount: snapshot.activeAgentCount,
            aiProcessCount: aiProcs.count,
            orphanCount: snapshot.orphanedProcesses.count,
            owners: owners,
            processes: processSamples
        )
    }

    private static func buildOwners(
        from aiProcs: [MonitoredProcess],
        cores: Double,
        resolveTitle: (MonitoredProcess) -> String
    ) -> [HistoricalOwnerSample] {
        struct Bucket {
            let id: String
            let title: String
            let kindLabel: String
            let agentKind: AgentKind?
            let hostAppName: String?
            let isOrphanGroup: Bool
            var procs: [MonitoredProcess] = []
        }

        var buckets: [String: Bucket] = [:]
        var order: [String] = []

        for proc in aiProcs {
            let key: String
            let title: String
            let kindLabel: String
            let agentKind: AgentKind?
            let hostAppName: String?
            let isOrphan: Bool

            if proc.role == .orphaned {
                let origin = proc.agentKind?.displayName ?? "AI"
                key = "orphan:\(proc.agentKind?.rawValue ?? "unknown")"
                title = "\(origin) (Exited)"
                kindLabel = "Orphan"
                agentKind = proc.agentKind
                hostAppName = proc.hostAppName
                isOrphan = true
            } else if let hk = proc.harnessKind, hk.isWorkspaceHarness {
                key = "harness:\(hk.rawValue)"
                title = proc.harnessName ?? hk.displayName
                kindLabel = hk.categoryLabel
                agentKind = hk
                hostAppName = nil
                isOrphan = false
            } else if let ak = proc.agentKind, ak.isWorkspaceHarness || ak.isLocalInference {
                key = "harness:\(ak.rawValue)"
                title = ak.displayName
                kindLabel = ak.isLocalInference ? "Local LLM" : ak.categoryLabel
                agentKind = ak
                hostAppName = proc.hostAppName
                isOrphan = false
            } else if let ak = proc.agentKind, ak != .unknownAI {
                let host = proc.hostAppName?.trimmingCharacters(in: .whitespacesAndNewlines)
                let cleanHost = (host?.isEmpty == false) ? host : nil
                key = "agent:\(ak.rawValue):\(cleanHost ?? "standalone")"
                title = ak.displayName
                kindLabel = cleanHost ?? "Coding Agent"
                agentKind = ak
                hostAppName = cleanHost
                isOrphan = false
            } else {
                key = "background_ai"
                title = "Background AI"
                kindLabel = "Unattributed"
                agentKind = .unknownAI
                hostAppName = nil
                isOrphan = false
            }

            if buckets[key] == nil {
                order.append(key)
                buckets[key] = Bucket(
                    id: key,
                    title: title,
                    kindLabel: kindLabel,
                    agentKind: agentKind,
                    hostAppName: hostAppName,
                    isOrphanGroup: isOrphan
                )
            }
            buckets[key]?.procs.append(proc)
        }

        var samples: [HistoricalOwnerSample] = []
        samples.reserveCapacity(order.count)

        for key in order {
            guard let b = buckets[key], !b.procs.isEmpty else { continue }
            let cpu = min(100, b.procs.reduce(0.0) { $0 + ($1.cpuPercent / cores) })
            let selfMem = b.procs.filter { $0.role == .agentCore }.reduce(UInt64(0)) { $0 &+ $1.memoryBytes }
            let spawnedMem = b.procs.filter { $0.role != .agentCore }.reduce(UInt64(0)) { $0 &+ $1.memoryBytes }
            let disk = b.procs.reduce(0.0) { $0 + $1.diskTotalBytesPerSec }

            var agents: [String] = []
            var models: [String] = []
            var projects: [String] = []
            for p in b.procs {
                if let ak = p.agentKind, ak != .unknownAI, ak != b.agentKind {
                    let name = ak.displayName
                    if !agents.contains(name) { agents.append(name) }
                }
                if let m = p.model, m.confidence != .unknown, !m.modelName.isEmpty {
                    let name = m.displayName
                    if !models.contains(name) { models.append(name) }
                }
                let dir = p.workingDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
                let comps = URL(fileURLWithPath: dir).pathComponents
                let isHomeDir = (comps.count == 3 && comps[1] == "Users")
                let proj = p.projectName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !isHomeDir, !proj.isEmpty, proj != "/", proj != ".", !projects.contains(proj) {
                    projects.append(proj)
                }
            }

            let topProc = b.procs.max { lhs, rhs in
                impactScore(lhs, cores: cores) < impactScore(rhs, cores: cores)
            }

            samples.append(HistoricalOwnerSample(
                id: b.id,
                title: b.title,
                kindLabel: b.kindLabel,
                agentKind: b.agentKind,
                hostAppName: b.hostAppName,
                isOrphanGroup: b.isOrphanGroup,
                agentNames: agents,
                modelNames: models,
                projectNames: projects,
                cpuPercent: cpu,
                selfMemoryBytes: selfMem,
                spawnedMemoryBytes: spawnedMem,
                diskBytesPerSec: disk,
                processCount: b.procs.count,
                topProcessTitle: topProc.map { resolveTitle($0) }
            ))
        }

        samples.sort { lhs, rhs in
            if abs(lhs.cpuPercent - rhs.cpuPercent) > 0.3 {
                return lhs.cpuPercent > rhs.cpuPercent
            }
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes {
                return lhs.totalMemoryBytes > rhs.totalMemoryBytes
            }
            return lhs.title < rhs.title
        }
        return samples
    }

    private static func impactScore(_ proc: MonitoredProcess, cores: Double) -> Double {
        let cpuNorm = proc.cpuPercent / cores
        let ramGB = Double(proc.memoryBytes) / 1_073_741_824.0
        return cpuNorm * 2.5 + ramGB * 8.0 + (proc.role == .orphaned ? 5.0 : 0.0)
    }

    private static func ownerLabel(for proc: MonitoredProcess) -> String {
        if proc.role == .orphaned {
            return proc.agentKind?.displayName ?? "Orphaned AI"
        }
        if let kind = proc.agentKind, kind != .unknownAI {
            return kind.displayName
        }
        return proc.harnessName ?? "Unknown AI"
    }

    private static func defaultDisplayTitle(for proc: MonitoredProcess) -> String {
        let lowerCmd = proc.commandLine.lowercased()
        let firstPort = proc.listeningPorts.min(by: { $0.port < $1.port })?.port
        let portSuffix = firstPort.map { " :\(String($0))" } ?? ""

        if proc.role == .agentCore, let kind = proc.agentKind, kind != .unknownAI {
            if let session = proc.sessionName, !session.isEmpty {
                return "\(kind.displayName) · \(session)\(portSuffix)"
            }
            return "\(kind.displayName)\(portSuffix)"
        }
        if lowerCmd.contains("next dev") || lowerCmd.contains(".bin/next") {
            return "next dev\(portSuffix)"
        }
        if lowerCmd.contains("vitest") { return "vitest\(portSuffix)" }
        if lowerCmd.contains("playwright") { return "playwright\(portSuffix)" }
        if lowerCmd.contains("vite") { return "vite\(portSuffix)" }
        if lowerCmd.contains("cargo test") { return "cargo test" }
        if lowerCmd.contains("cargo build") { return "cargo build" }
        if lowerCmd.contains("mcp-server") || lowerCmd.contains("modelcontextprotocol") {
            return "MCP server\(portSuffix)"
        }
        return "\(proc.name)\(portSuffix)"
    }
}

// MARK: - 30-Minute Time-Based Retention & Peak-Preserving Compaction

public enum HistoryRetention {
    /// Full 30-minute rolling history window.
    public static let maxRetentionSeconds: TimeInterval = 30 * 60
    /// Upper bound on retained points so even 0.5s polling stays fast and memory-light.
    public static let maxRetainedPoints: Int = 1800

    /// Appends a new sample, drops samples older than `maxAgeSeconds` relative to the latest sample,
    /// and performs spike-preserving compaction on older samples if count exceeds `maxPoints`.
    public static func append(
        _ point: HistoryPoint,
        to points: inout [HistoryPoint],
        maxAgeSeconds: TimeInterval = maxRetentionSeconds,
        maxPoints: Int = maxRetainedPoints
    ) {
        points.append(point)
        pruneAndCompact(&points, maxAgeSeconds: maxAgeSeconds, maxPoints: maxPoints)
    }

    public static func pruneAndCompact(
        _ points: inout [HistoryPoint],
        maxAgeSeconds: TimeInterval = maxRetentionSeconds,
        maxPoints: Int = maxRetainedPoints
    ) {
        guard let latest = points.last else { return }
        let cutoff = latest.timestamp.addingTimeInterval(-maxAgeSeconds)
        if let firstValidIdx = points.firstIndex(where: { $0.timestamp >= cutoff }), firstValidIdx > 0 {
            points.removeFirst(firstValidIdx)
        }

        guard points.count > maxPoints, maxPoints >= 16 else { return }

        // Keep the newest ~20% at full resolution and compact the older prefix in peak-preserving buckets.
        let keepRecent = min(360, maxPoints / 3)
        let splitIdx = max(0, points.count - keepRecent)
        let older = Array(points[..<splitIdx])
        let recent = Array(points[splitIdx...])
        let targetOlderCount = max(4, maxPoints - recent.count)

        let compactedOlder = compactPeakPreserving(older, targetCount: targetOlderCount)
        points = compactedOlder + recent
    }

    /// Compacts `points` down to `targetCount` buckets, preserving the highest CPU/RAM spike point in each bucket.
    public static func compactPeakPreserving(_ points: [HistoryPoint], targetCount: Int) -> [HistoryPoint] {
        guard points.count > targetCount, targetCount >= 2 else { return points }
        var result: [HistoryPoint] = []
        result.reserveCapacity(targetCount)

        let step = Double(points.count) / Double(targetCount)
        let maxCPU = max(1.0, points.map(\.aiTotalCPUPercent).max() ?? 1.0)
        let maxRAM = max(1.0, Double(points.map(\.aiTotalMemoryBytes).max() ?? 1))

        for bucketIdx in 0..<targetCount {
            let start = Int(Double(bucketIdx) * step)
            let end = min(points.count, max(start + 1, Int(Double(bucketIdx + 1) * step)))
            guard start < end else { continue }
            if bucketIdx == 0 {
                result.append(points[0])
                continue
            }
            if bucketIdx == targetCount - 1 {
                result.append(points[points.count - 1])
                continue
            }
            var best = points[start]
            var bestScore = (best.aiTotalCPUPercent / maxCPU) + (Double(best.aiTotalMemoryBytes) / maxRAM)
            for idx in (start + 1)..<end {
                let candidate = points[idx]
                let score = (candidate.aiTotalCPUPercent / maxCPU) + (Double(candidate.aiTotalMemoryBytes) / maxRAM)
                if score > bestScore {
                    bestScore = score
                    best = candidate
                }
            }
            result.append(best)
        }
        return result
    }
}

// MARK: - Window Analytics, Spike Detection & Downsampling

public enum HistorySpikeKind: String, Codable, Sendable, Hashable {
    case cpu = "CPU"
    case memory = "RAM"
}

public struct HistorySpikeEvent: Identifiable, Sendable, Hashable {
    public let id: String
    public let timestamp: Date
    public let kind: HistorySpikeKind
    public let label: String
    public let valueText: String
    public let culpritTitle: String
    public let ownerID: String?

    public init(
        id: String,
        timestamp: Date,
        kind: HistorySpikeKind,
        label: String,
        valueText: String,
        culpritTitle: String,
        ownerID: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.kind = kind
        self.label = label
        self.valueText = valueText
        self.culpritTitle = culpritTitle
        self.ownerID = ownerID
    }
}

public struct HistoricalOwnerAggregate: Identifiable, Sendable, Hashable {
    public let id: String
    public let title: String
    public let kindLabel: String
    public let agentKind: AgentKind?
    public let hostAppName: String?
    public let isOrphanGroup: Bool
    public let avgCPUPercent: Double
    public let peakCPUPercent: Double
    public let peakCPUTimestamp: Date
    public let avgMemoryBytes: UInt64
    public let peakMemoryBytes: UInt64
    public let peakMemoryTimestamp: Date
    public let samplesPresent: Int
    public let totalSamples: Int
    public let agentNames: [String]
    public let modelNames: [String]
    public let topProcessNames: [String]

    public var presenceRatio: Double {
        guard totalSamples > 0 else { return 0 }
        return min(1.0, Double(samplesPresent) / Double(totalSamples))
    }
}

public struct HistoryWindowSummary: Sendable, Hashable {
    public let sampleCount: Int
    public let startTimestamp: Date?
    public let endTimestamp: Date?
    public let spanSeconds: TimeInterval
    public let avgAICPUPercent: Double
    public let peakAICPUPercent: Double
    public let peakCPUPoint: HistoryPoint?
    public let avgAIRAMBytes: UInt64
    public let peakAIRAMBytes: UInt64
    public let peakRAMPoint: HistoryPoint?
    public let maxOrphanCount: Int
    public let ownerAggregates: [HistoricalOwnerAggregate]
    public let spikes: [HistorySpikeEvent]

    public static let empty = HistoryWindowSummary(
        sampleCount: 0,
        startTimestamp: nil,
        endTimestamp: nil,
        spanSeconds: 0,
        avgAICPUPercent: 0,
        peakAICPUPercent: 0,
        peakCPUPoint: nil,
        avgAIRAMBytes: 0,
        peakAIRAMBytes: 0,
        peakRAMPoint: nil,
        maxOrphanCount: 0,
        ownerAggregates: [],
        spikes: []
    )
}

public enum HistoryAnalyzer {
    /// Peak-preserving display downsampler so Swift Charts stays fast even across 30m (1,800 samples).
    public static func downsampleForCharts(_ points: [HistoryPoint], maxPoints: Int) -> [HistoryPoint] {
        HistoryRetention.compactPeakPreserving(points, targetCount: maxPoints)
    }

    /// Computes peaks, averages, per-owner attribution leaderboards, and notable spikes for a history slice.
    public static func summarize(_ points: [HistoryPoint]) -> HistoryWindowSummary {
        guard !points.isEmpty else { return .empty }

        let count = points.count
        let startTs = points.first?.timestamp
        let endTs = points.last?.timestamp
        let span = (startTs != nil && endTs != nil) ? max(0, endTs!.timeIntervalSince(startTs!)) : 0

        var sumCPU = 0.0
        var sumRAM: Double = 0
        var peakCPUPt = points[0]
        var peakRAMPt = points[0]
        var maxOrphans = 0

        struct OwnerAccum {
            let id: String
            var title: String
            var kindLabel: String
            var agentKind: AgentKind?
            var hostAppName: String?
            var isOrphanGroup: Bool
            var sumCPU: Double = 0
            var peakCPU: Double = -1
            var peakCPUTs: Date
            var sumRAM: Double = 0
            var peakRAM: UInt64 = 0
            var peakRAMTs: Date
            var samplesPresent: Int = 0
            var agentNames: [String] = []
            var modelNames: [String] = []
            var topProcessCounts: [String: Int] = [:]
        }

        var accumByID: [String: OwnerAccum] = [:]

        for pt in points {
            let cpu = pt.aiTotalCPUPercent
            let ram = pt.aiTotalMemoryBytes
            sumCPU += cpu
            sumRAM += Double(ram)
            if cpu > peakCPUPt.aiTotalCPUPercent { peakCPUPt = pt }
            if ram > peakRAMPt.aiTotalMemoryBytes { peakRAMPt = pt }
            if pt.orphanCount > maxOrphans { maxOrphans = pt.orphanCount }

            for owner in pt.owners {
                var acc = accumByID[owner.id] ?? OwnerAccum(
                    id: owner.id,
                    title: owner.title,
                    kindLabel: owner.kindLabel,
                    agentKind: owner.agentKind,
                    hostAppName: owner.hostAppName,
                    isOrphanGroup: owner.isOrphanGroup,
                    peakCPUTs: pt.timestamp,
                    peakRAMTs: pt.timestamp
                )
                acc.samplesPresent += 1
                acc.sumCPU += owner.cpuPercent
                if owner.cpuPercent > acc.peakCPU {
                    acc.peakCPU = owner.cpuPercent
                    acc.peakCPUTs = pt.timestamp
                }
                acc.sumRAM += Double(owner.totalMemoryBytes)
                if owner.totalMemoryBytes > acc.peakRAM {
                    acc.peakRAM = owner.totalMemoryBytes
                    acc.peakRAMTs = pt.timestamp
                }
                for a in owner.agentNames where !acc.agentNames.contains(a) {
                    acc.agentNames.append(a)
                }
                for m in owner.modelNames where !acc.modelNames.contains(m) {
                    acc.modelNames.append(m)
                }
                if let topProc = owner.topProcessTitle, !topProc.isEmpty {
                    acc.topProcessCounts[topProc, default: 0] += 1
                }
                accumByID[owner.id] = acc
            }
        }

        let avgCPU = sumCPU / Double(count)
        let avgRAM = UInt64(max(0, (sumRAM / Double(count)).rounded()))

        let ownerAggregates: [HistoricalOwnerAggregate] = accumByID.values.map { acc in
            let n = max(1, acc.samplesPresent)
            let topProcs = acc.topProcessCounts
                .sorted { $0.value > $1.value }
                .prefix(3)
                .map(\.key)
            return HistoricalOwnerAggregate(
                id: acc.id,
                title: acc.title,
                kindLabel: acc.kindLabel,
                agentKind: acc.agentKind,
                hostAppName: acc.hostAppName,
                isOrphanGroup: acc.isOrphanGroup,
                avgCPUPercent: acc.sumCPU / Double(n),
                peakCPUPercent: max(0, acc.peakCPU),
                peakCPUTimestamp: acc.peakCPUTs,
                avgMemoryBytes: UInt64(max(0, (acc.sumRAM / Double(n)).rounded())),
                peakMemoryBytes: acc.peakRAM,
                peakMemoryTimestamp: acc.peakRAMTs,
                samplesPresent: acc.samplesPresent,
                totalSamples: count,
                agentNames: acc.agentNames,
                modelNames: acc.modelNames,
                topProcessNames: topProcs
            )
        }.sorted { lhs, rhs in
            if abs(lhs.peakCPUPercent - rhs.peakCPUPercent) > 1.0 {
                return lhs.peakCPUPercent > rhs.peakCPUPercent
            }
            if lhs.peakMemoryBytes != rhs.peakMemoryBytes {
                return lhs.peakMemoryBytes > rhs.peakMemoryBytes
            }
            return lhs.title < rhs.title
        }

        let spikes = detectSpikes(points: points, avgCPU: avgCPU, peakCPUPt: peakCPUPt, peakRAMPt: peakRAMPt)

        return HistoryWindowSummary(
            sampleCount: count,
            startTimestamp: startTs,
            endTimestamp: endTs,
            spanSeconds: span,
            avgAICPUPercent: avgCPU,
            peakAICPUPercent: peakCPUPt.aiTotalCPUPercent,
            peakCPUPoint: peakCPUPt,
            avgAIRAMBytes: avgRAM,
            peakAIRAMBytes: peakRAMPt.aiTotalMemoryBytes,
            peakRAMPoint: peakRAMPt,
            maxOrphanCount: maxOrphans,
            ownerAggregates: ownerAggregates,
            spikes: spikes
        )
    }

    private static func detectSpikes(
        points: [HistoryPoint],
        avgCPU: Double,
        peakCPUPt: HistoryPoint,
        peakRAMPt: HistoryPoint
    ) -> [HistorySpikeEvent] {
        guard !points.isEmpty else { return [] }
        var events: [HistorySpikeEvent] = []

        func culpritString(for pt: HistoryPoint, byMemory: Bool) -> (String, String?) {
            if byMemory {
                if let topOwner = pt.owners.max(by: { $0.totalMemoryBytes < $1.totalMemoryBytes }) {
                    let topProc = pt.processes.max(by: { $0.memoryBytes < $1.memoryBytes })
                    if let p = topProc, p.displayTitle != topOwner.title {
                        return ("\(topOwner.title) · \(p.displayTitle)", topOwner.id)
                    }
                    return (topOwner.title, topOwner.id)
                }
            } else {
                if let topOwner = pt.owners.max(by: { $0.cpuPercent < $1.cpuPercent }) {
                    if let p = topOwner.topProcessTitle, !p.isEmpty, p != topOwner.title {
                        return ("\(topOwner.title) · \(p)", topOwner.id)
                    }
                    return (topOwner.title, topOwner.id)
                }
            }
            if let agent = pt.topCulpritAgent, let proc = pt.topCulpritName {
                return ("\(agent) · \(proc)", nil)
            }
            return (pt.topCulpritName ?? pt.topCulpritAgent ?? "AI Workload", nil)
        }

        // Always surface Peak CPU & Peak RAM if non-zero
        if peakCPUPt.aiTotalCPUPercent >= 1.0 {
            let (culprit, ownerID) = culpritString(for: peakCPUPt, byMemory: false)
            events.append(HistorySpikeEvent(
                id: "peak-cpu-\(peakCPUPt.timestamp.timeIntervalSince1970)",
                timestamp: peakCPUPt.timestamp,
                kind: .cpu,
                label: "Peak CPU",
                valueText: MetricFormat.cpu(peakCPUPt.aiTotalCPUPercent),
                culpritTitle: culprit,
                ownerID: ownerID
            ))
        }

        if peakRAMPt.aiTotalMemoryBytes > 0 {
            let (culprit, ownerID) = culpritString(for: peakRAMPt, byMemory: true)
            events.append(HistorySpikeEvent(
                id: "peak-ram-\(peakRAMPt.timestamp.timeIntervalSince1970)",
                timestamp: peakRAMPt.timestamp,
                kind: .memory,
                label: "Peak RAM",
                valueText: MetricFormat.bytesCompact(peakRAMPt.aiTotalMemoryBytes),
                culpritTitle: culprit,
                ownerID: ownerID
            ))
        }

        // Find additional distinct local CPU maxima spaced at least 90s apart
        let cpuThreshold = max(18.0, avgCPU * 1.45)
        var pickedTimestamps: [Date] = [peakCPUPt.timestamp]
        if points.count >= 5 {
            var candidates: [HistoryPoint] = []
            for i in 1..<(points.count - 1) {
                let pt = points[i]
                let v = pt.aiTotalCPUPercent
                guard v >= cpuThreshold else { continue }
                if v >= points[i - 1].aiTotalCPUPercent && v >= points[i + 1].aiTotalCPUPercent {
                    candidates.append(pt)
                }
            }
            candidates.sort { $0.aiTotalCPUPercent > $1.aiTotalCPUPercent }
            for cand in candidates {
                if events.count >= 5 { break }
                let tooClose = pickedTimestamps.contains { abs($0.timeIntervalSince(cand.timestamp)) < 90 }
                guard !tooClose else { continue }
                pickedTimestamps.append(cand.timestamp)
                let (culprit, ownerID) = culpritString(for: cand, byMemory: false)
                events.append(HistorySpikeEvent(
                    id: "spike-cpu-\(cand.timestamp.timeIntervalSince1970)",
                    timestamp: cand.timestamp,
                    kind: .cpu,
                    label: "CPU Spike",
                    valueText: MetricFormat.cpu(cand.aiTotalCPUPercent),
                    culpritTitle: culprit,
                    ownerID: ownerID
                ))
            }
        }

        return events
    }
}

// MARK: - JSON / Markdown / CSV Export & Import

public enum HistoryExportFormat: String, CaseIterable, Identifiable, Sendable {
    case json = "JSON Recording"
    case markdown = "Markdown Report"
    case csv = "CSV Timeline"

    public var id: String { rawValue }

    public var fileExtension: String {
        switch self {
        case .json: "json"
        case .markdown: "md"
        case .csv: "csv"
        }
    }
}

public enum HistoryExporter {
    public static func makeJSONEncoder(prettyPrinted: Bool = true) -> JSONEncoder {
        let encoder = JSONEncoder()
        if prettyPrinted {
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        }
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            let fmt = ISO8601DateFormatter()
            fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            try container.encode(fmt.string(from: date))
        }
        return encoder
    }

    public static func makeJSONDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)
            let frac = ISO8601DateFormatter()
            frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = frac.date(from: raw) { return d }
            let basic = ISO8601DateFormatter()
            basic.formatOptions = [.withInternetDateTime]
            if let d = basic.date(from: raw) { return d }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date: \(raw)")
        }
        return decoder
    }

    public static func encodeJSON(_ archive: SavedHistoryArchive) throws -> Data {
        try makeJSONEncoder(prettyPrinted: true).encode(archive)
    }

    public static func decodeJSON(_ data: Data) throws -> SavedHistoryArchive {
        try makeJSONDecoder().decode(SavedHistoryArchive.self, from: data)
    }

    public static func exportMarkdown(_ archive: SavedHistoryArchive) -> String {
        let summary = HistoryAnalyzer.summarize(archive.points)
        let tf = DateFormatter()
        tf.dateFormat = "yyyy-MM-dd HH:mm:ss"

        let shortTF = DateFormatter()
        shortTF.dateFormat = "HH:mm:ss"

        let spanMin = max(1, Int((summary.spanSeconds / 60.0).rounded()))
        var lines: [String] = [
            "# WhatsUp Telemetry History Report",
            "",
            "- **Recording:** \(archive.name)",
            "- **Saved:** \(tf.string(from: archive.savedAt))",
            "- **Machine:** \(archive.chipName) (\(archive.coreCount) cores · \(MetricFormat.bytesCompact(archive.totalMemoryBytes)) RAM)",
            "- **Coverage:** \(summary.startTimestamp.map { shortTF.string(from: $0) } ?? "—") → \(summary.endTimestamp.map { shortTF.string(from: $0) } ?? "—") (~\(spanMin)m · \(summary.sampleCount) samples)"
        ]
        if let note = archive.note, !note.isEmpty {
            lines.append("- **Note:** \(note)")
        }

        lines.append("")
        lines.append("## Summary")
        lines.append("- **AI CPU:** Avg \(MetricFormat.cpu(summary.avgAICPUPercent)) · Peak \(MetricFormat.cpu(summary.peakAICPUPercent))\(summary.peakCPUPoint.map { " at \(shortTF.string(from: $0.timestamp))" } ?? "")")
        lines.append("- **AI Memory:** Avg \(MetricFormat.bytesCompact(summary.avgAIRAMBytes)) · Peak \(MetricFormat.bytesCompact(summary.peakAIRAMBytes))\(summary.peakRAMPoint.map { " at \(shortTF.string(from: $0.timestamp))" } ?? "")")
        if summary.maxOrphanCount > 0 {
            lines.append("- **Peak Orphaned AI Processes:** \(summary.maxOrphanCount)")
        }

        if !summary.spikes.isEmpty {
            lines.append("")
            lines.append("## Notable Spikes & Peaks")
            for spike in summary.spikes {
                lines.append("- **\(shortTF.string(from: spike.timestamp))** — \(spike.label) **\(spike.valueText)** · Culprit: `\(spike.culpritTitle)`")
            }
        }

        if !summary.ownerAggregates.isEmpty {
            lines.append("")
            lines.append("## Attribution by Harness & Agent")
            lines.append("| Harness / Agent | Type | Avg CPU | Peak CPU | Avg RAM | Peak RAM | Top Processes |")
            lines.append("|---|---|---:|---:|---:|---:|---|")
            for owner in summary.ownerAggregates.prefix(15) {
                let procs = owner.topProcessNames.isEmpty ? "—" : owner.topProcessNames.joined(separator: ", ")
                lines.append("| \(owner.title) | \(owner.kindLabel) | \(MetricFormat.cpu(owner.avgCPUPercent)) | \(MetricFormat.cpu(owner.peakCPUPercent)) | \(MetricFormat.bytesCompact(owner.avgMemoryBytes)) | \(MetricFormat.bytesCompact(owner.peakMemoryBytes)) | \(procs) |")
            }
        }

        if let peakCPU = summary.peakCPUPoint, !peakCPU.processes.isEmpty {
            lines.append("")
            lines.append("## Top Processes at Peak CPU (\(shortTF.string(from: peakCPU.timestamp)))")
            for proc in peakCPU.processes.prefix(10) {
                let modelPart = proc.modelName.map { " · \($0)" } ?? ""
                lines.append("- `\(proc.displayTitle)` — **\(MetricFormat.cpu(proc.cpuPercent))** CPU, **\(MetricFormat.bytesCompact(proc.memoryBytes))** RAM · Owner: \(proc.fullAttributionLabel)\(modelPart)")
            }
        }

        if let peakRAM = summary.peakRAMPoint,
           peakRAM.timestamp != summary.peakCPUPoint?.timestamp,
           !peakRAM.processes.isEmpty {
            lines.append("")
            lines.append("## Top Processes at Peak RAM (\(shortTF.string(from: peakRAM.timestamp)))")
            for proc in peakRAM.processes.sorted(by: { $0.memoryBytes > $1.memoryBytes }).prefix(10) {
                let modelPart = proc.modelName.map { " · \($0)" } ?? ""
                lines.append("- `\(proc.displayTitle)` — **\(MetricFormat.bytesCompact(proc.memoryBytes))** RAM, **\(MetricFormat.cpu(proc.cpuPercent))** CPU · Owner: \(proc.fullAttributionLabel)\(modelPart)")
            }
        }

        if !archive.events.isEmpty {
            lines.append("")
            lines.append("## Activity Events")
            for ev in archive.events.prefix(25) {
                lines.append("- **\(shortTF.string(from: ev.timestamp))** [\(ev.kind)] \(ev.title) — \(ev.detail)")
            }
        }

        return lines.joined(separator: "\n")
    }

    public static func exportCSV(_ archive: SavedHistoryArchive) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var rows: [String] = [
            "timestamp,system_cpu_pct,ai_cpu_pct,ai_core_cpu_pct,ai_spawned_cpu_pct,system_ram_bytes,ai_ram_bytes,ai_core_ram_bytes,ai_spawned_ram_bytes,swap_bytes,memory_pressure,gpu_pct,ai_disk_bytes_per_sec,ai_process_count,orphan_count,top_owner,top_process,top_process_cpu_pct,top_process_ram_bytes"
        ]
        rows.reserveCapacity(archive.points.count + 1)

        for pt in archive.points {
            let topOwner = pt.owners.first?.title ?? pt.topCulpritAgent ?? ""
            let topProc = pt.processes.first
            let topProcName = topProc?.displayTitle ?? pt.topCulpritName ?? ""
            let topProcCPU = topProc.map { String(format: "%.2f", $0.cpuPercent) } ?? ""
            let topProcRAM = topProc.map { String($0.memoryBytes) } ?? ""
            let gpuStr = pt.gpuUtilizationPercent.map { String(format: "%.1f", $0) } ?? ""

            let fields: [String] = [
                iso.string(from: pt.timestamp),
                String(format: "%.2f", pt.systemCPUPercent),
                String(format: "%.2f", pt.aiTotalCPUPercent),
                String(format: "%.2f", pt.aiSelfCPUPercent),
                String(format: "%.2f", pt.aiSpawnedCPUPercent),
                String(pt.systemUsedMemoryBytes),
                String(pt.aiTotalMemoryBytes),
                String(pt.aiSelfMemoryBytes),
                String(pt.aiSpawnedMemoryBytes),
                String(pt.swapUsedBytes),
                pt.memoryPressureLevel.label,
                gpuStr,
                String(format: "%.0f", pt.aiDiskBytesPerSec),
                String(pt.aiProcessCount),
                String(pt.orphanCount),
                csvEscape(topOwner),
                csvEscape(topProcName),
                topProcCPU,
                topProcRAM
            ]
            rows.append(fields.joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    private static func csvEscape(_ raw: String) -> String {
        if raw.contains(",") || raw.contains("\"") || raw.contains("\n") {
            let escaped = raw.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return raw
    }
}

// MARK: - Rolling History Checkpoint & Saved Snapshots Library Storage

public actor HistoryLibraryStorage {
    private let baseDirectory: URL
    private let savedDirectory: URL
    private let rollingFileURL: URL
    private let indexFileURL: URL

    public init(baseDirectory: URL? = nil) {
        let root: URL
        if let baseDirectory {
            root = baseDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
            root = appSupport.appendingPathComponent("WhatsUp", isDirectory: true)
        }
        self.baseDirectory = root
        self.savedDirectory = root.appendingPathComponent("SavedHistory", isDirectory: true)
        self.rollingFileURL = root.appendingPathComponent("rolling-history.json", isDirectory: false)
        self.indexFileURL = savedDirectory.appendingPathComponent("index.json", isDirectory: false)
    }

    public nonisolated func savedHistoryDirectoryURL() -> URL {
        savedDirectory
    }

    public nonisolated func archiveFileURL(id: UUID) -> URL {
        savedDirectory.appendingPathComponent("\(id.uuidString).whatsup-history.json", isDirectory: false)
    }

    // MARK: Rolling 30m Live History Checkpoint

    public func saveRollingHistory(_ points: [HistoryPoint]) throws {
        try ensureDirectories()
        let data = try HistoryExporter.makeJSONEncoder(prettyPrinted: false).encode(points)
        try data.write(to: rollingFileURL, options: [.atomic])
    }

    public func loadRollingHistory(
        maxAgeSeconds: TimeInterval = HistoryRetention.maxRetentionSeconds,
        now: Date = Date()
    ) -> [HistoryPoint] {
        guard FileManager.default.fileExists(atPath: rollingFileURL.path),
              let data = try? Data(contentsOf: rollingFileURL) else {
            return []
        }
        guard var points = try? HistoryExporter.makeJSONDecoder().decode([HistoryPoint].self, from: data) else {
            return []
        }
        let cutoff = now.addingTimeInterval(-(maxAgeSeconds + 0.5))
        points = points.filter { $0.timestamp >= cutoff && $0.timestamp <= now.addingTimeInterval(60) }
        HistoryRetention.pruneAndCompact(&points, maxAgeSeconds: maxAgeSeconds)
        return points
    }

    // MARK: Saved History Library

    public func saveArchive(_ archive: SavedHistoryArchive) throws -> SavedHistorySummary {
        try ensureDirectories()
        let url = archiveFileURL(id: archive.id)
        let data = try HistoryExporter.encodeJSON(archive)
        try data.write(to: url, options: [.atomic])

        let summary = SavedHistorySummary.from(archive: archive, fileName: url.lastPathComponent)
        var index = readIndex()
        index.removeAll { $0.id == archive.id }
        index.insert(summary, at: 0)
        try writeIndex(index)
        return summary
    }

    public func listSavedArchives() -> [SavedHistorySummary] {
        var index = readIndex()
        // Reconcile missing files
        index = index.filter { FileManager.default.fileExists(atPath: savedDirectory.appendingPathComponent($0.fileName).path) }
        // If index is empty, scan folder in case archives were added manually
        if index.isEmpty,
           let files = try? FileManager.default.contentsOfDirectory(at: savedDirectory, includingPropertiesForKeys: nil) {
            for file in files where file.pathExtension == "json" && file.lastPathComponent != "index.json" {
                if let data = try? Data(contentsOf: file),
                   let archive = try? HistoryExporter.decodeJSON(data) {
                    index.append(SavedHistorySummary.from(archive: archive, fileName: file.lastPathComponent))
                }
            }
            index.sort { $0.savedAt > $1.savedAt }
            try? writeIndex(index)
        }
        return index.sorted { $0.savedAt > $1.savedAt }
    }

    public func loadArchive(id: UUID) throws -> SavedHistoryArchive {
        let url = archiveFileURL(id: id)
        let data = try Data(contentsOf: url)
        return try HistoryExporter.decodeJSON(data)
    }

    public func deleteArchive(id: UUID) throws {
        let url = archiveFileURL(id: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        var index = readIndex()
        index.removeAll { $0.id == id }
        try writeIndex(index)
    }

    private func ensureDirectories() throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: baseDirectory.path) {
            try fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        }
        if !fm.fileExists(atPath: savedDirectory.path) {
            try fm.createDirectory(at: savedDirectory, withIntermediateDirectories: true)
        }
    }

    private func readIndex() -> [SavedHistorySummary] {
        guard FileManager.default.fileExists(atPath: indexFileURL.path),
              let data = try? Data(contentsOf: indexFileURL) else {
            return []
        }
        return (try? HistoryExporter.makeJSONDecoder().decode([SavedHistorySummary].self, from: data)) ?? []
    }

    private func writeIndex(_ summaries: [SavedHistorySummary]) throws {
        try ensureDirectories()
        let data = try HistoryExporter.makeJSONEncoder(prettyPrinted: true).encode(summaries)
        try data.write(to: indexFileURL, options: [.atomic])
    }
}
