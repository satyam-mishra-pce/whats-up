import Foundation
import SQLite3
import Testing
@testable import WhatsUpCore

@Suite("Agent & Harness Classification")
struct AgentClassifierTests {
    func makeRaw(
        pid: Int32 = 100,
        ppid: Int32 = 1,
        name: String,
        path: String = "",
        args: [String] = [],
        env: [String: String] = [:],
        contextEnv: [String: String] = [:],
        cwd: String = "",
        cpuNs: UInt64 = 0,
        mem: UInt64 = 100_000_000,
        ports: [ListeningPort] = [],
        startSec: UInt64 = 1_700_000_000
    ) -> RawProcessInfo {
        RawProcessInfo(
            pid: pid,
            ppid: ppid,
            pgid: pid,
            uid: 501,
            startTimeSec: startSec,
            startTimeUsec: 0,
            name: name,
            executablePath: path.isEmpty ? "/usr/local/bin/\(name)" : path,
            arguments: args.isEmpty ? [name] : args,
            modelEnvVars: env,
            contextEnvVars: contextEnv,
            workingDirectory: cwd,
            cpuTimeNs: cpuNs,
            memoryFootprintBytes: mem,
            residentBytes: mem,
            diskReadBytes: 0,
            diskWriteBytes: 0,
            threadCount: 4,
            listeningPorts: ports
        )
    }

    @Test("Detects all 8 primary agents & harnesses: Antigravity, Cursor, T3 Code, Codex, Claude Code, Pi, Hermes, Herdr")
    func detectsAllEightPrimaryTools() {
        // 1. Antigravity
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "Antigravity",
            path: "/Applications/Antigravity.app/Contents/MacOS/Antigravity"
        )) == .antigravity)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "language_server",
            path: "/Applications/Antigravity.app/Contents/Resources/bin/language_server",
            args: ["language_server", "--standalone", "--override_ide_name", "antigravity"]
        )) == .antigravity)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(name: "agy", path: "/usr/local/bin/agy")) == .antigravity)

        // 2. Cursor
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "Cursor",
            path: "/Applications/Cursor.app/Contents/MacOS/Cursor"
        )) == .cursor)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "cursor-agent",
            path: "/Users/dev/.local/bin/cursor-agent"
        )) == .cursor)

        // 3. T3 Code
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "T3 Code",
            path: "/Applications/T3 Code.app/Contents/MacOS/T3 Code"
        )) == .t3Code)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "t3",
            path: "/Users/dev/.local/bin/t3",
            args: ["t3", "serve"]
        )) == .t3Code)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "node",
            path: "/opt/homebrew/bin/node",
            args: ["node", "/opt/homebrew/lib/node_modules/@t3code/cli/dist/index.js"]
        )) == .t3Code)

        // 4. Codex (CLI + Desktop App + app-server)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(name: "codex")) == .codex)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "Codex",
            path: "/Applications/Codex.app/Contents/MacOS/Codex"
        )) == .codex)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "codex",
            path: "/Applications/Codex.app/Contents/Resources/codex",
            args: ["codex", "app-server"]
        )) == .codex)

        // 5. Claude Code
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "claude",
            path: "/Users/dev/.local/share/claude/versions/2.1.325"
        )) == .claudeCode)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "node",
            path: "/opt/homebrew/bin/node",
            args: ["node", "/opt/homebrew/lib/node_modules/@anthropic-ai/claude-code/cli.js"]
        )) == .claudeCode)

        // 6. Pi Coding Agent
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "pi",
            path: "/Users/dev/.npm-global/bin/pi"
        )) == .pi)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "node",
            path: "/Users/dev/.local/share/pi-node/node-v22/bin/node",
            args: ["node", "/Users/dev/.npm-global/lib/node_modules/@earendil-works/pi-coding-agent/dist/bundle/cli.js"]
        )) == .pi)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "node",
            path: "/opt/homebrew/bin/node",
            args: ["node", "/opt/homebrew/lib/node_modules/@mariozechner/pi-coding-agent/dist/cli.js"]
        )) == .pi)

        // 7. Hermes Agent
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "hermes",
            path: "/Users/dev/.local/bin/hermes",
            args: ["hermes", "gateway"]
        )) == .hermes)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "python3",
            path: "/Users/dev/.hermes/venv/bin/python3",
            args: ["python3", "-m", "hermes_cli"]
        )) == .hermes)

        // 8. Herdr
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "Herdr",
            path: "/Applications/Herdr.app/Contents/MacOS/Herdr"
        )) == .herdr)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "herdr-core",
            path: "/Users/dev/.local/share/herdr-core/active/Herdr Core.app/Contents/MacOS/herdr-core",
            args: ["herdr-core", "hold"]
        )) == .herdr)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(
            name: "ssh",
            path: "/usr/bin/ssh",
            args: ["ssh", "-T", "pibots-oracle", "exec herdr-core connect"]
        )) == .herdr)
    }

    @Test("Detects other agents and local LLM runtimes")
    func detectsOtherAgents() {
        #expect(AgentClassifier.classifyAgent(for: makeRaw(name: "gemini", path: "/opt/homebrew/bin/gemini")) == .geminiCLI)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(name: "aider")) == .aider)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(name: "ollama", args: ["ollama", "run", "llama3.3"])) == .ollama)
        #expect(AgentClassifier.classifyAgent(for: makeRaw(name: "llama-server", args: ["llama-server", "-m", "qwen.gguf"])) == .llamaCpp)
    }

    @Test("Guards against false positives: shells, WhatsUp, macOS CursorUIViewService, and pi-node runtime")
    func guardsAgainstFalsePositives() {
        let shell = makeRaw(name: "zsh", path: "/bin/zsh", args: ["zsh", "-c", "claude --help"])
        #expect(AgentClassifier.classifyAgent(for: shell) == nil)

        let monitor = makeRaw(name: "WhatsUp", path: "/Applications/WhatsUp.app/Contents/MacOS/WhatsUp")
        #expect(AgentClassifier.classifyAgent(for: monitor) == nil)

        let systemCursor = makeRaw(
            name: "CursorUIViewService",
            path: "/System/Library/PrivateFrameworks/TextInputUIMacHelper.framework/Versions/A/XPCServices/CursorUIViewService.xpc/Contents/MacOS/CursorUIViewService"
        )
        #expect(AgentClassifier.classifyAgent(for: systemCursor) == nil)

        // Regular node script using ~/.local/share/pi-node runtime MUST NOT be misclassified as Pi!
        let genericPiNode = makeRaw(
            name: "node",
            path: "/Users/dev/.local/share/pi-node/node-v22.23.2-darwin-arm64/bin/node",
            args: ["node", "/Users/dev/my-app/server.js"]
        )
        #expect(AgentClassifier.classifyAgent(for: genericPiNode) == nil)

        // Search and editor tools referencing AI tool names in arguments MUST NOT be misclassified!
        let rgSearch = makeRaw(name: "rg", path: "/opt/homebrew/bin/rg", args: ["rg", "copilot-language-server", "."])
        #expect(AgentClassifier.classifyAgent(for: rgSearch) == nil)
        let grepSearch = makeRaw(name: "grep", path: "/usr/bin/grep", args: ["grep", "-rn", "claude-code", "."])
        #expect(AgentClassifier.classifyAgent(for: grepSearch) == nil)
        let vimEdit = makeRaw(name: "nvim", path: "/opt/homebrew/bin/nvim", args: ["nvim", "hermes_cli.py"])
        #expect(AgentClassifier.classifyAgent(for: vimEdit) == nil)
    }

    @Test("Distinguishes bare interactive login shells from command-executing shells")
    func detectsBareInteractiveShells() {
        #expect(AgentClassifier.isBareInteractiveShell(makeRaw(name: "zsh", path: "/bin/zsh", args: ["/bin/zsh", "-l"])) == true)
        #expect(AgentClassifier.isBareInteractiveShell(makeRaw(name: "zsh", path: "/bin/zsh", args: ["zsh"])) == true)
        #expect(AgentClassifier.isBareInteractiveShell(makeRaw(name: "zsh", path: "/bin/zsh", args: ["zsh", "-c", "npm run dev"])) == false)
        #expect(AgentClassifier.isBareInteractiveShell(makeRaw(name: "bash", path: "/bin/bash", args: ["bash", "-lc", "vite"])) == false)
        #expect(AgentClassifier.isBareInteractiveShell(makeRaw(name: "bash", path: "/bin/bash", args: ["bash", "./build.sh"])) == false)
    }

    @Test("Extracts host and harness names from app bundles and terminals")
    func extractsHostApp() {
        let vsCode = makeRaw(
            name: "Code",
            path: "/Applications/Visual Studio Code.app/Contents/MacOS/Electron"
        )
        #expect(AgentClassifier.hostAppName(for: vsCode) == "VS Code")

        let ghostty = makeRaw(name: "ghostty", path: "/Applications/Ghostty.app/Contents/MacOS/ghostty")
        #expect(AgentClassifier.hostAppName(for: ghostty) == "Ghostty")

        let herdrCore = makeRaw(
            name: "herdr-core",
            path: "/Users/dev/.local/share/herdr-core/active/Herdr Core.app/Contents/MacOS/herdr-core"
        )
        #expect(AgentClassifier.hostAppName(for: herdrCore) == "Herdr")
    }
}

@Suite("Model Resolution")
struct ModelResolverTests {
    @Test("Codex uses only open rollouts, respects privacy and avoids guessing across models")
    func resolvesCodexSessions() throws {
        // libproc reports the physical path (e.g. /private/var instead of /var).
        let root = try #require(realpath(FileManager.default.temporaryDirectory.path, nil))
        defer { free(root) }
        let home = URL(fileURLWithPath: String(cString: root)).appendingPathComponent(UUID().uuidString)
        let codex = home.appendingPathComponent(".codex")
        let sessions = codex.appendingPathComponent("sessions")
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        try #"model = "default-model""#.write(to: codex.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)

        let resolver = ModelResolver(homeDirectory: home.path)
        let process = AgentClassifierTests().makeRaw(pid: getpid(), name: "codex", args: ["codex", "app-server"])
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        try #require(sqlite3_open(codex.appendingPathComponent("state_5.sqlite").path, &db) == SQLITE_OK)
        func execute(_ sql: String) throws {
            try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
        }
        try execute("CREATE TABLE threads (id TEXT PRIMARY KEY, rollout_path TEXT, model TEXT, archived INTEGER DEFAULT 0)")
        func rollout(model: String) throws -> URL {
            let id = UUID().uuidString.lowercased()
            let file = sessions.appendingPathComponent("rollout-2026-01-01T00-00-00-\(id).jsonl")
            try Data().write(to: file)
            let path = file.path.replacingOccurrences(of: "'", with: "''")
            try execute("INSERT INTO threads (id, rollout_path, model) VALUES ('\(id)', '\(path)', '\(model)')")
            return file
        }

        let first = try rollout(model: "active-model")
        let second = try rollout(model: "other-model")
        #expect(resolver.resolve(for: process, agentKind: .codex).modelName == "default-model")
        let handle = try FileHandle(forWritingTo: first)
        defer { try? handle.close() }
        let active = resolver.resolve(for: process, agentKind: .codex)
        #expect(active.modelName == "active-model")
        #expect(active.confidence == .sessionLog)
        #expect(resolver.resolve(for: process, agentKind: .codex, readSessionLogs: false).confidence == .unknown)

        let other = try FileHandle(forWritingTo: second)
        defer { try? other.close() }
        #expect(resolver.resolve(for: process, agentKind: .codex).confidence == .unknown)
        try execute("UPDATE threads SET model = 'shared-model'")
        #expect(resolver.resolve(for: process, agentKind: .codex).modelName == "shared-model")
        try execute("UPDATE threads SET rollout_path = 'unrelated'")
        #expect(resolver.resolve(for: process, agentKind: .codex).confidence == .config)
    }

    @Test("Parses CLI flags accurately including Codex -c model=")
    func parsesCLIFlags() {
        let a = ModelResolver.parseModelFromArguments(["claude", "--model", "claude-opus-4-6"], agentKind: .claudeCode)
        #expect(a?.name == "claude-opus-4-6")

        let b = ModelResolver.parseModelFromArguments(["codex", "--model=gpt-5-codex"], agentKind: .codex)
        #expect(b?.name == "gpt-5-codex")

        let b2 = ModelResolver.parseModelFromArguments(["codex", "-c", "model=\"gpt-6.3-astra\""], agentKind: .codex)
        #expect(b2?.name == "gpt-6.3-astra")

        let c = ModelResolver.parseModelFromArguments(["ollama", "run", "qwen2.5-coder:14b"], agentKind: .ollama)
        #expect(c?.name == "qwen2.5-coder:14b")

        let d = ModelResolver.parseModelFromArguments(["llama-server", "-m", "/models/Llama-3.3-70B.gguf"], agentKind: .llamaCpp)
        #expect(d?.name == "Llama-3.3-70B")

        let e = ModelResolver.parseModelFromArguments(["pi", "--model", "anthropic/claude-opus-5-5"], agentKind: .pi)
        #expect(e?.name == "anthropic/claude-opus-5-5")
    }

    @Test("Parses JSONL tail for Claude Code and Pi session formats")
    func parsesJSONLTail() {
        let claudeSample = """
        {"type":"user","message":{"role":"user","content":"hi"}}
        {"type":"assistant","message":{"model":"claude-sonnet-4-5","role":"assistant"}}
        {"type":"assistant","message":{"model":"<synthetic>","role":"assistant"}}
        {"type":"assistant","message":{"model":"claude-opus-4-6","role":"assistant"}}
        """
        #expect(ModelResolver.extractLastModelFromJSONLText(claudeSample) == "claude-opus-4-6")

        let piSample = """
        {"type":"session","version":1}
        {"type":"message","id":"m1","message":{"role":"assistant","provider":"openai-codex","model":"gpt-6.3-astra"}}
        """
        #expect(ModelResolver.extractLastModelFromJSONLText(piSample) == "gpt-6.3-astra")
    }

    @Test("Parses TOML and Hermes YAML model fields")
    func parsesTOMLAndYAML() {
        let toml = """
        # Codex config
        model = "gpt-5-codex"
        approval_mode = "auto-edit"

        [profiles.fast]
        model = "gpt-5-mini"
        """
        #expect(ModelResolver.parseTOMLTopLevelString(toml, key: "model") == "gpt-5-codex")

        let hermesNestedYAML = """
        display:
          theme: dark
        model:
          provider: openrouter
          default: nousresearch/hermes-4-70b # active default
        """
        #expect(ModelResolver.parseYAMLModelField(hermesNestedYAML) == "nousresearch/hermes-4-70b")

        let hermesScalarYAML = """
        model: "qwen3-coder"
        """
        #expect(ModelResolver.parseYAMLModelField(hermesScalarYAML) == "qwen3-coder")
    }

    @Test("Prioritizes agent-specific model env var")
    func parsesEnv() {
        let env = ["ANTHROPIC_MODEL": "claude-sonnet-4-5", "OPENAI_MODEL": "gpt-5", "PI_MODEL": "claude-opus-5-5"]
        let resolvedClaude = ModelResolver.parseModelFromEnv(env, agentKind: .claudeCode)
        #expect(resolvedClaude?.name == "claude-sonnet-4-5")
        #expect(resolvedClaude?.key == "ANTHROPIC_MODEL")

        let resolvedPi = ModelResolver.parseModelFromEnv(env, agentKind: .pi)
        #expect(resolvedPi?.name == "claude-opus-5-5")
        #expect(resolvedPi?.key == "PI_MODEL")
    }
}

@Suite("Harness -> Agent -> Spawned Tree & Orphan Tracking")
struct SnapshotBuilderTests {
    let baseSys = SystemMetricsSnapshot(
        chipName: "Apple M4 Max",
        coreCount: 16,
        cpuUserPercent: 20,
        cpuSystemPercent: 5,
        cpuIdlePercent: 75,
        totalMemoryBytes: 34_359_738_368,
        activeMemoryBytes: 8_000_000_000,
        wiredMemoryBytes: 2_000_000_000,
        compressedMemoryBytes: 1_000_000_000,
        freeMemoryBytes: 23_359_738_368
    )

    @Test("Unifies Herdr.app + herdr-core, filters idle zsh panes, and nests Pi + spawned node under Herdr")
    func unifiesHerdrAndLinksNestedPi() {
        let builder = SnapshotBuilder(modelResolver: ModelResolver(homeDirectory: "/nonexistent"))
        let t0 = Date(timeIntervalSince1970: 1_766_100_000)

        let herdrApp = RawProcessInfo(
            pid: 830, ppid: 1, pgid: 830, uid: 501,
            startTimeSec: 1_766_090_000, startTimeUsec: 0,
            name: "Herdr", executablePath: "/Applications/Herdr.app/Contents/MacOS/Herdr",
            arguments: ["/Applications/Herdr.app/Contents/MacOS/Herdr"],
            cpuTimeNs: 0, memoryFootprintBytes: 60_000_000, residentBytes: 60_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 12
        )
        let herdrLaunchd = RawProcessInfo(
            pid: 862, ppid: 1, pgid: 862, uid: 501,
            startTimeSec: 1_766_090_002, startTimeUsec: 0,
            name: "herdr-core", executablePath: "/Users/dev/.local/bin/herdr-core",
            arguments: ["/Users/dev/.local/bin/herdr-core", "--hc-launchd", "/tmp/ready"],
            cpuTimeNs: 0, memoryFootprintBytes: 8_000_000, residentBytes: 8_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 4
        )
        let herdrHold = RawProcessInfo(
            pid: 879, ppid: 862, pgid: 879, uid: 501,
            startTimeSec: 1_766_090_003, startTimeUsec: 0,
            name: "herdr-core", executablePath: "/Users/dev/.local/share/herdr-core/active/Herdr Core.app/Contents/MacOS/herdr-core",
            arguments: ["herdr-core", "hold", "--socket", "/tmp/default.sock"],
            cpuTimeNs: 0, memoryFootprintBytes: 14_000_000, residentBytes: 14_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 6
        )
        // Two idle login shells + one login shell hosting Pi + one manual vim inside an idle shell
        let idleZsh1 = RawProcessInfo(
            pid: 901, ppid: 879, pgid: 901, uid: 501,
            startTimeSec: 1_766_090_010, startTimeUsec: 0,
            name: "zsh", executablePath: "/bin/zsh", arguments: ["/bin/zsh", "-l"],
            contextEnvVars: ["HERDR_ENV": "1", "HERDR_PANE_ID": "w1:p1"],
            cpuTimeNs: 0, memoryFootprintBytes: 2_000_000, residentBytes: 2_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 1
        )
        let manualVim = RawProcessInfo(
            pid: 902, ppid: 901, pgid: 902, uid: 501,
            startTimeSec: 1_766_090_020, startTimeUsec: 0,
            name: "vim", executablePath: "/usr/bin/vim", arguments: ["vim", "README.md"],
            contextEnvVars: ["HERDR_ENV": "1", "HERDR_PANE_ID": "w1:p1"],
            cpuTimeNs: 0, memoryFootprintBytes: 10_000_000, residentBytes: 10_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 1
        )
        let piShell = RawProcessInfo(
            pid: 910, ppid: 879, pgid: 910, uid: 501,
            startTimeSec: 1_766_090_012, startTimeUsec: 0,
            name: "zsh", executablePath: "/bin/zsh", arguments: ["/bin/zsh", "-l"],
            contextEnvVars: ["HERDR_ENV": "1", "HERDR_PANE_ID": "w1:p2"],
            cpuTimeNs: 0, memoryFootprintBytes: 2_000_000, residentBytes: 2_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 1
        )
        let piProc = RawProcessInfo(
            pid: 920, ppid: 910, pgid: 920, uid: 501,
            startTimeSec: 1_766_095_000, startTimeUsec: 0,
            name: "node", executablePath: "/Users/dev/.local/share/pi-node/current/bin/node",
            arguments: ["node", "/Users/dev/.npm-global/lib/node_modules/@earendil-works/pi-coding-agent/dist/bundle/cli.js", "--model", "claude-opus-5-5"],
            contextEnvVars: ["HERDR_ENV": "1", "HERDR_PANE_ID": "w1:p2"],
            workingDirectory: "/Users/dev/Projects/whats-up",
            cpuTimeNs: 0, memoryFootprintBytes: 220_000_000, residentBytes: 210_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 8
        )
        let piChildServer = RawProcessInfo(
            pid: 930, ppid: 920, pgid: 930, uid: 501,
            startTimeSec: 1_766_095_100, startTimeUsec: 0,
            name: "node", executablePath: "/Users/dev/.local/share/pi-node/current/bin/node",
            arguments: ["node", "./node_modules/.bin/vite", "--port", "5173"],
            contextEnvVars: ["HERDR_ENV": "1", "HERDR_PANE_ID": "w1:p2"],
            workingDirectory: "/Users/dev/Projects/whats-up",
            cpuTimeNs: 0, memoryFootprintBytes: 310_000_000, residentBytes: 300_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 10,
            listeningPorts: [ListeningPort(port: 5173, protocolName: "TCP", address: "127.0.0.1")]
        )

        let snap = builder.build(
            rawProcesses: [herdrApp, herdrLaunchd, herdrHold, idleZsh1, manualVim, piShell, piProc, piChildServer],
            systemMetrics: baseSys,
            timestamp: t0,
            readSessionLogs: false
        )

        // Idle zsh panes and manual vim MUST NOT pollute AI processes
        let aiPIDs = Set(snap.aiProcesses.map(\.pid))
        #expect(!aiPIDs.contains(901))
        #expect(!aiPIDs.contains(902))
        #expect(!aiPIDs.contains(910))

        // Herdr.app + herdr-core launchd + herdr-core hold unify into ONE Herdr session; Pi + vite form ONE Pi session
        #expect(snap.agentSessions.count == 2)
        let herdrSession = snap.agentSessions.first { $0.agentKind == .herdr }
        let piSession = snap.agentSessions.first { $0.agentKind == .pi }
        #expect(herdrSession != nil)
        #expect(piSession != nil)
        #expect(herdrSession?.selfProcess?.pid == 830)
        #expect(herdrSession?.spawnedProcesses.count == 2) // 862 + 879
        #expect(piSession?.harnessKind == .herdr)
        #expect(piSession?.harnessName == "Herdr")
        #expect(piSession?.paneIdentifier == "w1:p2")
        #expect(piSession?.parentHarnessSessionID == herdrSession?.id)
        #expect(piSession?.model.modelName == "claude-opus-5-5")
        #expect(piSession?.spawnedProcesses.map(\.pid) == [930])
        #expect(piSession?.spawnedProcesses.first?.lineage == ["Herdr", "Pi", "node"])
    }

    @Test("Links Codex under T3 Code and detects pre-existing detached Claude orphan via env marker")
    func linksT3CodeAndDetectsEnvOrphan() {
        let builder = SnapshotBuilder(modelResolver: ModelResolver(homeDirectory: "/nonexistent"))
        let t0 = Date(timeIntervalSince1970: 1_766_100_000)

        let t3App = RawProcessInfo(
            pid: 1400, ppid: 1, pgid: 1400, uid: 501,
            startTimeSec: 1_766_090_000, startTimeUsec: 0,
            name: "T3 Code", executablePath: "/Applications/T3 Code.app/Contents/MacOS/T3 Code",
            arguments: ["/Applications/T3 Code.app/Contents/MacOS/T3 Code"],
            cpuTimeNs: 0, memoryFootprintBytes: 250_000_000, residentBytes: 240_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 16
        )
        let codex = RawProcessInfo(
            pid: 1450, ppid: 1400, pgid: 1450, uid: 501,
            startTimeSec: 1_766_091_000, startTimeUsec: 0,
            name: "codex", executablePath: "/opt/homebrew/bin/codex",
            arguments: ["codex", "app-server", "--model", "gpt-5-codex"],
            contextEnvVars: ["T3CODE_THREAD_ID": "thr_42"],
            workingDirectory: "/Users/dev/api",
            cpuTimeNs: 0, memoryFootprintBytes: 180_000_000, residentBytes: 170_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 8
        )
        let detachedNode = RawProcessInfo(
            pid: 1999, ppid: 1, pgid: 1999, uid: 501,
            startTimeSec: 1_766_092_000, startTimeUsec: 0,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            arguments: ["node", "server.js"],
            contextEnvVars: ["CLAUDECODE": "1", "HERDR_ENV": "1"],
            workingDirectory: "/Users/dev/web",
            cpuTimeNs: 0, memoryFootprintBytes: 120_000_000, residentBytes: 110_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 6,
            listeningPorts: [ListeningPort(port: 3001, protocolName: "TCP", address: "127.0.0.1")]
        )

        let snap = builder.build(
            rawProcesses: [t3App, codex, detachedNode],
            systemMetrics: baseSys,
            timestamp: t0,
            readSessionLogs: false
        )

        let t3Session = snap.agentSessions.first { $0.agentKind == .t3Code }
        let codexSession = snap.agentSessions.first { $0.agentKind == .codex }
        #expect(codexSession?.parentHarnessSessionID == t3Session?.id)
        #expect(codexSession?.harnessKind == .t3Code)
        #expect(codexSession?.paneIdentifier == "thr_42")

        #expect(snap.orphanedProcesses.count == 1)
        let orphan = snap.orphanedProcesses[0]
        #expect(orphan.pid == 1999)
        #expect(orphan.agentKind == .claudeCode)
        #expect(orphan.harnessKind == .herdr)
    }

    @Test("Attributes multi-hop child processes, splits self vs spawned, and tracks orphans after agent exit")
    func attributesTreeAndOrphans() {
        let builder = SnapshotBuilder(modelResolver: ModelResolver(homeDirectory: "/nonexistent"))

        let t0 = Date(timeIntervalSince1970: 1_766_100_000)
        let t1 = t0.addingTimeInterval(2.0)

        let terminal = RawProcessInfo(
            pid: 100, ppid: 1, pgid: 100, uid: 501,
            startTimeSec: 1_766_090_000, startTimeUsec: 0,
            name: "ghostty", executablePath: "/Applications/Ghostty.app/Contents/MacOS/ghostty",
            arguments: ["ghostty"], workingDirectory: "/",
            cpuTimeNs: 100_000_000, memoryFootprintBytes: 200_000_000, residentBytes: 200_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 10
        )
        let claude0 = RawProcessInfo(
            pid: 200, ppid: 100, pgid: 200, uid: 501,
            startTimeSec: 1_766_095_000, startTimeUsec: 0,
            name: "claude", executablePath: "/Users/dev/.local/bin/claude",
            arguments: ["claude", "--model", "claude-opus-4-6"],
            workingDirectory: "/Users/dev/app",
            cpuTimeNs: 1_000_000_000, memoryFootprintBytes: 400_000_000, residentBytes: 400_000_000,
            diskReadBytes: 10_000, diskWriteBytes: 5_000, threadCount: 12
        )
        let shell0 = RawProcessInfo(
            pid: 250, ppid: 200, pgid: 250, uid: 501,
            startTimeSec: 1_766_096_000, startTimeUsec: 0,
            name: "zsh", executablePath: "/bin/zsh",
            arguments: ["zsh", "-c", "node server.js"], workingDirectory: "/Users/dev/app",
            cpuTimeNs: 10_000_000, memoryFootprintBytes: 5_000_000, residentBytes: 5_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 1
        )
        let node0 = RawProcessInfo(
            pid: 300, ppid: 250, pgid: 250, uid: 501,
            startTimeSec: 1_766_096_001, startTimeUsec: 0,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            arguments: ["node", "server.js"], workingDirectory: "/Users/dev/app",
            cpuTimeNs: 2_000_000_000, memoryFootprintBytes: 1_000_000_000, residentBytes: 950_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 14,
            listeningPorts: [ListeningPort(port: 3000, protocolName: "TCP", address: "127.0.0.1")]
        )

        let snap0 = builder.build(
            rawProcesses: [terminal, claude0, shell0, node0],
            systemMetrics: baseSys,
            timestamp: t0,
            readSessionLogs: false
        )
        #expect(snap0.agentSessions.count == 1)
        let s0 = snap0.agentSessions[0]
        #expect(s0.agentKind == .claudeCode)
        #expect(s0.model.modelName == "claude-opus-4-6")
        #expect(s0.model.confidence == .cliFlag)
        #expect(s0.hostAppName == "Ghostty")
        #expect(s0.selfMemoryBytes == 400_000_000)
        #expect(s0.spawnedMemoryBytes == 1_005_000_000)
        #expect(s0.allPorts.first?.port == 3000)

        let nodeProc = s0.spawnedProcesses.first { $0.pid == 300 }
        #expect(nodeProc?.lineage == ["Ghostty", "Claude Code", "zsh", "node"])
        #expect(nodeProc?.depthFromAgent == 2)

        let node1 = RawProcessInfo(
            pid: 300, ppid: 1, pgid: 250, uid: 501,
            startTimeSec: 1_766_096_001, startTimeUsec: 0,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            arguments: ["node", "server.js"], workingDirectory: "/Users/dev/app",
            cpuTimeNs: 3_000_000_000, memoryFootprintBytes: 1_050_000_000, residentBytes: 980_000_000,
            diskReadBytes: 102_400, diskWriteBytes: 0, threadCount: 14,
            listeningPorts: [ListeningPort(port: 3000, protocolName: "TCP", address: "127.0.0.1")]
        )
        let snap1 = builder.build(
            rawProcesses: [terminal, node1],
            systemMetrics: baseSys,
            timestamp: t1,
            readSessionLogs: false
        )
        #expect(snap1.orphanedProcesses.count == 1)
        let orphan = snap1.orphanedProcesses[0]
        #expect(orphan.pid == 300)
        #expect(orphan.role == .orphaned)
        #expect(orphan.agentKind == .claudeCode)
        #expect(orphan.model?.modelName == "claude-opus-4-6")
        #expect(abs(orphan.cpuPercent - 50.0) < 0.01)
        #expect(snap1.agentSessions.first?.isOrphanGroup == true)
    }
}

@Suite("Live macOS Samplers")
struct LiveSamplerTests {
    @Test("Samples live system metrics and running processes without crashing")
    func samplesLiveSystemAndProcesses() {
        let sysSampler = SystemMetricsSampler()
        let sys = sysSampler.sample()
        #expect(sys.coreCount > 0)
        #expect(sys.totalMemoryBytes > 0)

        let procSampler = ProcessSampler()
        let procs = procSampler.sampleAllProcesses(includePorts: true)
        #expect(!procs.isEmpty)
        let myPID = getpid()
        let me = procs.first { $0.pid == myPID }
        #expect(me != nil)
        #expect((me?.memoryFootprintBytes ?? 0) > 0)
        #expect(!(me?.name.isEmpty ?? true))

        let builder = SnapshotBuilder()
        let snap = builder.build(rawProcesses: procs, systemMetrics: sys, readSessionLogs: true)
        #expect(snap.allProcesses.count == procs.count)
    }

    @Test("Classifies AI processes into semantic ProcessCategory values and extracts Herdr sessionName")
    func classifiesProcessCategoriesAndSessionNames() {
        let demo = DemoSnapshotGenerator.makeSnapshot(tick: 1, baseSystem: .placeholder)
        let herdr = demo.aiProcesses.first { $0.name == "Herdr" }
        let claude = demo.aiProcesses.first { $0.name == "claude" }
        let nextServer = demo.aiProcesses.first { $0.listeningPorts.contains(where: { $0.port == 3000 }) }
        let cargo = demo.aiProcesses.first { $0.name == "cargo" }
        let ollama = demo.aiProcesses.first { $0.name == "ollama" }
        let orphan = demo.orphanedProcesses.first

        #expect(herdr?.category == .harness)
        #expect(claude?.category == .agent)
        #expect(claude?.sessionName == "checkout-ui")
        #expect(nextServer?.category == .devServer)
        #expect(cargo?.category == .buildAndTest)
        #expect(ollama?.category == .localLLM)
        #expect(orphan?.category == .orphan)

        // Verify Level-2 service bucket categorization
        let herdrCore = demo.aiProcesses.first { $0.name == "herdr-core" }
        let herdrSSH = demo.aiProcesses.first { $0.name == "ssh" }
        let cursorRenderer = demo.aiProcesses.first { $0.name.contains("Renderer") }
        let cursorMCP = demo.aiProcesses.first { $0.commandLine.contains("mcp-server") }

        #expect(herdr?.serviceBucketKind == .coreRuntime)
        #expect(herdrCore?.serviceBucketKind == .coreRuntime)
        #expect(herdrSSH?.serviceBucketKind == .otherServices)
        #expect(cursorRenderer?.serviceBucketKind == .uiAndHelpers)
        #expect(cursorMCP?.serviceBucketKind == .mcpAndLanguage)
        #expect(nextServer?.serviceBucketKind == .devServers)
        #expect(cargo?.serviceBucketKind == .buildAndTest)
        #expect(orphan?.serviceBucketKind == .orphaned)
    }
}

@Suite("Reliability, Watchdogs & Edge Cases")
struct ReliabilityAndWatchdogTests {
    @Test("Handles duplicate PIDs from non-atomic proc_listpids without crashing")
    func handlesDuplicatePIDsSafely() {
        let builder = SnapshotBuilder(modelResolver: ModelResolver(homeDirectory: "/nonexistent"))
        let p1 = RawProcessInfo(
            pid: 4242, ppid: 1, pgid: 4242, uid: 501,
            startTimeSec: 1_766_100_000, startTimeUsec: 0,
            name: "claude", executablePath: "/Users/dev/.local/bin/claude",
            arguments: ["claude", "--model", "claude-opus-4-6"],
            cpuTimeNs: 0, memoryFootprintBytes: 200_000_000, residentBytes: 200_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 4
        )
        let dup = RawProcessInfo(
            pid: 4242, ppid: 1, pgid: 4242, uid: 501,
            startTimeSec: 1_766_100_000, startTimeUsec: 0,
            name: "claude", executablePath: "/Users/dev/.local/bin/claude",
            arguments: ["claude", "--model", "claude-opus-4-6"],
            cpuTimeNs: 0, memoryFootprintBytes: 210_000_000, residentBytes: 210_000_000,
            diskReadBytes: 0, diskWriteBytes: 0, threadCount: 4
        )
        let snap = builder.build(rawProcesses: [p1, dup], systemMetrics: .placeholder, readSessionLogs: false)
        #expect(snap.allProcesses.count == 1)
        #expect(snap.agentSessions.count == 1)
    }

    @Test("DemoSnapshotGenerator never underflows with extreme system memory inputs")
    func demoSnapshotNeverUnderflows() {
        let tinyConstrainedSystem = SystemMetricsSnapshot(
            chipName: "Apple M1",
            coreCount: 1,
            cpuUserPercent: 95,
            cpuSystemPercent: 5,
            cpuIdlePercent: 0,
            totalMemoryBytes: 512 * 1_048_576,
            activeMemoryBytes: 100 * 1_048_576,
            wiredMemoryBytes: 8_000_000_000,
            compressedMemoryBytes: 9_000_000_000,
            freeMemoryBytes: 0
        )
        for tick in 1...10 {
            let snap = DemoSnapshotGenerator.makeSnapshot(tick: tick, baseSystem: tinyConstrainedSystem)
            #expect(snap.isDemoData)
            #expect(snap.system.totalMemoryBytes >= snap.system.usedMemoryBytes)
            #expect(snap.system.freeMemoryBytes <= snap.system.totalMemoryBytes)
            #expect(!snap.agentSessions.isEmpty)
        }
    }

    @Test("WatchdogEngine alerts and auto-cleans idle orphans after grace period, never in demo mode")
    func watchdogOrphanLifecycle() {
        let engine = WatchdogEngine()
        let t0 = Date(timeIntervalSince1970: 1_766_100_000)

        func makeOrphan(pid: Int32, cpuPercent: Double, suspended: Bool = false) -> MonitoredProcess {
            MonitoredProcess(
                identity: ProcessIdentity(pid: pid, startTimeSec: 1_766_000_000, startTimeUsec: 0),
                pid: pid, ppid: 1, pgid: pid,
                name: "vite", executablePath: "/opt/homebrew/bin/node",
                commandLine: "node vite", arguments: ["node", "vite"],
                workingDirectory: "/tmp", startDate: t0,
                role: .orphaned, agentKind: .claudeCode, agentRootIdentity: nil,
                hostAppName: nil, model: nil, lineage: ["Claude Code", "(detached)", "vite"],
                depthFromAgent: 1, cpuPercent: cpuPercent, memoryBytes: 200_000_000,
                residentBytes: 200_000_000, diskReadBytesPerSec: 0, diskWriteBytesPerSec: 0,
                threadCount: 4, listeningPorts: [], isSuspended: suspended
            )
        }

        let sys = SystemMetricsSnapshot(
            chipName: "Apple M4", coreCount: 10,
            cpuUserPercent: 10, cpuSystemPercent: 5, cpuIdlePercent: 85,
            totalMemoryBytes: 16 * 1_073_741_824, activeMemoryBytes: 4 * 1_073_741_824,
            wiredMemoryBytes: 2 * 1_073_741_824, compressedMemoryBytes: 0,
            freeMemoryBytes: 10 * 1_073_741_824
        )
        let idleOrphan = makeOrphan(pid: 9001, cpuPercent: 2.0) // 0.2% normalized (< 1%)
        let busyOrphan = makeOrphan(pid: 9002, cpuPercent: 45.0) // 4.5% normalized (>= 1%)
        let liveSnap = MonitorSnapshot(
            timestamp: t0, system: sys, allProcesses: [idleOrphan, busyOrphan],
            agentSessions: [], modelSummaries: [], aiPorts: [], isDemoData: false
        )
        let config = WatchdogConfig(
            orphanAlertEnabled: true,
            orphanGraceSeconds: 120,
            autoCleanIdleOrphans: true,
            runawayCPUEnabled: false
        )

        // At t0 and t0+60s: still within grace period -> no actions
        #expect(engine.evaluate(snapshot: liveSnap, config: config, now: t0).isEmpty)
        #expect(engine.evaluate(snapshot: liveSnap, config: config, now: t0.addingTimeInterval(60)).isEmpty)

        // At t0+121s: idleOrphan auto-cleaned, busyOrphan notified
        let actions = engine.evaluate(snapshot: liveSnap, config: config, now: t0.addingTimeInterval(121))
        #expect(actions == [.autoCleanOrphans([idleOrphan]), .notifyOrphans([busyOrphan])])

        // Subsequent ticks must NOT duplicate alerts or cleans for already-handled orphans
        #expect(engine.evaluate(snapshot: liveSnap, config: config, now: t0.addingTimeInterval(180)).isEmpty)

        // In Demo Mode: autoClean MUST NEVER fire even if enabled
        let demoEngine = WatchdogEngine()
        let demoSnap = MonitorSnapshot(
            timestamp: t0, system: sys, allProcesses: [idleOrphan],
            agentSessions: [], modelSummaries: [], aiPorts: [], isDemoData: true
        )
        _ = demoEngine.evaluate(snapshot: demoSnap, config: config, now: t0)
        let demoActions = demoEngine.evaluate(snapshot: demoSnap, config: config, now: t0.addingTimeInterval(130))
        #expect(demoActions == [.notifyOrphans([idleOrphan])])
    }

    @Test("WatchdogEngine defaults to quiet 5-minute sustain, tracks exact peak spike moment, and respects cooldown")
    func watchdogRunawayCPUSustainAndCooldown() {
        // Verify quiet-by-default config: enabled with 5-minute (300s) sustain so normal builds never trigger it
        let defaults = WatchdogConfig()
        #expect(defaults.runawayCPUEnabled == true)
        #expect(defaults.runawayCPUThresholdPercent == 60)
        #expect(defaults.runawaySustainSeconds == 300)
        #expect(defaults.runawayCooldownSeconds == 600)

        let engine = WatchdogEngine()
        let t0 = Date(timeIntervalSince1970: 1_766_100_000)
        let sys = SystemMetricsSnapshot(
            chipName: "Apple M4", coreCount: 10,
            cpuUserPercent: 75, cpuSystemPercent: 5, cpuIdlePercent: 20,
            totalMemoryBytes: 16 * 1_073_741_824, activeMemoryBytes: 4 * 1_073_741_824,
            wiredMemoryBytes: 2 * 1_073_741_824, compressedMemoryBytes: 0,
            freeMemoryBytes: 10 * 1_073_741_824
        )
        func makeHotSnap(cpuRaw: Double, name: String = "cargo", pid: Int32 = 8001, at ts: Date) -> MonitorSnapshot {
            let proc = MonitoredProcess(
                identity: ProcessIdentity(pid: pid, startTimeSec: 1_766_000_000, startTimeUsec: 0),
                pid: pid, ppid: 1, pgid: pid,
                name: name, executablePath: "/usr/bin/\(name)",
                commandLine: "\(name) build", arguments: [name, "build"],
                workingDirectory: "/tmp", startDate: t0,
                role: .spawned, agentKind: .codex, agentRootIdentity: nil,
                harnessKind: .t3Code, harnessName: "T3 Code",
                hostAppName: "T3 Code", model: nil, lineage: ["T3 Code", "Codex", name],
                depthFromAgent: 2, cpuPercent: cpuRaw,
                memoryBytes: 500_000_000, residentBytes: 500_000_000,
                diskReadBytesPerSec: 0, diskWriteBytesPerSec: 0,
                threadCount: 16, listeningPorts: []
            )
            return MonitorSnapshot(
                timestamp: ts, system: sys, allProcesses: [proc],
                agentSessions: [], modelSummaries: [], aiPorts: [], isDemoData: false
            )
        }
        let calmSnap = MonitorSnapshot(
            timestamp: t0, system: sys, allProcesses: [],
            agentSessions: [], modelSummaries: [], aiPorts: [], isDemoData: false
        )

        // Short 4-minute build must NOT trigger under default 5-minute quiet config
        #expect(engine.evaluate(snapshot: makeHotSnap(cpuRaw: 720, at: t0), config: defaults, now: t0).isEmpty)
        #expect(engine.evaluate(snapshot: makeHotSnap(cpuRaw: 850, at: t0.addingTimeInterval(240)), config: defaults, now: t0.addingTimeInterval(240)).isEmpty)
        // Build finishes -> timer resets
        #expect(engine.evaluate(snapshot: calmSnap, config: defaults, now: t0.addingTimeInterval(250)).isEmpty)

        // New sustained episode starting at t+300s, peaking at t+440s (88%), still hot at t+601s (68%)
        let episodeStart = t0.addingTimeInterval(300)
        let peakMoment = t0.addingTimeInterval(440)
        let triggerMoment = t0.addingTimeInterval(601)

        #expect(engine.evaluate(snapshot: makeHotSnap(cpuRaw: 700, at: episodeStart), config: defaults, now: episodeStart).isEmpty)
        #expect(engine.evaluate(snapshot: makeHotSnap(cpuRaw: 880, name: "rustc", pid: 8002, at: peakMoment), config: defaults, now: peakMoment).isEmpty)
        #expect(engine.evaluate(snapshot: makeHotSnap(cpuRaw: 680, at: t0.addingTimeInterval(590)), config: defaults, now: t0.addingTimeInterval(590)).isEmpty)

        let fired = engine.evaluate(snapshot: makeHotSnap(cpuRaw: 680, at: triggerMoment), config: defaults, now: triggerMoment)
        #expect(fired.count == 1)
        guard case .notifyRunawayCPU(let alert) = fired.first else {
            Issue.record("Expected notifyRunawayCPU action")
            return
        }
        #expect(abs(alert.aiCPUPercent - 68.0) < 0.01)
        #expect(abs(alert.peakCPUPercent - 88.0) < 0.01)
        #expect(alert.startedAt == episodeStart)
        #expect(alert.spikeTimestamp == peakMoment)
        #expect(alert.triggeredAt == triggerMoment)
        #expect(alert.sustainedSeconds == 301)
        #expect(alert.topProcessName == "rustc")
        #expect(alert.topProcessPID == 8002)
        #expect(alert.topOwnerName == "T3 Code")

        // Within 600s cooldown -> must NOT refire
        let midCooldown = triggerMoment.addingTimeInterval(300)
        #expect(engine.evaluate(snapshot: makeHotSnap(cpuRaw: 750, at: midCooldown), config: defaults, now: midCooldown).isEmpty)

        // After cooldown expires -> allowed to fire again with the NEW spike timestamp
        let postCooldown = triggerMoment.addingTimeInterval(605)
        let refired = engine.evaluate(snapshot: makeHotSnap(cpuRaw: 790, name: "node", pid: 8009, at: postCooldown), config: defaults, now: postCooldown)
        #expect(refired.count == 1)
        if case .notifyRunawayCPU(let alert2) = refired.first {
            #expect(alert2.spikeTimestamp == postCooldown)
            #expect(alert2.topProcessName == "node")
            #expect(alert2.topProcessPID == 8009)
        } else {
            Issue.record("Expected second notifyRunawayCPU after cooldown")
        }
    }

    @Test("WatchdogNotificationRoute round-trips deep-link payloads for Runaway CPU and Orphan alerts")
    func watchdogNotificationRouteRoundTrip() {
        let spikeTs = Date(timeIntervalSince1970: 1_766_100_440)
        let alertTs = Date(timeIntervalSince1970: 1_766_100_601)
        let runaway = WatchdogNotificationRoute.runawayCPU(
            spikeTimestamp: spikeTs,
            alertTimestamp: alertTs,
            sustainedSeconds: 300,
            peakCPUPercent: 88.5,
            topProcessName: "rustc",
            topProcessPID: 8002,
            topOwnerName: "T3 Code"
        )
        let runawayInfo = runaway.toUserInfo()
        #expect(WatchdogNotificationRoute.from(userInfo: runawayInfo) == runaway)

        let orphan = WatchdogNotificationRoute.orphan(
            timestamp: alertTs,
            processName: "vite",
            processPID: 9001
        )
        let orphanInfo = orphan.toUserInfo()
        #expect(WatchdogNotificationRoute.from(userInfo: orphanInfo) == orphan)

        #expect(WatchdogNotificationRoute.from(userInfo: ["kind": "unknown"]) == nil)
        #expect(WatchdogNotificationRoute.from(userInfo: [:]) == nil)
    }

    @Test("ProcessController refuses to signal protected PIDs (0, 1, self)")
    func processControllerProtectsCriticalPIDs() {
        #expect(throws: ProcessActionError.self) { try ProcessController.terminate(pid: 0) }
        #expect(throws: ProcessActionError.self) { try ProcessController.terminate(pid: 1) }
        #expect(throws: ProcessActionError.self) { try ProcessController.terminate(pid: getpid()) }
        #expect(throws: ProcessActionError.self) { try ProcessController.suspend(pid: 1) }
        #expect(throws: ProcessActionError.self) { try ProcessController.resume(pid: getpid()) }
    }

    @Test("MetricFormat handles edge cases cleanly")
    func metricFormatEdgeCases() {
        #expect(MetricFormat.bytes(0) == "0 B")
        #expect(MetricFormat.bytesCompact(0) == "0 MB")
        #expect(MetricFormat.bytesCompact(1_048_576_000) == "1.0 GB")
        #expect(MetricFormat.cpu(0.01) == "0.0%")
        #expect(MetricFormat.cpu(125.4) == "125%")
        #expect(MetricFormat.uptime(since: nil) == "—")
    }
}

@Suite("30-Minute Telemetry History, Attribution & Export")
struct HistoryTelemetryTests {
    @Test("HistoryPointBuilder attributes harnesses, agents, orphans, and processes without double-counting")
    func buildsAttributedHistoryPoint() {
        let snap = DemoSnapshotGenerator.makeSnapshot(tick: 4, baseSystem: .placeholder)
        let pt = HistoryPointBuilder.build(from: snap)

        #expect(pt.aiProcessCount == snap.aiProcesses.count)
        #expect(pt.orphanCount == snap.orphanedProcesses.count)
        #expect(!pt.owners.isEmpty)
        #expect(!pt.processes.isEmpty)

        // Owner memory sum must reconcile cleanly with total AI memory (zero double-counting)
        let ownerMemSum = pt.owners.reduce(UInt64(0)) { $0 &+ $1.totalMemoryBytes }
        #expect(ownerMemSum == pt.aiTotalMemoryBytes)

        // Owner process count sum must match total AI process count
        let ownerProcSum = pt.owners.reduce(0) { $0 + $1.processCount }
        #expect(ownerProcSum == snap.aiProcesses.count)

        // Herdr should list Claude Code & Pi as nested agents
        let herdrOwner = pt.owners.first { $0.agentKind == .herdr }
        #expect(herdrOwner != nil)
        #expect(herdrOwner?.agentNames.contains("Claude Code") == true)
        #expect(herdrOwner?.agentNames.contains("Pi") == true)

        // Orphan group should be isolated
        let orphanOwner = pt.owners.first { $0.isOrphanGroup }
        #expect(orphanOwner != nil)
    }

    @Test("HistoryRetention retains up to 30 minutes and preserves peaks during compaction")
    func retainsThirtyMinutesAndPreservesPeaks() {
        let start = Date(timeIntervalSince1970: 1_766_100_000)
        var points: [HistoryPoint] = []

        // Simulate 40 minutes of 1-second samples (2,400 samples > 30m and > 1,800 maxPoints)
        // Inject a sharp 88% CPU spike at minute 20 (which is 20m before end, inside the 30m window!)
        let spikeIndex = 1200
        for i in 0..<2400 {
            let isSpike = (i == spikeIndex)
            let pt = HistoryPoint(
                timestamp: start.addingTimeInterval(Double(i)),
                systemCPUPercent: isSpike ? 92.0 : 18.0,
                aiSelfCPUPercent: isSpike ? 10.0 : 4.0,
                aiSpawnedCPUPercent: isSpike ? 78.0 : 6.0,
                systemUsedMemoryBytes: 12_000_000_000,
                systemTotalMemoryBytes: 32_000_000_000,
                aiSelfMemoryBytes: 1_000_000_000,
                aiSpawnedMemoryBytes: isSpike ? 6_000_000_000 : 2_000_000_000,
                aiDiskBytesPerSec: 0,
                topCulpritName: isSpike ? "cargo test" : "node",
                topCulpritAgent: isSpike ? "Codex" : "Claude"
            )
            HistoryRetention.append(pt, to: &points)
        }

        // Oldest point must be within 30 minutes of latest point
        let span = points.last!.timestamp.timeIntervalSince(points.first!.timestamp)
        #expect(span <= HistoryRetention.maxRetentionSeconds + 1.0)
        #expect(span >= 29 * 60)
        #expect(points.count <= HistoryRetention.maxRetainedPoints)

        // The 88% CPU spike inside the 30m window MUST be preserved!
        let maxCPU = points.map(\.aiTotalCPUPercent).max() ?? 0
        #expect(maxCPU >= 87.5)
    }

    @Test("Demo 30m history, analyzer summary, spike detection, and JSON/Markdown/CSV export round-trip")
    func demoHistoryAnalysisAndExportRoundTrip() throws {
        let now = Date(timeIntervalSince1970: 1_766_200_000)
        let demoPoints = DemoSnapshotGenerator.makeDemoHistory(now: now, baseSystem: .placeholder)
        #expect(demoPoints.count >= 180)

        let summary = HistoryAnalyzer.summarize(demoPoints)
        #expect(summary.sampleCount == demoPoints.count)
        #expect(summary.spanSeconds >= 29 * 60)
        #expect(summary.peakCPUPoint != nil)
        #expect(summary.peakRAMPoint != nil)
        #expect(!summary.ownerAggregates.isEmpty)
        #expect(!summary.spikes.isEmpty)

        // Downsampler must preserve peak CPU/RAM while reducing point count
        let downsampled = HistoryAnalyzer.downsampleForCharts(demoPoints, maxPoints: 60)
        #expect(downsampled.count <= 60)
        #expect(downsampled.first?.timestamp == demoPoints.first?.timestamp)
        #expect(downsampled.last?.timestamp == demoPoints.last?.timestamp)

        let archive = SavedHistoryArchive(
            name: "Incident 30m Test",
            note: "Testing spike attribution",
            savedAt: now,
            windowDurationSeconds: HistoryRetention.maxRetentionSeconds,
            chipName: "Apple M4 Max",
            coreCount: 16,
            totalMemoryBytes: 36 * 1_073_741_824,
            isDemoData: true,
            points: demoPoints,
            events: [
                HistoricalActivityEvent(timestamp: now.addingTimeInterval(-300), kind: "Orphan", title: "vite detached", detail: "Claude Code exited")
            ]
        )

        // JSON encode + decode round-trip
        let jsonData = try HistoryExporter.encodeJSON(archive)
        let decoded = try HistoryExporter.decodeJSON(jsonData)
        #expect(decoded.id == archive.id)
        #expect(decoded.name == "Incident 30m Test")
        #expect(decoded.note == "Testing spike attribution")
        #expect(decoded.points.count == demoPoints.count)
        #expect(decoded.events.count == 1)

        // Markdown report includes key attribution sections
        let md = HistoryExporter.exportMarkdown(archive)
        #expect(md.contains("# WhatsUp Telemetry History Report"))
        #expect(md.contains("## Attribution by Harness & Agent"))
        #expect(md.contains("## Notable Spikes & Peaks"))
        #expect(md.contains("Incident 30m Test"))

        // CSV includes header + one row per sample
        let csv = HistoryExporter.exportCSV(archive)
        let lines = csv.split(separator: "\n")
        #expect(lines.count == demoPoints.count + 1)
        #expect(lines.first?.contains("top_owner") == true)
    }

    @Test("HistoryLibraryStorage saves, lists, loads, deletes archives and restores rolling 30m history")
    func libraryStorageLifecycle() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("WhatsUpHistoryTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = HistoryLibraryStorage(baseDirectory: tempDir)
        let now = Date()
        let demoPoints = DemoSnapshotGenerator.makeDemoHistory(now: now, baseSystem: .placeholder)

        // Rolling history save & restore
        try await storage.saveRollingHistory(demoPoints)
        let restored = await storage.loadRollingHistory(maxAgeSeconds: HistoryRetention.maxRetentionSeconds, now: now)
        #expect(restored.count == demoPoints.count)

        // Expired rolling history (>30m old) should be pruned on restore
        let staleRestored = await storage.loadRollingHistory(
            maxAgeSeconds: HistoryRetention.maxRetentionSeconds,
            now: now.addingTimeInterval(40 * 60)
        )
        #expect(staleRestored.isEmpty)

        // Archive save, list, load, delete
        let archive = SavedHistoryArchive(
            name: "Build Spike",
            note: "Cargo + Ollama spike",
            savedAt: now,
            windowDurationSeconds: HistoryRetention.maxRetentionSeconds,
            chipName: "Apple M4 Max",
            coreCount: 16,
            totalMemoryBytes: 36 * 1_073_741_824,
            isDemoData: true,
            points: Array(demoPoints.suffix(40)),
            events: []
        )

        let summary = try await storage.saveArchive(archive)
        #expect(summary.name == "Build Spike")
        #expect(summary.sampleCount == 40)

        let list = await storage.listSavedArchives()
        #expect(list.count == 1)
        #expect(list.first?.id == archive.id)

        let loaded = try await storage.loadArchive(id: archive.id)
        #expect(loaded.points.count == 40)
        #expect(loaded.note == "Cargo + Ollama spike")

        try await storage.deleteArchive(id: archive.id)
        let listAfterDelete = await storage.listSavedArchives()
        #expect(listAfterDelete.isEmpty)
    }
}
