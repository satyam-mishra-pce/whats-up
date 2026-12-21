import Foundation

// MARK: - Identity

/// Stable process identity guarding against PID reuse across polling ticks.
public struct ProcessIdentity: Hashable, Sendable, Codable {
    public let pid: Int32
    public let startTimeSec: UInt64
    public let startTimeUsec: UInt64

    public init(pid: Int32, startTimeSec: UInt64, startTimeUsec: UInt64) {
        self.pid = pid
        self.startTimeSec = startTimeSec
        self.startTimeUsec = startTimeUsec
    }
}

// MARK: - Raw Snapshot from Darwin/libproc

public struct ListeningPort: Hashable, Sendable, Codable, Identifiable {
    public let port: UInt16
    public let protocolName: String // "TCP" or "UDP"
    public let address: String      // e.g. "127.0.0.1", "0.0.0.0", "::"

    public var id: String { "\(protocolName):\(address):\(port)" }

    public var displayAddress: String {
        if address == "0.0.0.0" || address == "::" || address == "*" {
            return "localhost:\(port)"
        }
        return "\(address):\(port)"
    }

    public var isLANExposed: Bool {
        address == "0.0.0.0" || address == "::" || address == "*"
    }

    public init(port: UInt16, protocolName: String, address: String) {
        self.port = port
        self.protocolName = protocolName
        self.address = address
    }
}

public struct RawProcessInfo: Sendable {
    public let pid: Int32
    public let ppid: Int32
    public let pgid: Int32
    public let uid: UInt32
    public let startTimeSec: UInt64
    public let startTimeUsec: UInt64
    public let name: String
    public let executablePath: String
    public let arguments: [String]
    /// Whitelisted model-identifying environment variables only. Never stores secrets or keys.
    public let modelEnvVars: [String: String]
    /// Whitelisted non-secret harness/agent context markers (e.g. HERDR_ENV, CLAUDECODE, TERM_PROGRAM).
    public let contextEnvVars: [String: String]
    public let workingDirectory: String
    public let cpuTimeNs: UInt64
    public let memoryFootprintBytes: UInt64
    public let residentBytes: UInt64
    public let diskReadBytes: UInt64
    public let diskWriteBytes: UInt64
    public let threadCount: Int32
    public let listeningPorts: [ListeningPort]
    public let isStopped: Bool

    public var identity: ProcessIdentity {
        ProcessIdentity(pid: pid, startTimeSec: startTimeSec, startTimeUsec: startTimeUsec)
    }

    public var commandLine: String {
        if arguments.isEmpty { return name }
        return arguments.joined(separator: " ")
    }

    public var startDate: Date? {
        guard startTimeSec > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(startTimeSec) + TimeInterval(startTimeUsec) / 1_000_000.0)
    }

    public init(
        pid: Int32,
        ppid: Int32,
        pgid: Int32,
        uid: UInt32,
        startTimeSec: UInt64,
        startTimeUsec: UInt64,
        name: String,
        executablePath: String,
        arguments: [String],
        modelEnvVars: [String: String] = [:],
        contextEnvVars: [String: String] = [:],
        workingDirectory: String = "",
        cpuTimeNs: UInt64,
        memoryFootprintBytes: UInt64,
        residentBytes: UInt64,
        diskReadBytes: UInt64,
        diskWriteBytes: UInt64,
        threadCount: Int32,
        listeningPorts: [ListeningPort] = [],
        isStopped: Bool = false
    ) {
        self.pid = pid
        self.ppid = ppid
        self.pgid = pgid
        self.uid = uid
        self.startTimeSec = startTimeSec
        self.startTimeUsec = startTimeUsec
        self.name = name
        self.executablePath = executablePath
        self.arguments = arguments
        self.modelEnvVars = modelEnvVars
        self.contextEnvVars = contextEnvVars
        self.workingDirectory = workingDirectory
        self.cpuTimeNs = cpuTimeNs
        self.memoryFootprintBytes = memoryFootprintBytes
        self.residentBytes = residentBytes
        self.diskReadBytes = diskReadBytes
        self.diskWriteBytes = diskWriteBytes
        self.threadCount = threadCount
        self.listeningPorts = listeningPorts
        self.isStopped = isStopped
    }
}

// MARK: - AI Classification

public enum AgentCategory: String, Sendable, Codable, Hashable {
    case harness = "Harness"
    case ideHarness = "IDE Harness"
    case codingAgent = "Coding Agent"
    case localRuntime = "Local Runtime"
    case unknown = "Unknown AI"
}

public enum AgentKind: String, CaseIterable, Sendable, Codable, Identifiable {
    case antigravity = "antigravity"
    case cursor = "cursor"
    case t3Code = "t3_code"
    case codex = "codex"
    case claudeCode = "claude_code"
    case pi = "pi"
    case hermes = "hermes"
    case herdr = "herdr"
    case geminiCLI = "gemini_cli"
    case windsurf = "windsurf"
    case aider = "aider"
    case openCode = "opencode"
    case goose = "goose"
    case amp = "amp"
    case copilot = "copilot"
    case ollama = "ollama"
    case llamaCpp = "llama_cpp"
    case lmStudio = "lm_studio"
    case mlx = "mlx"
    case unknownAI = "unknown_ai"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .antigravity: "Antigravity"
        case .cursor: "Cursor"
        case .t3Code: "T3 Code"
        case .codex: "Codex"
        case .claudeCode: "Claude Code"
        case .pi: "Pi"
        case .hermes: "Hermes"
        case .herdr: "Herdr"
        case .geminiCLI: "Gemini CLI"
        case .windsurf: "Windsurf"
        case .aider: "Aider"
        case .openCode: "OpenCode"
        case .goose: "Goose"
        case .amp: "Amp"
        case .copilot: "GitHub Copilot"
        case .ollama: "Ollama"
        case .llamaCpp: "llama.cpp"
        case .lmStudio: "LM Studio"
        case .mlx: "MLX Server"
        case .unknownAI: "Unknown AI"
        }
    }

    public var shortName: String {
        switch self {
        case .antigravity: "Antigravity"
        case .cursor: "Cursor"
        case .t3Code: "T3 Code"
        case .codex: "Codex"
        case .claudeCode: "Claude"
        case .pi: "Pi"
        case .hermes: "Hermes"
        case .herdr: "Herdr"
        case .geminiCLI: "Gemini"
        case .windsurf: "Windsurf"
        case .aider: "Aider"
        case .openCode: "OpenCode"
        case .goose: "Goose"
        case .amp: "Amp"
        case .copilot: "Copilot"
        case .ollama: "Ollama"
        case .llamaCpp: "llama.cpp"
        case .lmStudio: "LM Studio"
        case .mlx: "MLX"
        case .unknownAI: "AI"
        }
    }

    public var symbolName: String {
        switch self {
        case .antigravity: "orbit"
        case .cursor: "cursorarrow.rays"
        case .t3Code: "square.stack.3d.up.fill"
        case .codex: "terminal.fill"
        case .claudeCode: "sparkle"
        case .pi: "pi"
        case .hermes: "paperplane.fill"
        case .herdr: "rectangle.3.group.fill"
        case .geminiCLI: "sparkles"
        case .windsurf: "wind"
        case .aider: "wrench.and.screwdriver.fill"
        case .openCode: "chevron.left.forwardslash.chevron.right"
        case .goose: "bird.fill"
        case .amp: "bolt.fill"
        case .copilot: "cpu.fill"
        case .ollama: "shippingbox.fill"
        case .llamaCpp: "memorychip.fill"
        case .lmStudio: "cube.fill"
        case .mlx: "brain.head.profile"
        case .unknownAI: "cpu"
        }
    }

    public var accentHex: String {
        switch self {
        case .antigravity: "#7B61FF"
        case .cursor: "#38BDF8"
        case .t3Code: "#A855F7"
        case .codex: "#10A37F"
        case .claudeCode: "#E07A4B"
        case .pi: "#F43F5E"
        case .hermes: "#3B82F6"
        case .herdr: "#06B6D4"
        case .geminiCLI: "#4E8DF5"
        case .windsurf: "#14B8A6"
        case .aider: "#F59E0B"
        case .openCode: "#EC4899"
        case .goose: "#A3E635"
        case .amp: "#F97316"
        case .copilot: "#6366F1"
        case .ollama: "#94A3B8"
        case .llamaCpp: "#8B5CF6"
        case .lmStudio: "#22C55E"
        case .mlx: "#FB7185"
        case .unknownAI: "#64748B"
        }
    }

    public var category: AgentCategory {
        switch self {
        case .herdr, .t3Code:
            .harness
        case .antigravity, .cursor, .windsurf:
            .ideHarness
        case .ollama, .llamaCpp, .lmStudio, .mlx:
            .localRuntime
        case .unknownAI:
            .unknown
        default:
            .codingAgent
        }
    }

    /// True for multi-agent orchestrator / AI IDE harnesses that can host other agents inside them.
    public var isWorkspaceHarness: Bool {
        category == .harness || category == .ideHarness
    }

    /// True for singleton desktop + background daemon runtimes that should unify into one harness root.
    public var isSharedRuntimeHarness: Bool {
        switch self {
        case .herdr, .t3Code, .ollama: true
        default: false
        }
    }

    public var isLocalInference: Bool {
        category == .localRuntime
    }

    public var categoryLabel: String {
        category.rawValue
    }
}

public enum ModelConfidence: String, Sendable, Codable, Comparable {
    case cliFlag = "CLI Flag"
    case sessionLog = "Session Log"
    case envVar = "Env Var"
    case config = "Config"
    case heuristic = "Heuristic"
    case unknown = "Unknown"

    private var rank: Int {
        switch self {
        case .cliFlag: 5
        case .sessionLog: 4
        case .envVar: 3
        case .config: 2
        case .heuristic: 1
        case .unknown: 0
        }
    }

    public static func < (lhs: ModelConfidence, rhs: ModelConfidence) -> Bool {
        lhs.rank < rhs.rank
    }
}

public struct ModelAttribution: Hashable, Sendable, Codable {
    public let modelName: String
    public let confidence: ModelConfidence
    public let sourceDetail: String

    public static let unknown = ModelAttribution(
        modelName: "Unknown Model",
        confidence: .unknown,
        sourceDetail: "No model flag, env var, or local session metadata detected"
    )

    public init(modelName: String, confidence: ModelConfidence, sourceDetail: String) {
        self.modelName = modelName
        self.confidence = confidence
        self.sourceDetail = sourceDetail
    }

    public var displayName: String {
        if modelName.isEmpty { return "Unknown Model" }
        return modelName
    }
}

public enum ProcessRole: String, Sendable, Codable, CaseIterable {
    case agentCore = "Agent"
    case spawned = "Spawned"
    case orphaned = "Orphaned"
    case system = "System"

    public var isAIRelated: Bool {
        self != .system
    }
}

/// User-facing semantic category for every AI-attributed process.
public enum ProcessCategory: String, CaseIterable, Sendable, Codable, Identifiable, Hashable {
    case harness = "Harness"
    case agent = "Agent"
    case localLLM = "Local LLM"
    case devServer = "Dev Server"
    case buildAndTest = "Build & Test"
    case mcpTool = "MCP / Tool"
    case runtime = "Runtime"
    case orphan = "Orphan"

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .harness: "Harness"
        case .agent: "Agent"
        case .localLLM: "Local LLM"
        case .devServer: "Server"
        case .buildAndTest: "Build"
        case .mcpTool: "MCP"
        case .runtime: "Runtime"
        case .orphan: "Orphan"
        }
    }

    public var pluralLabel: String {
        switch self {
        case .harness: "Harnesses"
        case .agent: "Agents"
        case .localLLM: "Local LLMs"
        case .devServer: "Servers"
        case .buildAndTest: "Builds"
        case .mcpTool: "MCP"
        case .runtime: "Runtime"
        case .orphan: "Orphans"
        }
    }

    public var symbolName: String {
        switch self {
        case .harness: "macwindow.on.rectangle"
        case .agent: "sparkles"
        case .localLLM: "cpu.fill"
        case .devServer: "globe"
        case .buildAndTest: "hammer.fill"
        case .mcpTool: "cable.connector"
        case .runtime: "gearshape"
        case .orphan: "exclamationmark.triangle.fill"
        }
    }
}

/// Level-2 non-agent service grouping inside a Harness in the default hierarchy tree.
public enum HarnessServiceBucketKind: String, CaseIterable, Sendable, Codable, Identifiable, Hashable {
    case coreRuntime = "core_runtime"
    case mcpAndLanguage = "mcp_language"
    case devServers = "dev_servers"
    case buildAndTest = "build_test"
    case uiAndHelpers = "ui_helpers"
    case orphaned = "orphaned"
    case otherServices = "other_services"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .coreRuntime: "Core Runtime"
        case .mcpAndLanguage: "MCP & Language Servers"
        case .devServers: "Dev Servers"
        case .buildAndTest: "Build & Test"
        case .uiAndHelpers: "UI & Helpers"
        case .orphaned: "Orphaned Services"
        case .otherServices: "Other Services"
        }
    }

    public var compactTitle: String {
        switch self {
        case .coreRuntime: "Core Runtime"
        case .mcpAndLanguage: "MCP & LSP"
        case .devServers: "Dev Servers"
        case .buildAndTest: "Build & Test"
        case .uiAndHelpers: "UI & Helpers"
        case .orphaned: "Orphaned"
        case .otherServices: "Other Services"
        }
    }

    public var symbolName: String {
        switch self {
        case .coreRuntime: "macwindow"
        case .mcpAndLanguage: "cable.connector"
        case .devServers: "globe"
        case .buildAndTest: "hammer.fill"
        case .uiAndHelpers: "square.grid.2x2"
        case .orphaned: "exclamationmark.triangle.fill"
        case .otherServices: "gearshape.2"
        }
    }

    public var processCategory: ProcessCategory {
        switch self {
        case .coreRuntime: .harness
        case .mcpAndLanguage: .mcpTool
        case .devServers: .devServer
        case .buildAndTest: .buildAndTest
        case .uiAndHelpers: .runtime
        case .orphaned: .orphan
        case .otherServices: .runtime
        }
    }
}

public enum MemoryPressureLevel: Int, Sendable, Codable, Hashable {
    case normal = 1
    case warn = 2
    case critical = 4

    public var label: String {
        switch self {
        case .normal: "Normal"
        case .warn: "Elevated"
        case .critical: "High"
        }
    }
}

public enum ThermalLevel: Int, Sendable, Codable, Hashable {
    case nominal = 0
    case fair = 1
    case serious = 2
    case critical = 3

    public var label: String {
        switch self {
        case .nominal: "Cool"
        case .fair: "Warm"
        case .serious: "Hot"
        case .critical: "Throttling"
        }
    }
}

// MARK: - Enriched Process & Rollups

public struct MonitoredProcess: Identifiable, Hashable, Sendable {
    public let identity: ProcessIdentity
    public var id: ProcessIdentity { identity }
    public let pid: Int32
    public let ppid: Int32
    public let pgid: Int32
    public let name: String
    public let executablePath: String
    public let commandLine: String
    public let arguments: [String]
    public let workingDirectory: String
    public let startDate: Date?
    public let role: ProcessRole
    public let agentKind: AgentKind?
    public let agentRootIdentity: ProcessIdentity?
    /// AI harness/orchestrator hosting this agent (e.g. Herdr, T3 Code, Cursor, Antigravity, or self-harness).
    public let harnessKind: AgentKind?
    public let harnessName: String?
    /// Optional non-secret pane or thread ID from the harness (e.g. `w1:p2` from Herdr).
    public let paneIdentifier: String?
    /// Optional non-secret user-assigned pane/tab/workspace/profile name (e.g. from Herdr/T3/Hermes).
    public let sessionName: String?
    public let hostAppName: String?
    public let model: ModelAttribution?
    /// Whitelisted non-secret harness/agent context markers for transparent inspection.
    public let contextEnv: [String: String]
    /// Ancestry breadcrumb from host app / agent down to this process.
    public let lineage: [String]
    /// Human-readable depth relative to the owning agent root (0 for agent core).
    public let depthFromAgent: Int

    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let residentBytes: UInt64
    public let diskReadBytesPerSec: Double
    public let diskWriteBytesPerSec: Double
    public let threadCount: Int32
    public let listeningPorts: [ListeningPort]
    /// True if process is currently suspended via `SIGSTOP`.
    public let isSuspended: Bool

    /// Semantic user-facing category for badges, icons, and filtering.
    public var category: ProcessCategory {
        if role == .orphaned { return .orphan }
        if role == .agentCore {
            if let kind = agentKind {
                if kind.isLocalInference { return .localLLM }
                if kind.isWorkspaceHarness { return .harness }
                if kind != .unknownAI { return .agent }
            }
        }
        let lowerName = name.lowercased()
        let lowerCmd = commandLine.lowercased()
        if lowerCmd.contains("modelcontextprotocol") || lowerCmd.contains("mcp-server") ||
            lowerCmd.contains("fastmcp") || lowerCmd.contains("claude-openai-proxy") ||
            lowerName.hasPrefix("language_server") {
            return .mcpTool
        }
        let buildTools = [
            "cargo", "rustc", "vitest", "jest", "playwright", "pytest",
            "tsc", "webpack", "esbuild", "turbopack", "eslint", "swift",
            "clang", "gcc", "gradle", "mvn", "go test", "go build", "make", "cmake"
        ]
        if listeningPorts.isEmpty && buildTools.contains(where: { lowerName == $0 || lowerCmd.contains($0) }) {
            return .buildAndTest
        }
        if !listeningPorts.isEmpty ||
            lowerCmd.contains("next dev") || lowerCmd.contains(".bin/next") ||
            (lowerCmd.contains("vite") && !lowerCmd.contains("vitest")) || lowerCmd.contains("storybook") ||
            lowerCmd.contains("uvicorn") || lowerCmd.contains("gunicorn") ||
            lowerCmd.contains("fastapi") || lowerCmd.contains("rails server") {
            return .devServer
        }
        if buildTools.contains(where: { lowerName == $0 || lowerCmd.contains($0) }) {
            return .buildAndTest
        }
        return .runtime
    }

    /// Classifies a non-agent harness/background process into a Level-2 tree service category.
    public var serviceBucketKind: HarnessServiceBucketKind {
        if role == .orphaned { return .orphaned }
        let lowerName = name.lowercased()
        let lowerCmd = commandLine.lowercased()

        if lowerCmd.contains("sidecar_sdk") ||
            lowerName.contains("sidecar") ||
            lowerName.hasPrefix("language_server") ||
            lowerCmd.contains("modelcontextprotocol") ||
            lowerCmd.contains("mcp-server") ||
            lowerCmd.contains("fastmcp") ||
            lowerCmd.contains("claude-openai-proxy") {
            return .mcpAndLanguage
        }

        if lowerName.contains("helper") ||
            lowerCmd.contains("--type=gpu-process") ||
            lowerCmd.contains("--type=renderer") ||
            lowerCmd.contains("--type=utility") ||
            lowerCmd.contains("extensionhost") ||
            lowerCmd.contains("network.mojom") ||
            lowerCmd.contains("service-sandbox-type=network") {
            return .uiAndHelpers
        }

        if role == .agentCore ||
            lowerName == "herdr-core" ||
            ((lowerName == "t3" || lowerName == "t3code") && lowerCmd.contains("serve")) {
            return .coreRuntime
        }

        switch category {
        case .mcpTool:
            return .mcpAndLanguage
        case .devServer:
            return .devServers
        case .buildAndTest:
            return .buildAndTest
        case .orphan:
            return .orphaned
        default:
            return .otherServices
        }
    }

    /// True if this process is a likely dev server, build runner, test suite, or runtime.
    public var isServerOrTool: Bool {
        if !listeningPorts.isEmpty { return true }
        let lower = name.lowercased()
        return ["node", "bun", "deno", "python", "python3", "uvicorn", "gunicorn",
                "ruby", "rails", "go", "cargo", "rustc", "vite", "next", "esbuild",
                "tsc", "webpack", "pytest", "jest", "vitest", "java", "gradle",
                "docker", "postgres", "redis", "nginx"].contains { lower.contains($0) }
    }

    public var projectName: String {
        guard !workingDirectory.isEmpty else { return "" }
        let url = URL(fileURLWithPath: workingDirectory)
        let last = url.lastPathComponent
        if last.isEmpty || last == "/" { return workingDirectory }
        return last
    }

    public var diskTotalBytesPerSec: Double {
        diskReadBytesPerSec + diskWriteBytesPerSec
    }

    public var shortCommand: String {
        if arguments.isEmpty { return name }
        let joined = arguments.joined(separator: " ")
        if joined.count <= 140 { return joined }
        return String(joined.prefix(137)) + "…"
    }

    public init(
        identity: ProcessIdentity,
        pid: Int32,
        ppid: Int32,
        pgid: Int32,
        name: String,
        executablePath: String,
        commandLine: String,
        arguments: [String],
        workingDirectory: String,
        startDate: Date?,
        role: ProcessRole,
        agentKind: AgentKind?,
        agentRootIdentity: ProcessIdentity?,
        harnessKind: AgentKind? = nil,
        harnessName: String? = nil,
        paneIdentifier: String? = nil,
        sessionName: String? = nil,
        hostAppName: String?,
        model: ModelAttribution?,
        contextEnv: [String: String] = [:],
        lineage: [String],
        depthFromAgent: Int,
        cpuPercent: Double,
        memoryBytes: UInt64,
        residentBytes: UInt64,
        diskReadBytesPerSec: Double,
        diskWriteBytesPerSec: Double,
        threadCount: Int32,
        listeningPorts: [ListeningPort],
        isSuspended: Bool = false
    ) {
        self.identity = identity
        self.pid = pid
        self.ppid = ppid
        self.pgid = pgid
        self.name = name
        self.executablePath = executablePath
        self.commandLine = commandLine
        self.arguments = arguments
        self.workingDirectory = workingDirectory
        self.startDate = startDate
        self.role = role
        self.agentKind = agentKind
        self.agentRootIdentity = agentRootIdentity
        self.harnessKind = harnessKind
        self.harnessName = harnessName
        self.paneIdentifier = paneIdentifier
        self.sessionName = sessionName
        self.hostAppName = hostAppName
        self.model = model
        self.contextEnv = contextEnv
        self.lineage = lineage
        self.depthFromAgent = depthFromAgent
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.residentBytes = residentBytes
        self.diskReadBytesPerSec = diskReadBytesPerSec
        self.diskWriteBytesPerSec = diskWriteBytesPerSec
        self.threadCount = threadCount
        self.listeningPorts = listeningPorts
        self.isSuspended = isSuspended
    }
}

public struct AgentSessionSummary: Identifiable, Hashable, Sendable {
    public let id: String
    public let rootIdentity: ProcessIdentity
    public let agentKind: AgentKind
    public let model: ModelAttribution
    public let harnessKind: AgentKind?
    public let harnessName: String?
    public let paneIdentifier: String?
    public let sessionName: String?
    /// When this agent runs inside a live workspace harness session (e.g. Herdr, T3 Code, Cursor, Antigravity),
    /// references that parent harness session's `id`.
    public let parentHarnessSessionID: String?
    public let hostAppName: String?
    public let workingDirectory: String
    public let startDate: Date?
    public let isOrphanGroup: Bool

    public let selfProcess: MonitoredProcess?
    public let spawnedProcesses: [MonitoredProcess]

    public var selfCPUPercent: Double { selfProcess?.cpuPercent ?? 0 }
    public var selfMemoryBytes: UInt64 { selfProcess?.memoryBytes ?? 0 }
    public var spawnedCPUPercent: Double { spawnedProcesses.reduce(0) { $0 + $1.cpuPercent } }
    public var spawnedMemoryBytes: UInt64 { spawnedProcesses.reduce(0) { $0 + $1.memoryBytes } }

    public var totalCPUPercent: Double { selfCPUPercent + spawnedCPUPercent }
    public var totalMemoryBytes: UInt64 { selfMemoryBytes + spawnedMemoryBytes }
    public var totalDiskReadPerSec: Double {
        (selfProcess?.diskReadBytesPerSec ?? 0) + spawnedProcesses.reduce(0) { $0 + $1.diskReadBytesPerSec }
    }
    public var totalDiskWritePerSec: Double {
        (selfProcess?.diskWriteBytesPerSec ?? 0) + spawnedProcesses.reduce(0) { $0 + $1.diskWriteBytesPerSec }
    }

    public var allPorts: [ListeningPort] {
        var seen = Set<ListeningPort>()
        var result: [ListeningPort] = []
        if let s = selfProcess {
            for p in s.listeningPorts where seen.insert(p).inserted { result.append(p) }
        }
        for proc in spawnedProcesses {
            for p in proc.listeningPorts where seen.insert(p).inserted { result.append(p) }
        }
        return result.sorted { $0.port < $1.port }
    }

    public var projectName: String {
        if !workingDirectory.isEmpty {
            let last = URL(fileURLWithPath: workingDirectory).lastPathComponent
            if !last.isEmpty && last != "/" { return last }
        }
        return selfProcess?.projectName ?? spawnedProcesses.first(where: { !$0.projectName.isEmpty })?.projectName ?? ""
    }

    public var title: String {
        if isOrphanGroup {
            return "\(agentKind.displayName) (Exited)"
        }
        return agentKind.displayName
    }

    public var subtitle: String {
        var parts: [String] = []
        if let host = hostAppName, !host.isEmpty { parts.append(host) }
        if !projectName.isEmpty { parts.append(projectName) }
        if let pid = selfProcess?.pid { parts.append("PID \(pid)") }
        return parts.joined(separator: " · ")
    }

    public init(
        id: String,
        rootIdentity: ProcessIdentity,
        agentKind: AgentKind,
        model: ModelAttribution,
        harnessKind: AgentKind? = nil,
        harnessName: String? = nil,
        paneIdentifier: String? = nil,
        sessionName: String? = nil,
        parentHarnessSessionID: String? = nil,
        hostAppName: String?,
        workingDirectory: String,
        startDate: Date?,
        isOrphanGroup: Bool,
        selfProcess: MonitoredProcess?,
        spawnedProcesses: [MonitoredProcess]
    ) {
        self.id = id
        self.rootIdentity = rootIdentity
        self.agentKind = agentKind
        self.model = model
        self.harnessKind = harnessKind
        self.harnessName = harnessName
        self.paneIdentifier = paneIdentifier
        self.sessionName = sessionName
        self.parentHarnessSessionID = parentHarnessSessionID
        self.hostAppName = hostAppName
        self.workingDirectory = workingDirectory
        self.startDate = startDate
        self.isOrphanGroup = isOrphanGroup
        self.selfProcess = selfProcess
        self.spawnedProcesses = spawnedProcesses
    }
}

public struct ModelSummary: Identifiable, Hashable, Sendable {
    public let id: String
    public let modelName: String
    public let confidence: ModelConfidence
    public let agentKinds: [AgentKind]
    public let sessionCount: Int
    public let processCount: Int
    public let totalCPUPercent: Double
    public let selfMemoryBytes: UInt64
    public let spawnedMemoryBytes: UInt64
    public let totalDiskBytesPerSec: Double

    public var totalMemoryBytes: UInt64 { selfMemoryBytes + spawnedMemoryBytes }

    public init(
        id: String,
        modelName: String,
        confidence: ModelConfidence,
        agentKinds: [AgentKind],
        sessionCount: Int,
        processCount: Int,
        totalCPUPercent: Double,
        selfMemoryBytes: UInt64,
        spawnedMemoryBytes: UInt64,
        totalDiskBytesPerSec: Double
    ) {
        self.id = id
        self.modelName = modelName
        self.confidence = confidence
        self.agentKinds = agentKinds
        self.sessionCount = sessionCount
        self.processCount = processCount
        self.totalCPUPercent = totalCPUPercent
        self.selfMemoryBytes = selfMemoryBytes
        self.spawnedMemoryBytes = spawnedMemoryBytes
        self.totalDiskBytesPerSec = totalDiskBytesPerSec
    }
}

public struct PortEntry: Identifiable, Hashable, Sendable {
    public let id: String
    public let port: ListeningPort
    public let process: MonitoredProcess

    public init(port: ListeningPort, process: MonitoredProcess) {
        self.id = "\(process.pid):\(port.id)"
        self.port = port
        self.process = process
    }
}

// MARK: - System Metrics & History

public struct SystemMetricsSnapshot: Sendable, Hashable {
    public let chipName: String
    public let coreCount: Int
    public let cpuUserPercent: Double
    public let cpuSystemPercent: Double
    public let cpuIdlePercent: Double

    public let totalMemoryBytes: UInt64
    public let activeMemoryBytes: UInt64
    public let wiredMemoryBytes: UInt64
    public let compressedMemoryBytes: UInt64
    public let freeMemoryBytes: UInt64
    public let swapUsedBytes: UInt64
    public let memoryPressureLevel: MemoryPressureLevel
    public let thermalLevel: ThermalLevel
    public let gpuUtilizationPercent: Double?

    public var cpuTotalPercent: Double {
        min(100, max(0, cpuUserPercent + cpuSystemPercent))
    }

    public var usedMemoryBytes: UInt64 {
        min(totalMemoryBytes, activeMemoryBytes + wiredMemoryBytes + compressedMemoryBytes)
    }

    public var memoryPressureRatio: Double {
        guard totalMemoryBytes > 0 else { return 0 }
        return min(1.0, Double(usedMemoryBytes) / Double(totalMemoryBytes))
    }

    public init(
        chipName: String,
        coreCount: Int,
        cpuUserPercent: Double,
        cpuSystemPercent: Double,
        cpuIdlePercent: Double,
        totalMemoryBytes: UInt64,
        activeMemoryBytes: UInt64,
        wiredMemoryBytes: UInt64,
        compressedMemoryBytes: UInt64,
        freeMemoryBytes: UInt64,
        swapUsedBytes: UInt64 = 0,
        memoryPressureLevel: MemoryPressureLevel = .normal,
        thermalLevel: ThermalLevel = .nominal,
        gpuUtilizationPercent: Double? = nil
    ) {
        self.chipName = chipName
        self.coreCount = coreCount
        self.cpuUserPercent = cpuUserPercent
        self.cpuSystemPercent = cpuSystemPercent
        self.cpuIdlePercent = cpuIdlePercent
        self.totalMemoryBytes = totalMemoryBytes
        self.activeMemoryBytes = activeMemoryBytes
        self.wiredMemoryBytes = wiredMemoryBytes
        self.compressedMemoryBytes = compressedMemoryBytes
        self.freeMemoryBytes = freeMemoryBytes
        self.swapUsedBytes = swapUsedBytes
        self.memoryPressureLevel = memoryPressureLevel
        self.thermalLevel = thermalLevel
        self.gpuUtilizationPercent = gpuUtilizationPercent
    }

    public static let placeholder = SystemMetricsSnapshot(
        chipName: "Apple Silicon",
        coreCount: ProcessInfo.processInfo.activeProcessorCount,
        cpuUserPercent: 0,
        cpuSystemPercent: 0,
        cpuIdlePercent: 100,
        totalMemoryBytes: ProcessInfo.processInfo.physicalMemory,
        activeMemoryBytes: 0,
        wiredMemoryBytes: 0,
        compressedMemoryBytes: 0,
        freeMemoryBytes: ProcessInfo.processInfo.physicalMemory
    )
}

public struct HistoryPoint: Identifiable, Sendable, Hashable, Codable {
    public var id: Date { timestamp }
    public let timestamp: Date
    /// Normalized 0...100 system-wide CPU %
    public let systemCPUPercent: Double
    /// Normalized 0...100 AI self CPU % (scaled to total system capacity)
    public let aiSelfCPUPercent: Double
    /// Normalized 0...100 AI spawned CPU % (scaled to total system capacity)
    public let aiSpawnedCPUPercent: Double

    public let systemUsedMemoryBytes: UInt64
    public let systemTotalMemoryBytes: UInt64
    public let aiSelfMemoryBytes: UInt64
    public let aiSpawnedMemoryBytes: UInt64
    public let swapUsedBytes: UInt64
    public let memoryPressureLevel: MemoryPressureLevel
    public let thermalLevel: ThermalLevel
    public let aiDiskBytesPerSec: Double
    public let topCulpritName: String?
    public let topCulpritAgent: String?
    public let gpuUtilizationPercent: Double?
    public let activeAgentCount: Int
    public let aiProcessCount: Int
    public let orphanCount: Int
    /// Rolled-up Harness / Agent / Local LLM / Orphan attribution active at this timestamp.
    public let owners: [HistoricalOwnerSample]
    /// Top contributing AI processes active at this timestamp.
    public let processes: [HistoricalProcessSample]

    public var aiTotalCPUPercent: Double { aiSelfCPUPercent + aiSpawnedCPUPercent }
    public var aiTotalMemoryBytes: UInt64 { aiSelfMemoryBytes + aiSpawnedMemoryBytes }

    public init(
        timestamp: Date,
        systemCPUPercent: Double,
        aiSelfCPUPercent: Double,
        aiSpawnedCPUPercent: Double,
        systemUsedMemoryBytes: UInt64,
        systemTotalMemoryBytes: UInt64 = 0,
        aiSelfMemoryBytes: UInt64,
        aiSpawnedMemoryBytes: UInt64,
        swapUsedBytes: UInt64 = 0,
        memoryPressureLevel: MemoryPressureLevel = .normal,
        thermalLevel: ThermalLevel = .nominal,
        aiDiskBytesPerSec: Double,
        topCulpritName: String? = nil,
        topCulpritAgent: String? = nil,
        gpuUtilizationPercent: Double? = nil,
        activeAgentCount: Int = 0,
        aiProcessCount: Int = 0,
        orphanCount: Int = 0,
        owners: [HistoricalOwnerSample] = [],
        processes: [HistoricalProcessSample] = []
    ) {
        self.timestamp = timestamp
        self.systemCPUPercent = systemCPUPercent
        self.aiSelfCPUPercent = aiSelfCPUPercent
        self.aiSpawnedCPUPercent = aiSpawnedCPUPercent
        self.systemUsedMemoryBytes = systemUsedMemoryBytes
        self.systemTotalMemoryBytes = systemTotalMemoryBytes
        self.aiSelfMemoryBytes = aiSelfMemoryBytes
        self.aiSpawnedMemoryBytes = aiSpawnedMemoryBytes
        self.swapUsedBytes = swapUsedBytes
        self.memoryPressureLevel = memoryPressureLevel
        self.thermalLevel = thermalLevel
        self.aiDiskBytesPerSec = aiDiskBytesPerSec
        self.topCulpritName = topCulpritName
        self.topCulpritAgent = topCulpritAgent
        self.gpuUtilizationPercent = gpuUtilizationPercent
        self.activeAgentCount = activeAgentCount
        self.aiProcessCount = aiProcessCount
        self.orphanCount = orphanCount
        self.owners = owners
        self.processes = processes
    }
}

public struct MonitorSnapshot: Sendable {
    public let timestamp: Date
    public let system: SystemMetricsSnapshot
    public let allProcesses: [MonitoredProcess]
    public let agentSessions: [AgentSessionSummary]
    public let modelSummaries: [ModelSummary]
    public let aiPorts: [PortEntry]
    public let isDemoData: Bool

    public var aiProcesses: [MonitoredProcess] {
        allProcesses.filter { $0.role.isAIRelated }
    }

    public var orphanedProcesses: [MonitoredProcess] {
        allProcesses.filter { $0.role == .orphaned }
    }

    public var aiSelfCPUPercent: Double {
        allProcesses.filter { $0.role == .agentCore }.reduce(0) { $0 + $1.cpuPercent }
    }

    public var aiSpawnedCPUPercent: Double {
        allProcesses.filter { $0.role == .spawned || $0.role == .orphaned }.reduce(0) { $0 + $1.cpuPercent }
    }

    /// Raw sum across cores (can exceed 100% on multi-core Macs, matching Activity Monitor).
    public var aiTotalCPUPercent: Double {
        aiSelfCPUPercent + aiSpawnedCPUPercent
    }

    /// Normalized 0...100% relative to total machine capacity.
    public var aiNormalizedCPUPercent: Double {
        let cores = max(1, system.coreCount)
        return min(100, aiTotalCPUPercent / Double(cores))
    }

    public var aiSelfMemoryBytes: UInt64 {
        allProcesses.filter { $0.role == .agentCore }.reduce(0) { $0 + $1.memoryBytes }
    }

    public var aiSpawnedMemoryBytes: UInt64 {
        allProcesses.filter { $0.role == .spawned || $0.role == .orphaned }.reduce(0) { $0 + $1.memoryBytes }
    }

    public var aiTotalMemoryBytes: UInt64 {
        aiSelfMemoryBytes + aiSpawnedMemoryBytes
    }

    public var aiTotalDiskBytesPerSec: Double {
        aiProcesses.reduce(0) { $0 + $1.diskTotalBytesPerSec }
    }

    public var activeAgentCount: Int {
        agentSessions.filter { !$0.isOrphanGroup }.count
    }

    public var spawnedProcessCount: Int {
        allProcesses.filter { $0.role == .spawned || $0.role == .orphaned }.count
    }

    public static let empty = MonitorSnapshot(
        timestamp: Date(),
        system: .placeholder,
        allProcesses: [],
        agentSessions: [],
        modelSummaries: [],
        aiPorts: [],
        isDemoData: false
    )

    public init(
        timestamp: Date,
        system: SystemMetricsSnapshot,
        allProcesses: [MonitoredProcess],
        agentSessions: [AgentSessionSummary],
        modelSummaries: [ModelSummary],
        aiPorts: [PortEntry],
        isDemoData: Bool = false
    ) {
        self.timestamp = timestamp
        self.system = system
        self.allProcesses = allProcesses
        self.agentSessions = agentSessions
        self.modelSummaries = modelSummaries
        self.aiPorts = aiPorts
        self.isDemoData = isDemoData
    }
}
