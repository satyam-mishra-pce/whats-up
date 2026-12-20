import Foundation

/// Transforms raw process snapshots into attributed AI agent & harness trees,
/// orphan records, model rollups, and delta-based CPU/disk metrics.
public final class SnapshotBuilder: @unchecked Sendable {
    private struct PreviousSample {
        let timestamp: Date
        let cpuTimeNs: UInt64
        let diskReadBytes: UInt64
        let diskWriteBytes: UInt64
    }

    private struct OriginRecord {
        let agentRootIdentity: ProcessIdentity
        let agentKind: AgentKind
        let harnessKind: AgentKind?
        let harnessName: String?
        let paneIdentifier: String?
        let sessionName: String?
        let model: ModelAttribution
        let hostAppName: String?
        let projectWorkingDirectory: String
        let originalLineagePrefix: [String]
    }

    private struct RootInfo {
        let kind: AgentKind
        let model: ModelAttribution
        let canonicalRootPID: Int32
        let canonicalRootIdentity: ProcessIdentity
        let isMergedSecondary: Bool
    }

    private struct HarnessResolution {
        let harnessKind: AgentKind?
        let harnessName: String?
        let paneIdentifier: String?
        let sessionName: String?
        let hostAppName: String?
    }

    private var previousSamples: [ProcessIdentity: PreviousSample] = [:]
    private var originHistory: [ProcessIdentity: OriginRecord] = [:]
    private let modelResolver: ModelResolver

    public init(modelResolver: ModelResolver = ModelResolver()) {
        self.modelResolver = modelResolver
    }

    public func build(
        rawProcesses: [RawProcessInfo],
        systemMetrics: SystemMetricsSnapshot,
        timestamp: Date = Date(),
        readSessionLogs: Bool = true
    ) -> MonitorSnapshot {
        // Guard against transient duplicate PIDs from non-atomic proc_listpids kernel enumeration
        var seenPIDs = Set<Int32>()
        seenPIDs.reserveCapacity(rawProcesses.count)
        let uniqueRawProcesses = rawProcesses.filter { seenPIDs.insert($0.pid).inserted }
        let byPID = Dictionary(uniqueRawProcesses.map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })

        // 1. Identify direct AI agent / harness root processes
        var rawAgentRoots: [Int32: (kind: AgentKind, model: ModelAttribution)] = [:]
        for proc in uniqueRawProcesses {
            if let kind = AgentClassifier.classifyAgent(for: proc) {
                let model = modelResolver.resolve(for: proc, agentKind: kind, readSessionLogs: readSessionLogs)
                rawAgentRoots[proc.pid] = (kind, model)
            }
        }

        // Collapse nested helpers of the SAME agent kind (e.g., Antigravity language_server spawned by Antigravity.app,
        // or herdr-core hold spawned by herdr-core --hc-launchd) so they roll up cleanly under one root.
        var collapsedRoots: [Int32: (kind: AgentKind, model: ModelAttribution)] = [:]
        for (pid, info) in rawAgentRoots {
            var ancestorHasSameKind = false
            var cursor = byPID[pid]?.ppid ?? 0
            var visited = Set<Int32>([pid])
            while cursor > 1, !visited.contains(cursor), let parent = byPID[cursor] {
                visited.insert(cursor)
                if let pInfo = rawAgentRoots[cursor], pInfo.kind == info.kind {
                    ancestorHasSameKind = true
                    break
                }
                cursor = parent.ppid
            }
            if !ancestorHasSameKind {
                collapsedRoots[pid] = info
            }
        }

        // Unify singleton shared-runtime harnesses that split across desktop GUI + launchd daemon
        // (e.g., Herdr.app + detached `herdr-core --hc-launchd`, T3 Code.app + `t3 serve`, Ollama.app + `ollama serve`).
        var canonicalPIDBySharedKind: [AgentKind: Int32] = [:]
        for kind in AgentKind.allCases where kind.isSharedRuntimeHarness {
            let matching = collapsedRoots
                .filter { $0.value.kind == kind }
                .compactMap { pid, info -> (pid: Int32, raw: RawProcessInfo, info: (kind: AgentKind, model: ModelAttribution))? in
                    guard let raw = byPID[pid] else { return nil }
                    return (pid, raw, info)
                }
            guard matching.count > 1 else { continue }
            // Prefer the desktop `.app` GUI bundle (excluding `Herdr Core.app` / daemons) as canonical root, else lowest PID.
            let chosen = matching.min { lhs, rhs in
                let lScore = sharedHarnessPriority(lhs.raw, kind: kind)
                let rScore = sharedHarnessPriority(rhs.raw, kind: kind)
                if lScore != rScore { return lScore < rScore }
                return lhs.pid < rhs.pid
            }
            if let chosen {
                canonicalPIDBySharedKind[kind] = chosen.pid
            }
        }

        // Build final root lookup with canonical identity mapping
        var effectiveAgentRoots: [Int32: RootInfo] = [:]
        for (pid, info) in collapsedRoots {
            let canonicalPID = canonicalPIDBySharedKind[info.kind] ?? pid
            let canonicalRaw = byPID[canonicalPID] ?? byPID[pid]
            let canonicalID = canonicalRaw?.identity ?? ProcessIdentity(pid: canonicalPID, startTimeSec: 0, startTimeUsec: 0)
            // Promote best-known model across unified shared harness roots (e.g. `ollama run <model>` + `Ollama.app`)
            var bestModel = info.model
            if canonicalPID == pid, info.kind.isSharedRuntimeHarness {
                for (otherPID, otherInfo) in collapsedRoots where otherInfo.kind == info.kind && otherPID != pid {
                    if otherInfo.model.confidence > bestModel.confidence {
                        bestModel = otherInfo.model
                    }
                }
            }
            effectiveAgentRoots[pid] = RootInfo(
                kind: info.kind,
                model: bestModel,
                canonicalRootPID: canonicalPID,
                canonicalRootIdentity: canonicalID,
                isMergedSecondary: canonicalPID != pid
            )
        }

        // Pre-resolve harness & host info for each effective root
        var rootHarnessMap: [Int32: HarnessResolution] = [:]
        for (pid, rootInfo) in effectiveAgentRoots {
            if let raw = byPID[pid] {
                rootHarnessMap[pid] = resolveHarnessForAgentRoot(raw: raw, kind: rootInfo.kind, byPID: byPID)
            }
        }

        // 2. Compute deltas and attribute each process
        var liveIdentities = Set<ProcessIdentity>()
        var nextSamples: [ProcessIdentity: PreviousSample] = [:]
        var monitored: [MonitoredProcess] = []
        monitored.reserveCapacity(uniqueRawProcesses.count)

        for raw in uniqueRawProcesses {
            let identity = raw.identity
            liveIdentities.insert(identity)

            // Delta CPU % (100% = 1 full core, matching Activity Monitor) & Disk B/s
            var cpuPercent: Double = 0
            var diskReadPerSec: Double = 0
            var diskWritePerSec: Double = 0

            if let prev = previousSamples[identity] {
                let dt = timestamp.timeIntervalSince(prev.timestamp)
                if dt > 0.05 {
                    if raw.cpuTimeNs >= prev.cpuTimeNs {
                        let dCpuSec = Double(raw.cpuTimeNs - prev.cpuTimeNs) / 1_000_000_000.0
                        cpuPercent = max(0, (dCpuSec / dt) * 100.0)
                    }
                    if raw.diskReadBytes >= prev.diskReadBytes {
                        diskReadPerSec = Double(raw.diskReadBytes - prev.diskReadBytes) / dt
                    }
                    if raw.diskWriteBytes >= prev.diskWriteBytes {
                        diskWritePerSec = Double(raw.diskWriteBytes - prev.diskWriteBytes) / dt
                    }
                }
            }

            nextSamples[identity] = PreviousSample(
                timestamp: timestamp,
                cpuTimeNs: raw.cpuTimeNs,
                diskReadBytes: raw.diskReadBytes,
                diskWriteBytes: raw.diskWriteBytes
            )

            // Never attribute WhatsUp itself even when launched from an agent's terminal
            if AgentClassifier.isSelfMonitorProcess(raw) {
                let proc = MonitoredProcess(
                    identity: identity,
                    pid: raw.pid,
                    ppid: raw.ppid,
                    pgid: raw.pgid,
                    name: raw.name,
                    executablePath: raw.executablePath,
                    commandLine: raw.commandLine,
                    arguments: raw.arguments,
                    workingDirectory: raw.workingDirectory,
                    startDate: raw.startDate,
                    role: .system,
                    agentKind: nil,
                    agentRootIdentity: nil,
                    harnessKind: nil,
                    harnessName: nil,
                    paneIdentifier: nil,
                    hostAppName: nil,
                    model: nil,
                    lineage: [raw.name],
                    depthFromAgent: 0,
                    cpuPercent: cpuPercent,
                    memoryBytes: raw.memoryFootprintBytes,
                    residentBytes: raw.residentBytes,
                    diskReadBytesPerSec: diskReadPerSec,
                    diskWriteBytesPerSec: diskWritePerSec,
                    threadCount: raw.threadCount,
                    listeningPorts: raw.listeningPorts,
                    isSuspended: raw.isStopped
                )
                monitored.append(proc)
                continue
            }

            // Case A: Direct agent or harness root
            if let rootInfo = effectiveAgentRoots[raw.pid] {
                let hRes = rootHarnessMap[raw.pid] ?? HarnessResolution(
                    harnessKind: rootInfo.kind,
                    harnessName: rootInfo.kind.displayName,
                    paneIdentifier: nil,
                    sessionName: nil,
                    hostAppName: nil
                )
                let role: ProcessRole = rootInfo.isMergedSecondary ? .spawned : .agentCore
                let lineage = buildLineage(
                    harnessName: hRes.harnessName,
                    hostApp: hRes.hostAppName,
                    agentName: rootInfo.kind.displayName,
                    pathFromAgent: rootInfo.isMergedSecondary ? [raw.name] : []
                )
                let proc = MonitoredProcess(
                    identity: identity,
                    pid: raw.pid,
                    ppid: raw.ppid,
                    pgid: raw.pgid,
                    name: raw.name,
                    executablePath: raw.executablePath,
                    commandLine: raw.commandLine,
                    arguments: raw.arguments,
                    workingDirectory: raw.workingDirectory,
                    startDate: raw.startDate,
                    role: role,
                    agentKind: rootInfo.kind,
                    agentRootIdentity: rootInfo.canonicalRootIdentity,
                    harnessKind: hRes.harnessKind,
                    harnessName: hRes.harnessName,
                    paneIdentifier: hRes.paneIdentifier,
                    sessionName: hRes.sessionName,
                    hostAppName: hRes.hostAppName,
                    model: rootInfo.model,
                    contextEnv: raw.contextEnvVars,
                    lineage: lineage,
                    depthFromAgent: rootInfo.isMergedSecondary ? 1 : 0,
                    cpuPercent: cpuPercent,
                    memoryBytes: raw.memoryFootprintBytes,
                    residentBytes: raw.residentBytes,
                    diskReadBytesPerSec: diskReadPerSec,
                    diskWriteBytesPerSec: diskWritePerSec,
                    threadCount: raw.threadCount,
                    listeningPorts: raw.listeningPorts,
                    isSuspended: raw.isStopped
                )
                monitored.append(proc)
                continue
            }

            // Case B: Walk upward to see if an AI agent or harness is an ancestor
            if let ancestor = findAgentAncestor(for: raw, byPID: byPID, roots: effectiveAgentRoots) {
                let canonicalPID = ancestor.root.canonicalRootPID
                let rootRaw = byPID[canonicalPID] ?? byPID[ancestor.rootPID]
                let rootIdentity = ancestor.root.canonicalRootIdentity
                let hRes = rootHarnessMap[ancestor.rootPID] ?? HarnessResolution(
                    harnessKind: ancestor.root.kind,
                    harnessName: ancestor.root.kind.displayName,
                    paneIdentifier: nil,
                    sessionName: nil,
                    hostAppName: nil
                )
                let paneID = raw.contextEnvVars["HERDR_PANE_ID"] ?? raw.contextEnvVars["T3CODE_THREAD_ID"] ?? hRes.paneIdentifier
                let sessName = extractSessionName(from: raw.contextEnvVars) ?? hRes.sessionName
                let lineage = buildLineage(
                    harnessName: hRes.harnessName,
                    hostApp: hRes.hostAppName,
                    agentName: ancestor.root.kind.displayName,
                    pathFromAgent: ancestor.chainNames + [raw.name]
                )
                let projectCwd = (rootRaw?.workingDirectory.isEmpty == false) ? rootRaw!.workingDirectory : raw.workingDirectory

                // Remember origin in case this child later detaches / outlives the agent
                let prefix = buildLineage(
                    harnessName: hRes.harnessName,
                    hostApp: hRes.hostAppName,
                    agentName: ancestor.root.kind.displayName,
                    pathFromAgent: []
                )
                originHistory[identity] = OriginRecord(
                    agentRootIdentity: rootIdentity,
                    agentKind: ancestor.root.kind,
                    harnessKind: hRes.harnessKind,
                    harnessName: hRes.harnessName,
                    paneIdentifier: paneID,
                    sessionName: sessName,
                    model: ancestor.root.model,
                    hostAppName: hRes.hostAppName,
                    projectWorkingDirectory: projectCwd,
                    originalLineagePrefix: prefix
                )

                let proc = MonitoredProcess(
                    identity: identity,
                    pid: raw.pid,
                    ppid: raw.ppid,
                    pgid: raw.pgid,
                    name: raw.name,
                    executablePath: raw.executablePath,
                    commandLine: raw.commandLine,
                    arguments: raw.arguments,
                    workingDirectory: raw.workingDirectory,
                    startDate: raw.startDate,
                    role: .spawned,
                    agentKind: ancestor.root.kind,
                    agentRootIdentity: rootIdentity,
                    harnessKind: hRes.harnessKind,
                    harnessName: hRes.harnessName,
                    paneIdentifier: paneID,
                    sessionName: sessName,
                    hostAppName: hRes.hostAppName,
                    model: ancestor.root.model,
                    contextEnv: raw.contextEnvVars,
                    lineage: lineage,
                    depthFromAgent: ancestor.chainNames.count + 1,
                    cpuPercent: cpuPercent,
                    memoryBytes: raw.memoryFootprintBytes,
                    residentBytes: raw.residentBytes,
                    diskReadBytesPerSec: diskReadPerSec,
                    diskWriteBytesPerSec: diskWritePerSec,
                    threadCount: raw.threadCount,
                    listeningPorts: raw.listeningPorts,
                    isSuspended: raw.isStopped
                )
                monitored.append(proc)
                continue
            }

            // Case C: Detached/orphaned process previously seen under a live agent
            if let origin = originHistory[identity] {
                let lineage = origin.originalLineagePrefix + ["(detached)", raw.name]
                let proc = MonitoredProcess(
                    identity: identity,
                    pid: raw.pid,
                    ppid: raw.ppid,
                    pgid: raw.pgid,
                    name: raw.name,
                    executablePath: raw.executablePath,
                    commandLine: raw.commandLine,
                    arguments: raw.arguments,
                    workingDirectory: raw.workingDirectory.isEmpty ? origin.projectWorkingDirectory : raw.workingDirectory,
                    startDate: raw.startDate,
                    role: .orphaned,
                    agentKind: origin.agentKind,
                    agentRootIdentity: origin.agentRootIdentity,
                    harnessKind: origin.harnessKind,
                    harnessName: origin.harnessName,
                    paneIdentifier: origin.paneIdentifier,
                    sessionName: origin.sessionName,
                    hostAppName: origin.hostAppName,
                    model: origin.model,
                    contextEnv: raw.contextEnvVars,
                    lineage: lineage,
                    depthFromAgent: 1,
                    cpuPercent: cpuPercent,
                    memoryBytes: raw.memoryFootprintBytes,
                    residentBytes: raw.residentBytes,
                    diskReadBytesPerSec: diskReadPerSec,
                    diskWriteBytesPerSec: diskWritePerSec,
                    threadCount: raw.threadCount,
                    listeningPorts: raw.listeningPorts,
                    isSuspended: raw.isStopped
                )
                monitored.append(proc)
                continue
            }

            // Case D: Pre-existing detached process carrying an agent-spawned env marker (e.g. CLAUDECODE=1)
            if let detachedKind = AgentClassifier.detachedAgentFromEnv(raw) {
                let envHarness = AgentClassifier.harnessFromEnv(raw.contextEnvVars)
                let harnessKind = envHarness?.kind ?? detachedKind
                let harnessName = envHarness?.name ?? detachedKind.displayName
                let host = envHarness?.name ?? AgentClassifier.hostAppNameFromTermProgram(raw.contextEnvVars["TERM_PROGRAM"])
                let model = modelResolver.resolve(for: raw, agentKind: detachedKind, readSessionLogs: readSessionLogs)
                let syntheticRoot = ProcessIdentity(pid: -abs(raw.pgid == 0 ? raw.pid : raw.pgid), startTimeSec: 0, startTimeUsec: 0)
                let prefix = buildLineage(harnessName: harnessName, hostApp: host, agentName: detachedKind.displayName, pathFromAgent: [])
                let lineage = prefix + ["(detached)", raw.name]
                let proc = MonitoredProcess(
                    identity: identity,
                    pid: raw.pid,
                    ppid: raw.ppid,
                    pgid: raw.pgid,
                    name: raw.name,
                    executablePath: raw.executablePath,
                    commandLine: raw.commandLine,
                    arguments: raw.arguments,
                    workingDirectory: raw.workingDirectory,
                    startDate: raw.startDate,
                    role: .orphaned,
                    agentKind: detachedKind,
                    agentRootIdentity: syntheticRoot,
                    harnessKind: harnessKind,
                    harnessName: harnessName,
                    paneIdentifier: envHarness?.paneID,
                    sessionName: extractSessionName(from: raw.contextEnvVars),
                    hostAppName: host,
                    model: model,
                    contextEnv: raw.contextEnvVars,
                    lineage: lineage,
                    depthFromAgent: 1,
                    cpuPercent: cpuPercent,
                    memoryBytes: raw.memoryFootprintBytes,
                    residentBytes: raw.residentBytes,
                    diskReadBytesPerSec: diskReadPerSec,
                    diskWriteBytesPerSec: diskWritePerSec,
                    threadCount: raw.threadCount,
                    listeningPorts: raw.listeningPorts,
                    isSuspended: raw.isStopped
                )
                monitored.append(proc)
                continue
            }

            // Regular non-AI system process
            let proc = MonitoredProcess(
                identity: identity,
                pid: raw.pid,
                ppid: raw.ppid,
                pgid: raw.pgid,
                name: raw.name,
                executablePath: raw.executablePath,
                commandLine: raw.commandLine,
                arguments: raw.arguments,
                workingDirectory: raw.workingDirectory,
                startDate: raw.startDate,
                role: .system,
                agentKind: nil,
                agentRootIdentity: nil,
                harnessKind: nil,
                harnessName: nil,
                paneIdentifier: nil,
                hostAppName: nil,
                model: nil,
                lineage: [raw.name],
                depthFromAgent: 0,
                cpuPercent: cpuPercent,
                memoryBytes: raw.memoryFootprintBytes,
                residentBytes: raw.residentBytes,
                diskReadBytesPerSec: diskReadPerSec,
                diskWriteBytesPerSec: diskWritePerSec,
                threadCount: raw.threadCount,
                listeningPorts: raw.listeningPorts,
                isSuspended: raw.isStopped
            )
            monitored.append(proc)
        }

        // Prune exited processes from caches
        previousSamples = nextSamples
        originHistory = originHistory.filter { liveIdentities.contains($0.key) }

        // 3. Build AgentSessionSummary groups (with parentHarnessSessionID links)
        let sessions = buildAgentSessions(from: monitored)

        // 4. Build ModelSummary rollups
        let modelSummaries = buildModelSummaries(from: sessions)

        // 5. Collect all AI listening ports
        let aiPorts = monitored
            .filter { $0.role.isAIRelated && !$0.listeningPorts.isEmpty }
            .flatMap { proc in proc.listeningPorts.map { PortEntry(port: $0, process: proc) } }
            .sorted { $0.port.port < $1.port.port }

        return MonitorSnapshot(
            timestamp: timestamp,
            system: systemMetrics,
            allProcesses: monitored,
            agentSessions: sessions,
            modelSummaries: modelSummaries,
            aiPorts: aiPorts,
            isDemoData: false
        )
    }

    // MARK: - Helpers

    private func sharedHarnessPriority(_ proc: RawProcessInfo, kind: AgentKind) -> Int {
        let path = proc.executablePath.lowercased()
        let name = proc.name.lowercased()
        switch kind {
        case .herdr:
            if path.contains("/herdr.app/") && name == "herdr" { return 0 }
            if name == "herdr-core" && proc.commandLine.lowercased().contains("launchd") { return 1 }
            if name == "herdr-core" { return 2 }
            return 3
        case .t3Code:
            if path.contains("/t3 code.app/") || path.contains("/t3code.app/") { return 0 }
            if name == "t3" || name == "t3code" { return 1 }
            return 2
        case .ollama:
            if path.contains("/ollama.app/contents/macos/") { return 0 }
            if name == "ollama" { return 1 }
            return 2
        default:
            return 0
        }
    }

    private func resolveHarnessForAgentRoot(
        raw: RawProcessInfo,
        kind: AgentKind,
        byPID: [Int32: RawProcessInfo]
    ) -> HarnessResolution {
        let envHarness = AgentClassifier.harnessFromEnv(raw.contextEnvVars)
        let ancestorHarness = findWorkspaceHarnessAbove(pid: raw.ppid, excluding: kind, byPID: byPID)
        let hostApp = findHostAppAbove(pid: raw.ppid, byPID: byPID)
            ?? AgentClassifier.hostAppNameFromTermProgram(raw.contextEnvVars["TERM_PROGRAM"])

        let paneID = envHarness?.paneID
            ?? raw.contextEnvVars["HERDR_PANE_ID"]
            ?? raw.contextEnvVars["T3CODE_THREAD_ID"]
        let sessName = extractSessionName(from: raw.contextEnvVars)

        // If this coding agent is running inside an orchestrator/IDE harness (e.g. Claude Code inside Herdr or T3 Code),
        // record that orchestrator as its harness.
        if !kind.isWorkspaceHarness {
            if let anc = ancestorHarness {
                return HarnessResolution(
                    harnessKind: anc.kind,
                    harnessName: anc.name,
                    paneIdentifier: paneID,
                    sessionName: sessName,
                    hostAppName: anc.name
                )
            }
            if let env = envHarness, env.kind != kind {
                return HarnessResolution(
                    harnessKind: env.kind,
                    harnessName: env.name,
                    paneIdentifier: paneID,
                    sessionName: sessName,
                    hostAppName: env.name
                )
            }
            // Standalone coding agent (e.g., Hermes or Claude Code in Ghostty / VS Code)
            return HarnessResolution(
                harnessKind: kind,
                harnessName: kind.displayName,
                paneIdentifier: paneID,
                sessionName: sessName,
                hostAppName: hostApp
            )
        }

        // Workspace / IDE harness root (Herdr, T3 Code, Antigravity, Cursor, Windsurf)
        return HarnessResolution(
            harnessKind: kind,
            harnessName: kind.displayName,
            paneIdentifier: paneID,
            sessionName: sessName,
            hostAppName: hostApp
        )
    }

    private func extractSessionName(from env: [String: String]) -> String? {
        let keys = ["HERDR_PANE_NAME", "HERDR_TAB_NAME", "HERDR_SESSION_NAME", "HERDR_WORKSPACE", "T3CODE_THREAD_NAME", "HERMES_PROFILE"]
        for key in keys {
            if let val = env[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !val.isEmpty {
                return val
            }
        }
        return nil
    }

    /// Walks upward from `raw` to find the nearest owning AI agent/harness root.
    /// Stops at bare interactive login shells (`zsh -l`, `bash -l`, etc.) when the ancestor
    /// above that shell is only a workspace/IDE harness (so empty terminal panes and non-AI
    /// human shell commands inside Herdr/Cursor/Antigravity are never misattributed as AI).
    private func findAgentAncestor(
        for raw: RawProcessInfo,
        byPID: [Int32: RawProcessInfo],
        roots: [Int32: RootInfo]
    ) -> (rootPID: Int32, root: RootInfo, chainNames: [String])? {
        let selfIsBareShell = AgentClassifier.isBareInteractiveShell(raw)
        var crossedBareShell = selfIsBareShell
        var cursor = raw.ppid
        var visited = Set<Int32>([raw.pid])
        var intermediates: [String] = []

        while cursor > 1, !visited.contains(cursor) {
            visited.insert(cursor)
            if let root = roots[cursor] {
                // If we passed through (or are) a bare interactive login shell directly under
                // a workspace/IDE harness (e.g. Herdr's 45 idle `/bin/zsh -l` panes), skip it.
                // Actual agents running inside those panes are matched in `roots` BEFORE this shell!
                if crossedBareShell && root.kind.isWorkspaceHarness {
                    return nil
                }
                return (cursor, root, intermediates.reversed())
            }
            guard let parent = byPID[cursor] else { break }
            if AgentClassifier.isBareInteractiveShell(parent) {
                crossedBareShell = true
            }
            intermediates.append(parent.name)
            cursor = parent.ppid
        }
        return nil
    }

    private func findWorkspaceHarnessAbove(
        pid startPID: Int32,
        excluding selfKind: AgentKind,
        byPID: [Int32: RawProcessInfo]
    ) -> (kind: AgentKind, name: String)? {
        var cursor = startPID
        var visited = Set<Int32>()
        while cursor > 1, !visited.contains(cursor), let proc = byPID[cursor] {
            visited.insert(cursor)
            if let harness = AgentClassifier.workspaceHarness(for: proc), harness.kind != selfKind {
                return harness
            }
            cursor = proc.ppid
        }
        return nil
    }

    private func findHostAppAbove(pid startPID: Int32, byPID: [Int32: RawProcessInfo]) -> String? {
        var cursor = startPID
        var visited = Set<Int32>()
        while cursor > 1, !visited.contains(cursor), let proc = byPID[cursor] {
            visited.insert(cursor)
            if let host = AgentClassifier.hostAppName(for: proc) {
                return host
            }
            cursor = proc.ppid
        }
        return nil
    }

    private func buildLineage(
        harnessName: String?,
        hostApp: String?,
        agentName: String,
        pathFromAgent: [String]
    ) -> [String] {
        var result: [String] = []
        if let harnessName, !harnessName.isEmpty, harnessName.lowercased() != agentName.lowercased() {
            result.append(harnessName)
        } else if let hostApp, !hostApp.isEmpty, hostApp.lowercased() != agentName.lowercased() {
            result.append(hostApp)
        }
        result.append(agentName)
        result.append(contentsOf: pathFromAgent)
        return result
    }

    private func buildAgentSessions(from processes: [MonitoredProcess]) -> [AgentSessionSummary] {
        let aiProcs = processes.filter { $0.role.isAIRelated }
        let grouped = Dictionary(grouping: aiProcs) { proc -> ProcessIdentity in
            proc.agentRootIdentity ?? proc.identity
        }

        // First pass: construct base summaries
        struct DraftSession {
            let id: String
            let rootIdentity: ProcessIdentity
            let agentKind: AgentKind
            let model: ModelAttribution
            let harnessKind: AgentKind?
            let harnessName: String?
            let paneIdentifier: String?
            let sessionName: String?
            let hostAppName: String?
            let workingDirectory: String
            let startDate: Date?
            let isOrphanGroup: Bool
            let selfProcess: MonitoredProcess?
            let spawnedProcesses: [MonitoredProcess]
        }

        var drafts: [DraftSession] = []
        for (rootIdentity, group) in grouped {
            let core = group.first { $0.role == .agentCore }
            let spawned = group
                .filter { $0.role != .agentCore }
                .sorted { lhs, rhs in
                    if lhs.role == .orphaned && rhs.role != .orphaned { return true }
                    if lhs.role != .orphaned && rhs.role == .orphaned { return false }
                    if lhs.memoryBytes != rhs.memoryBytes { return lhs.memoryBytes > rhs.memoryBytes }
                    return lhs.cpuPercent > rhs.cpuPercent
                }

            let representative = core ?? spawned.first
            guard let rep = representative, let kind = rep.agentKind else { continue }
            let isOrphanGroup = core == nil
            let model = core?.model ?? rep.model ?? .unknown
            let harnessKind = core?.harnessKind ?? rep.harnessKind
            let harnessName = core?.harnessName ?? rep.harnessName
            let paneID = core?.paneIdentifier ?? rep.paneIdentifier
            let sessName = core?.sessionName ?? rep.sessionName
            let host = core?.hostAppName ?? rep.hostAppName
            let cwd = (core?.workingDirectory.isEmpty == false)
                ? core!.workingDirectory
                : (spawned.first(where: { !$0.workingDirectory.isEmpty })?.workingDirectory ?? "")

            let idString = "\(rootIdentity.pid)-\(rootIdentity.startTimeSec)-\(rootIdentity.startTimeUsec)"
            drafts.append(
                DraftSession(
                    id: idString,
                    rootIdentity: rootIdentity,
                    agentKind: kind,
                    model: model,
                    harnessKind: harnessKind,
                    harnessName: harnessName,
                    paneIdentifier: paneID,
                    sessionName: sessName,
                    hostAppName: host,
                    workingDirectory: cwd,
                    startDate: core?.startDate ?? spawned.compactMap(\.startDate).min(),
                    isOrphanGroup: isOrphanGroup,
                    selfProcess: core,
                    spawnedProcesses: spawned
                )
            )
        }

        // Map live workspace harness kinds (Herdr, T3 Code, Cursor, Antigravity, Windsurf) to their session ID
        // deterministically (lowest PID first) so nested agents never jitter between parent sessions across ticks.
        var harnessSessionByKind: [AgentKind: String] = [:]
        let orderedHarnessDrafts = drafts
            .filter { !$0.isOrphanGroup && $0.agentKind.isWorkspaceHarness }
            .sorted { $0.rootIdentity.pid < $1.rootIdentity.pid }
        for draft in orderedHarnessDrafts {
            if harnessSessionByKind[draft.agentKind] == nil {
                harnessSessionByKind[draft.agentKind] = draft.id
            }
        }

        let summaries = drafts.map { d -> AgentSessionSummary in
            var parentHarnessID: String? = nil
            if let hKind = d.harnessKind,
               hKind != d.agentKind,
               hKind.isWorkspaceHarness,
               !d.isOrphanGroup,
               let targetID = harnessSessionByKind[hKind],
               targetID != d.id {
                parentHarnessID = targetID
            }
            return AgentSessionSummary(
                id: d.id,
                rootIdentity: d.rootIdentity,
                agentKind: d.agentKind,
                model: d.model,
                harnessKind: d.harnessKind,
                harnessName: d.harnessName,
                paneIdentifier: d.paneIdentifier,
                sessionName: d.sessionName,
                parentHarnessSessionID: parentHarnessID,
                hostAppName: d.hostAppName,
                workingDirectory: d.workingDirectory,
                startDate: d.startDate,
                isOrphanGroup: d.isOrphanGroup,
                selfProcess: d.selfProcess,
                spawnedProcesses: d.spawnedProcesses
            )
        }

        return summaries.sorted { lhs, rhs in
            if lhs.isOrphanGroup != rhs.isOrphanGroup { return !lhs.isOrphanGroup }
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes { return lhs.totalMemoryBytes > rhs.totalMemoryBytes }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        }
    }

    private func buildModelSummaries(from sessions: [AgentSessionSummary]) -> [ModelSummary] {
        let grouped = Dictionary(grouping: sessions) { $0.model.displayName }
        return grouped.map { modelName, modelSessions in
            let bestConfidence = modelSessions.map(\.model.confidence).max() ?? .unknown
            var kindSet = Set<AgentKind>()
            var procCount = 0
            var totalCPU = 0.0
            var selfMem: UInt64 = 0
            var spawnedMem: UInt64 = 0
            var disk = 0.0

            for s in modelSessions {
                kindSet.insert(s.agentKind)
                procCount += (s.selfProcess == nil ? 0 : 1) + s.spawnedProcesses.count
                totalCPU += s.totalCPUPercent
                selfMem += s.selfMemoryBytes
                spawnedMem += s.spawnedMemoryBytes
                disk += s.totalDiskReadPerSec + s.totalDiskWritePerSec
            }

            return ModelSummary(
                id: modelName,
                modelName: modelName,
                confidence: bestConfidence,
                agentKinds: Array(kindSet).sorted { $0.displayName < $1.displayName },
                sessionCount: modelSessions.count,
                processCount: procCount,
                totalCPUPercent: totalCPU,
                selfMemoryBytes: selfMem,
                spawnedMemoryBytes: spawnedMem,
                totalDiskBytesPerSec: disk
            )
        }.sorted { lhs, rhs in
            if lhs.totalMemoryBytes != rhs.totalMemoryBytes { return lhs.totalMemoryBytes > rhs.totalMemoryBytes }
            return lhs.totalCPUPercent > rhs.totalCPUPercent
        }
    }
}
