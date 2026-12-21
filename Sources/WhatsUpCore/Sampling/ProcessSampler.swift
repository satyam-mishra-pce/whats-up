import Darwin
import Foundation

/// Low-level macOS process sampler backed by `libproc` and `sysctl`.
/// Does not require root privileges for user-owned processes.
public final class ProcessSampler: @unchecked Sendable {
    /// Strict whitelist of environment variables that identify an active model (never secrets/keys).
    public static let allowedModelEnvKeys: Set<String> = [
        "ANTHROPIC_MODEL",
        "CLAUDE_MODEL",
        "CLAUDE_CODE_MODEL",
        "CLAUDE_CODE_SUBAGENT_MODEL",
        "OPENAI_MODEL",
        "CODEX_MODEL",
        "GEMINI_MODEL",
        "AIDER_MODEL",
        "OPENCODE_MODEL",
        "OLLAMA_MODEL",
        "LLM_MODEL",
        "DEFAULT_MODEL",
        "GOOSE_MODEL",
        "AMP_MODEL",
        "PI_MODEL",
        "PI_DEFAULT_MODEL",
        "PI_PROVIDER",
        "HERMES_MODEL",
        "HERMES_PROVIDER",
        "OPENROUTER_MODEL",
        "CURSOR_MODEL",
        "T3CODE_MODEL"
    ]

    /// Strict whitelist of non-secret environment variables identifying AI harnesses, agents, or terminal hosts.
    public static let allowedContextEnvKeys: Set<String> = [
        "HERDR_ENV",
        "HERDR_PANE_ID",
        "HERDR_PANE_NAME",
        "HERDR_TAB_NAME",
        "HERDR_WORKSPACE",
        "HERDR_SESSION_NAME",
        "T3CODE_HOME",
        "T3CODE_THREAD_ID",
        "T3CODE_THREAD_NAME",
        "T3_CODE_HOME",
        "CLAUDECODE",
        "CLAUDE_CODE_ENTRYPOINT",
        "CODEX_THREAD_ID",
        "CODEX_SANDBOX",
        "PI_CODING_AGENT_DIR",
        "PI_CODING_AGENT_SESSION_DIR",
        "HERMES_HOME",
        "HERMES_PROFILE",
        "HERMES_SESSION_ID",
        "CURSOR_AGENT",
        "ANTIGRAVITY_AGENT",
        "TERM_PROGRAM"
    ]

    private let timebaseNumer: UInt64
    private let timebaseDenom: UInt64
    private let myUID: UInt32
    private let kernelArgMax: Int
    private var maxArgsSize: Int
    private var argsBuffer: [UInt8]
    private var staticCache: [ProcessIdentity: StaticProcessMeta] = [:]
    private var cwdCache: [ProcessIdentity: String] = [:]
    private var portCache: [ProcessIdentity: [ListeningPort]] = [:]
    private var sampleTick: Int = 0

    private struct StaticProcessMeta {
        let executablePath: String
        let arguments: [String]
        let modelEnvVars: [String: String]
        let contextEnvVars: [String: String]
    }

    public init() {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        self.timebaseNumer = info.numer == 0 ? 1 : UInt64(info.numer)
        self.timebaseDenom = info.denom == 0 ? 1 : UInt64(info.denom)
        self.myUID = getuid()

        var mib: [Int32] = [CTL_KERN, KERN_ARGMAX]
        var argmax: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctl(&mib, 2, &argmax, &size, nil, 0) == 0, argmax > 0 {
            self.kernelArgMax = min(Int(argmax), 1024 * 1024)
            self.maxArgsSize = min(Int(argmax), 128 * 1024)
        } else {
            self.kernelArgMax = 256 * 1024
            self.maxArgsSize = 64 * 1024
        }
        self.argsBuffer = [UInt8](repeating: 0, count: self.maxArgsSize)
    }

    /// Samples all accessible running processes on macOS.
    /// - Parameter includePortsForPIDs: Optional hint to inspect listening sockets only when relevant.
    ///   By default inspects ports for all user-owned processes (fast in practice, ~2–4 ms).
    public func sampleAllProcesses(includePorts: Bool = true) -> [RawProcessInfo] {
        sampleTick &+= 1
        let refreshPorts = includePorts && (sampleTick <= 2 || sampleTick % 4 == 0)

        let estimatedCount = proc_listpids(UInt32(PROC_ALL_PIDS), 0, nil, 0)
        guard estimatedCount > 0 else { return [] }

        let bufferCapacity = Int(estimatedCount) + 64
        var pids = [pid_t](repeating: 0, count: bufferCapacity)
        let bytesWritten = proc_listpids(
            UInt32(PROC_ALL_PIDS),
            0,
            &pids,
            Int32(bufferCapacity * MemoryLayout<pid_t>.size)
        )
        guard bytesWritten > 0 else { return [] }
        let count = Int(bytesWritten) / MemoryLayout<pid_t>.size

        var results: [RawProcessInfo] = []
        results.reserveCapacity(count)
        var seenPIDs = Set<pid_t>()
        seenPIDs.reserveCapacity(count)
        var aliveIdentities = Set<ProcessIdentity>()
        aliveIdentities.reserveCapacity(count)

        for index in 0..<count {
            let pid = pids[index]
            if pid <= 0 || !seenPIDs.insert(pid).inserted { continue }
            if let info = sampleProcess(pid: pid, includePorts: includePorts, refreshPorts: refreshPorts) {
                aliveIdentities.insert(ProcessIdentity(pid: info.pid, startTimeSec: info.startTimeSec, startTimeUsec: info.startTimeUsec))
                results.append(info)
            }
        }

        // Prune exited processes from caches
        if staticCache.count > aliveIdentities.count || sampleTick % 16 == 0 {
            staticCache = staticCache.filter { aliveIdentities.contains($0.key) }
            cwdCache = cwdCache.filter { aliveIdentities.contains($0.key) }
            portCache = portCache.filter { aliveIdentities.contains($0.key) }
        }
        return results
    }

    private func sampleProcess(pid: pid_t, includePorts: Bool, refreshPorts: Bool) -> RawProcessInfo? {
        var bsdInfo = proc_bsdinfo()
        let bsdSize = MemoryLayout<proc_bsdinfo>.stride
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, Int32(bsdSize)) == Int32(bsdSize) else {
            return nil
        }

        let name = Self.extractCString(from: bsdInfo.pbi_name)
        let fallbackComm = Self.extractCString(from: bsdInfo.pbi_comm)
        let resolvedName = name.isEmpty ? fallbackComm : name
        let isOwnedByUser = bsdInfo.pbi_uid == myUID
        let identity = ProcessIdentity(
            pid: pid,
            startTimeSec: bsdInfo.pbi_start_tvsec,
            startTimeUsec: bsdInfo.pbi_start_tvusec
        )

        var cpuTimeNs: UInt64 = 0
        var residentBytes: UInt64 = 0
        var threadCount: Int32 = 0
        var taskInfo = proc_taskinfo()
        let taskSize = MemoryLayout<proc_taskinfo>.stride
        if proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, Int32(taskSize)) == Int32(taskSize) {
            let totalTicks = taskInfo.pti_total_user &+ taskInfo.pti_total_system
            cpuTimeNs = ticksToNanoseconds(totalTicks)
            residentBytes = taskInfo.pti_resident_size
            threadCount = taskInfo.pti_threadnum
        }

        var footprintBytes: UInt64 = residentBytes
        var diskReadBytes: UInt64 = 0
        var diskWriteBytes: UInt64 = 0
        var v4 = rusage_info_v4()
        let rusageResult = withUnsafeMutablePointer(to: &v4) { ptr in
            ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rusageBuf in
                proc_pid_rusage(pid, RUSAGE_INFO_V4, rusageBuf)
            }
        }
        if rusageResult == 0 {
            if v4.ri_phys_footprint > 0 {
                footprintBytes = v4.ri_phys_footprint
            }
            diskReadBytes = v4.ri_diskio_bytesread
            diskWriteBytes = v4.ri_diskio_byteswritten
            if cpuTimeNs == 0 {
                cpuTimeNs = ticksToNanoseconds(v4.ri_user_time &+ v4.ri_system_time)
            }
        }

        let meta: StaticProcessMeta
        if let cached = staticCache[identity] {
            meta = cached
        } else {
            let executablePath = readExecutablePath(pid: pid)
            var arguments: [String] = []
            var modelEnvVars: [String: String] = [:]
            var contextEnvVars: [String: String] = [:]
            if isOwnedByUser {
                let procArgs = readArgumentsAndWhitelistedEnv(pid: pid)
                arguments = procArgs.arguments
                modelEnvVars = procArgs.modelEnvVars
                contextEnvVars = procArgs.contextEnvVars
            }
            meta = StaticProcessMeta(
                executablePath: executablePath,
                arguments: arguments,
                modelEnvVars: modelEnvVars,
                contextEnvVars: contextEnvVars
            )
            // Avoid permanently caching transient empty metadata during execve()
            if !executablePath.isEmpty || !arguments.isEmpty {
                staticCache[identity] = meta
            }
        }

        var workingDirectory = ""
        if isOwnedByUser {
            if refreshPorts || cwdCache[identity] == nil {
                let freshCWD = readWorkingDirectory(pid: pid)
                cwdCache[identity] = freshCWD
                workingDirectory = freshCWD
            } else {
                workingDirectory = cwdCache[identity] ?? ""
            }
        }

        var ports: [ListeningPort] = []
        if isOwnedByUser && includePorts {
            if refreshPorts || portCache[identity] == nil {
                let scanned = readListeningPorts(pid: pid)
                portCache[identity] = scanned
                ports = scanned
            } else {
                ports = portCache[identity] ?? []
            }
        }

        let displayName: String
        if !meta.executablePath.isEmpty {
            let last = (meta.executablePath as NSString).lastPathComponent
            displayName = last.isEmpty ? resolvedName : last
        } else {
            displayName = resolvedName
        }

        return RawProcessInfo(
            pid: pid,
            ppid: Int32(bsdInfo.pbi_ppid),
            pgid: Int32(bsdInfo.pbi_pgid),
            uid: bsdInfo.pbi_uid,
            startTimeSec: bsdInfo.pbi_start_tvsec,
            startTimeUsec: bsdInfo.pbi_start_tvusec,
            name: displayName,
            executablePath: meta.executablePath,
            arguments: meta.arguments,
            modelEnvVars: meta.modelEnvVars,
            contextEnvVars: meta.contextEnvVars,
            workingDirectory: workingDirectory,
            cpuTimeNs: cpuTimeNs,
            memoryFootprintBytes: footprintBytes,
            residentBytes: residentBytes,
            diskReadBytes: diskReadBytes,
            diskWriteBytes: diskWriteBytes,
            threadCount: threadCount,
            listeningPorts: ports,
            isStopped: bsdInfo.pbi_status == 4 // SSTOP
        )
    }

    private func ticksToNanoseconds(_ ticks: UInt64) -> UInt64 {
        if timebaseNumer == timebaseDenom { return ticks }
        let (hi, lo) = ticks.multipliedFullWidth(by: timebaseNumer)
        if hi == 0 {
            return lo / timebaseDenom
        }
        return (ticks / timebaseDenom) &* timebaseNumer
    }

    private func readExecutablePath(pid: pid_t) -> String {
        let maxPath = Int(MAXPATHLEN) * 4
        var buffer = [CChar](repeating: 0, count: maxPath)
        let length = proc_pidpath(pid, &buffer, UInt32(maxPath))
        guard length > 0 else { return "" }
        return buffer.withUnsafeBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return "" }
            return String(cString: base)
        }
    }

    private func readWorkingDirectory(pid: pid_t) -> String {
        var vnodeInfo = proc_vnodepathinfo()
        let size = MemoryLayout<proc_vnodepathinfo>.stride
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &vnodeInfo, Int32(size)) == Int32(size) else {
            return ""
        }
        return Self.extractCString(from: vnodeInfo.pvi_cdir.vip_path)
    }

    private func readArgumentsAndWhitelistedEnv(pid: pid_t) -> (
        arguments: [String],
        modelEnvVars: [String: String],
        contextEnvVars: [String: String]
    ) {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = maxArgsSize
        if argsBuffer.count < maxArgsSize {
            argsBuffer = [UInt8](repeating: 0, count: maxArgsSize)
        }
        var rc = sysctl(&mib, 3, &argsBuffer, &size, nil, 0)
        if rc != 0, errno == ENOMEM, maxArgsSize < kernelArgMax {
            maxArgsSize = kernelArgMax
            argsBuffer = [UInt8](repeating: 0, count: maxArgsSize)
            size = maxArgsSize
            rc = sysctl(&mib, 3, &argsBuffer, &size, nil, 0)
        }
        guard rc == 0, size > MemoryLayout<Int32>.size else {
            return ([], [:], [:])
        }

        let argc: Int32 = argsBuffer.withUnsafeBytes { raw in
            raw.loadUnaligned(as: Int32.self)
        }
        guard argc >= 0, argc < 4096 else {
            return ([], [:], [:])
        }

        var cursor = MemoryLayout<Int32>.size
        while cursor < size && argsBuffer[cursor] != 0 { cursor += 1 }
        while cursor < size && argsBuffer[cursor] == 0 { cursor += 1 }

        var args: [String] = []
        args.reserveCapacity(min(Int(argc), 64))
        for _ in 0..<argc {
            guard cursor < size else { break }
            let start = cursor
            while cursor < size && argsBuffer[cursor] != 0 { cursor += 1 }
            if cursor > start {
                let slice = argsBuffer[start..<cursor]
                if let str = String(bytes: slice, encoding: .utf8) {
                    args.append(str)
                }
            }
            cursor += 1
        }

        var modelEnv: [String: String] = [:]
        var contextEnv: [String: String] = [:]
        while cursor < size {
            let start = cursor
            while cursor < size && argsBuffer[cursor] != 0 { cursor += 1 }
            if cursor == start { break }
            let slice = argsBuffer[start..<cursor]
            if let eqOffset = slice.firstIndex(of: UInt8(ascii: "=")) {
                let keySlice = slice[start..<eqOffset]
                if let key = String(bytes: keySlice, encoding: .utf8) {
                    let isModel = Self.allowedModelEnvKeys.contains(key)
                    let isContext = !isModel && Self.allowedContextEnvKeys.contains(key)
                    if isModel || isContext {
                        let valStart = slice.index(after: eqOffset)
                        let valSlice = slice[valStart..<cursor]
                        if let val = String(bytes: valSlice, encoding: .utf8), !val.isEmpty {
                            if isModel {
                                modelEnv[key] = val
                            } else {
                                contextEnv[key] = val
                            }
                        }
                    }
                }
            }
            cursor += 1
        }

        return (args, modelEnv, contextEnv)
    }

    private static func fileDescriptors(pid: pid_t) -> ArraySlice<proc_fdinfo> {
        let estimatedBytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard estimatedBytes > 0 else { return [] }

        let fdStride = MemoryLayout<proc_fdinfo>.stride
        let capacity = (Int(estimatedBytes) / fdStride) + 16
        var fdInfos = [proc_fdinfo](repeating: proc_fdinfo(), count: capacity)
        let actualBytes = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fdInfos, Int32(capacity * fdStride))
        guard actualBytes > 0 else { return [] }
        return fdInfos.prefix(Int(actualBytes) / fdStride)
    }

    /// Identify sessions owned by this process without opening any transcripts.
    static func codexRolloutPaths(pid: pid_t, sessionsDirectory: String) -> Set<String> {
        var paths = Set<String>()
        let size = Int32(MemoryLayout<vnode_fdinfowithpath>.stride)
        for fd in fileDescriptors(pid: pid) where fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) {
            var info = vnode_fdinfowithpath()
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &info, size) == size else { continue }
            let path = extractCString(from: info.pvip.vip_path)
            guard path.hasPrefix(sessionsDirectory + "/"), path.hasSuffix(".jsonl"),
                  (path as NSString).lastPathComponent.hasPrefix("rollout-") else { continue }
            paths.insert(path)
        }
        return paths
    }

    private func readListeningPorts(pid: pid_t) -> [ListeningPort] {
        var ports: [ListeningPort] = []
        var seen = Set<ListeningPort>()
        let sockSize = Int32(MemoryLayout<socket_fdinfo>.stride)

        for fd in Self.fileDescriptors(pid: pid) {
            guard fd.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) else { continue }
            var sockInfo = socket_fdinfo()
            guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDSOCKETINFO, &sockInfo, sockSize) == sockSize else {
                continue
            }

            let family = sockInfo.psi.soi_family
            guard family == AF_INET || family == AF_INET6 else { continue }

            let kind = sockInfo.psi.soi_kind
            if kind == SOCKINFO_TCP {
                let tcpState = sockInfo.psi.soi_proto.pri_tcp.tcpsi_state
                guard tcpState == TSI_S_LISTEN else { continue }
                let rawPort = UInt16(sockInfo.psi.soi_proto.pri_tcp.tcpsi_ini.insi_lport & 0xFFFF)
                let port = UInt16(bigEndian: rawPort)
                guard port > 0 else { continue }
                let addr = formatSocketAddress(family: family, inInfo: sockInfo.psi.soi_proto.pri_tcp.tcpsi_ini)
                let entry = ListeningPort(port: port, protocolName: "TCP", address: addr)
                if seen.insert(entry).inserted {
                    ports.append(entry)
                }
            } else if kind == SOCKINFO_IN {
                // Capture bound UDP ports only if non-ephemeral or explicitly bound (< 49152)
                let rawPort = UInt16(sockInfo.psi.soi_proto.pri_in.insi_lport & 0xFFFF)
                let port = UInt16(bigEndian: rawPort)
                let remotePort = sockInfo.psi.soi_proto.pri_in.insi_fport
                guard port > 0, port < 49152, remotePort == 0 else { continue }
                let addr = formatSocketAddress(family: family, inInfo: sockInfo.psi.soi_proto.pri_in)
                let entry = ListeningPort(port: port, protocolName: "UDP", address: addr)
                if seen.insert(entry).inserted {
                    ports.append(entry)
                }
            }
        }

        return ports.sorted { $0.port < $1.port }
    }

    private func formatSocketAddress(family: Int32, inInfo: in_sockinfo) -> String {
        var addrBuf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
        if family == AF_INET {
            var v4 = inInfo.insi_laddr.ina_46.i46a_addr4
            if inet_ntop(AF_INET, &v4, &addrBuf, socklen_t(addrBuf.count)) != nil {
                return addrBuf.withUnsafeBufferPointer { ptr in
                    guard let base = ptr.baseAddress else { return "0.0.0.0" }
                    return String(cString: base)
                }
            }
            return "0.0.0.0"
        } else {
            var v6 = inInfo.insi_laddr.ina_6
            if inet_ntop(AF_INET6, &v6, &addrBuf, socklen_t(addrBuf.count)) != nil {
                return addrBuf.withUnsafeBufferPointer { ptr in
                    guard let base = ptr.baseAddress else { return "::" }
                    return String(cString: base)
                }
            }
            return "::"
        }
    }

    private static func extractCString<T>(from tuple: T) -> String {
        withUnsafeBytes(of: tuple) { raw in
            let bytes = raw.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self)
        }
    }
}
