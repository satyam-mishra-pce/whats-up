import Foundation

/// Generates realistic demo snapshots when the user explicitly enables Demo Mode
/// (showcasing multi-agent harnesses like Herdr & T3 Code hosting Claude Code, Pi, Codex, plus Cursor, Hermes, Ollama & orphans).
public enum DemoSnapshotGenerator {
    public static func makeSnapshot(tick: Int, baseSystem: SystemMetricsSnapshot) -> MonitorSnapshot {
        let now = Date()
        let wave = sin(Double(tick) * 0.45)
        let wave2 = cos(Double(tick) * 0.3)

        // Harness roots
        let herdrID = ProcessIdentity(pid: 830, startTimeSec: 1_766_090_000, startTimeUsec: 0)
        let t3ID = ProcessIdentity(pid: 1420, startTimeSec: 1_766_094_000, startTimeUsec: 0)
        let cursorID = ProcessIdentity(pid: 2100, startTimeSec: 1_766_096_000, startTimeUsec: 0)

        // Agent roots (Claude Code & Pi inside Herdr; Codex inside T3 Code; Hermes standalone in Ghostty; Ollama local)
        let claudeID = ProcessIdentity(pid: 48210, startTimeSec: 1_766_100_000, startTimeUsec: 0)
        let piID = ProcessIdentity(pid: 48620, startTimeSec: 1_766_100_800, startTimeUsec: 0)
        let codexID = ProcessIdentity(pid: 49104, startTimeSec: 1_766_101_200, startTimeUsec: 0)
        let hermesID = ProcessIdentity(pid: 50310, startTimeSec: 1_766_102_000, startTimeUsec: 0)
        let ollamaID = ProcessIdentity(pid: 42012, startTimeSec: 1_766_095_000, startTimeUsec: 0)
        let orphanRootID = ProcessIdentity(pid: 41005, startTimeSec: 1_766_092_000, startTimeUsec: 0)

        let claudeModel = ModelAttribution(
            modelName: "claude-opus-4-6",
            confidence: .sessionLog,
            sourceDetail: "Claude Code session log (~/.claude/projects)"
        )
        let piModel = ModelAttribution(
            modelName: "claude-opus-5-5",
            confidence: .sessionLog,
            sourceDetail: "Pi session log (~/.pi/agent/sessions)"
        )
        let codexModel = ModelAttribution(
            modelName: "gpt-5-codex",
            confidence: .cliFlag,
            sourceDetail: "CLI flag --model"
        )
        let hermesModel = ModelAttribution(
            modelName: "hermes-4-70b",
            confidence: .config,
            sourceDetail: "~/.hermes/config.yaml"
        )
        let cursorModel = ModelAttribution(
            modelName: "claude-sonnet-4-6",
            confidence: .config,
            sourceDetail: "~/.cursor/cli-config.json"
        )
        let ollamaModel = ModelAttribution(
            modelName: "qwen2.5-coder:7b",
            confidence: .cliFlag,
            sourceDetail: "ollama run arg"
        )
        let orphanModel = ModelAttribution(
            modelName: "claude-sonnet-4-5",
            confidence: .sessionLog,
            sourceDetail: "Tracked before agent exited"
        )

        // 1. Herdr Harness (Herdr.app + herdr-core)
        let herdrApp = MonitoredProcess(
            identity: herdrID, pid: 830, ppid: 1, pgid: 830,
            name: "Herdr", executablePath: "/Applications/Herdr.app/Contents/MacOS/Herdr",
            commandLine: "/Applications/Herdr.app/Contents/MacOS/Herdr",
            arguments: ["/Applications/Herdr.app/Contents/MacOS/Herdr"],
            workingDirectory: "/Users/demo",
            startDate: now.addingTimeInterval(-9400),
            role: .agentCore, agentKind: .herdr, agentRootIdentity: herdrID,
            harnessKind: .herdr, harnessName: "Herdr", hostAppName: nil, model: .unknown,
            lineage: ["Herdr"], depthFromAgent: 0,
            cpuPercent: 2.2 + abs(wave) * 1.1, memoryBytes: 185_000_000, residentBytes: 170_000_000,
            diskReadBytesPerSec: 18_000, diskWriteBytesPerSec: 12_000, threadCount: 16, listeningPorts: []
        )
        let herdrCore = MonitoredProcess(
            identity: ProcessIdentity(pid: 862, startTimeSec: 1_766_090_010, startTimeUsec: 0),
            pid: 862, ppid: 1, pgid: 862,
            name: "herdr-core", executablePath: "/Users/demo/.local/bin/herdr-core",
            commandLine: "/Users/demo/.local/bin/herdr-core --hc-launchd /tmp/hc-launchd/ready",
            arguments: ["/Users/demo/.local/bin/herdr-core", "--hc-launchd", "/tmp/hc-launchd/ready"],
            workingDirectory: "/Users/demo",
            startDate: now.addingTimeInterval(-9390),
            role: .spawned, agentKind: .herdr, agentRootIdentity: herdrID,
            harnessKind: .herdr, harnessName: "Herdr", hostAppName: nil, model: .unknown,
            lineage: ["Herdr", "herdr-core"], depthFromAgent: 1,
            cpuPercent: 0.9, memoryBytes: 24_000_000, residentBytes: 21_000_000,
            diskReadBytesPerSec: 0, diskWriteBytesPerSec: 0, threadCount: 7, listeningPorts: []
        )

        // 1a. Claude Code running inside Herdr (pane w1:p1)
        let claudeCore = MonitoredProcess(
            identity: claudeID, pid: 48210, ppid: 862, pgid: 48210,
            name: "claude", executablePath: "/Users/demo/.local/bin/claude",
            commandLine: "claude --dangerously-skip-permissions",
            arguments: ["claude", "--dangerously-skip-permissions"],
            workingDirectory: "/Users/demo/Projects/checkout-web",
            startDate: now.addingTimeInterval(-3820),
            role: .agentCore, agentKind: .claudeCode, agentRootIdentity: claudeID,
            harnessKind: .herdr, harnessName: "Herdr", paneIdentifier: "w1:p1", sessionName: "checkout-ui",
            hostAppName: "Herdr", model: claudeModel,
            contextEnv: ["HERDR_ENV": "1", "HERDR_PANE_ID": "w1:p1", "HERDR_PANE_NAME": "checkout-ui"],
            lineage: ["Herdr", "Claude Code"], depthFromAgent: 0,
            cpuPercent: 16.4 + wave * 5.5, memoryBytes: 412_000_000, residentBytes: 390_000_000,
            diskReadBytesPerSec: 180_000, diskWriteBytesPerSec: 420_000, threadCount: 14, listeningPorts: []
        )
        let claudeNext = MonitoredProcess(
            identity: ProcessIdentity(pid: 48392, startTimeSec: 1_766_100_300, startTimeUsec: 0),
            pid: 48392, ppid: 48210, pgid: 48390,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            commandLine: "node /Users/demo/Projects/checkout-web/node_modules/.bin/next dev -p 3000",
            arguments: ["node", "next", "dev", "-p", "3000"],
            workingDirectory: "/Users/demo/Projects/checkout-web",
            startDate: now.addingTimeInterval(-3400),
            role: .spawned, agentKind: .claudeCode, agentRootIdentity: claudeID,
            harnessKind: .herdr, harnessName: "Herdr", paneIdentifier: "w1:p1",
            hostAppName: "Herdr", model: claudeModel,
            lineage: ["Herdr", "Claude Code", "zsh", "node"], depthFromAgent: 2,
            cpuPercent: 40.0 + wave2 * 15.0, memoryBytes: 1_240_000_000, residentBytes: 1_190_000_000,
            diskReadBytesPerSec: 1_450_000, diskWriteBytesPerSec: 320_000, threadCount: 22,
            listeningPorts: [ListeningPort(port: 3000, protocolName: "TCP", address: "127.0.0.1")]
        )
        let claudeVitest = MonitoredProcess(
            identity: ProcessIdentity(pid: 48488, startTimeSec: 1_766_100_900, startTimeUsec: 0),
            pid: 48488, ppid: 48210, pgid: 48488,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            commandLine: "node ./node_modules/.bin/vitest run --watch",
            arguments: ["node", "vitest", "run", "--watch"],
            workingDirectory: "/Users/demo/Projects/checkout-web",
            startDate: now.addingTimeInterval(-1200),
            role: .spawned, agentKind: .claudeCode, agentRootIdentity: claudeID,
            harnessKind: .herdr, harnessName: "Herdr", paneIdentifier: "w1:p1",
            hostAppName: "Herdr", model: claudeModel,
            lineage: ["Herdr", "Claude Code", "node"], depthFromAgent: 1,
            cpuPercent: 24.5 + wave * 10.0, memoryBytes: 580_000_000, residentBytes: 540_000_000,
            diskReadBytesPerSec: 420_000, diskWriteBytesPerSec: 90_000, threadCount: 11, listeningPorts: []
        )

        // 1b. Pi running inside Herdr (pane w1:p2)
        let piCore = MonitoredProcess(
            identity: piID, pid: 48620, ppid: 862, pgid: 48620,
            name: "node", executablePath: "/Users/demo/.local/share/pi-node/current/bin/node",
            commandLine: "node /Users/demo/.npm-global/lib/node_modules/@earendil-works/pi-coding-agent/dist/bundle/cli.js",
            arguments: ["node", "/Users/demo/.npm-global/lib/node_modules/@earendil-works/pi-coding-agent/dist/bundle/cli.js"],
            workingDirectory: "/Users/demo/Projects/whats-up",
            startDate: now.addingTimeInterval(-2540),
            role: .agentCore, agentKind: .pi, agentRootIdentity: piID,
            harnessKind: .herdr, harnessName: "Herdr", paneIdentifier: "w1:p2", sessionName: "ux-overhaul",
            hostAppName: "Herdr", model: piModel,
            contextEnv: ["HERDR_ENV": "1", "HERDR_PANE_ID": "w1:p2", "HERDR_PANE_NAME": "ux-overhaul"],
            lineage: ["Herdr", "Pi"], depthFromAgent: 0,
            cpuPercent: 9.2 + wave2 * 3.5, memoryBytes: 248_000_000, residentBytes: 230_000_000,
            diskReadBytesPerSec: 65_000, diskWriteBytesPerSec: 40_000, threadCount: 9, listeningPorts: []
        )
        let piPlaywright = MonitoredProcess(
            identity: ProcessIdentity(pid: 48715, startTimeSec: 1_766_100_980, startTimeUsec: 0),
            pid: 48715, ppid: 48620, pgid: 48715,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            commandLine: "node ./node_modules/.bin/playwright test --headed",
            arguments: ["node", "playwright", "test", "--headed"],
            workingDirectory: "/Users/demo/Projects/whats-up",
            startDate: now.addingTimeInterval(-410),
            role: .spawned, agentKind: .pi, agentRootIdentity: piID,
            harnessKind: .herdr, harnessName: "Herdr", paneIdentifier: "w1:p2",
            hostAppName: "Herdr", model: piModel,
            lineage: ["Herdr", "Pi", "node"], depthFromAgent: 1,
            cpuPercent: 21.0 + wave * 8.0, memoryBytes: 495_000_000, residentBytes: 460_000_000,
            diskReadBytesPerSec: 310_000, diskWriteBytesPerSec: 120_000, threadCount: 14, listeningPorts: []
        )

        // 2. T3 Code Harness (T3 Code.app + t3 serve) hosting Codex
        let t3App = MonitoredProcess(
            identity: t3ID, pid: 1420, ppid: 1, pgid: 1420,
            name: "T3 Code", executablePath: "/Applications/T3 Code.app/Contents/MacOS/T3 Code",
            commandLine: "/Applications/T3 Code.app/Contents/MacOS/T3 Code",
            arguments: ["/Applications/T3 Code.app/Contents/MacOS/T3 Code"],
            workingDirectory: "/Users/demo/Projects/api-gateway",
            startDate: now.addingTimeInterval(-5100),
            role: .agentCore, agentKind: .t3Code, agentRootIdentity: t3ID,
            harnessKind: .t3Code, harnessName: "T3 Code", hostAppName: nil, model: .unknown,
            lineage: ["T3 Code"], depthFromAgent: 0,
            cpuPercent: 3.1 + wave * 1.0, memoryBytes: 268_000_000, residentBytes: 240_000_000,
            diskReadBytesPerSec: 25_000, diskWriteBytesPerSec: 15_000, threadCount: 19,
            listeningPorts: [ListeningPort(port: 3773, protocolName: "TCP", address: "127.0.0.1")]
        )
        let codexCore = MonitoredProcess(
            identity: codexID, pid: 49104, ppid: 1420, pgid: 49104,
            name: "codex", executablePath: "/opt/homebrew/bin/codex",
            commandLine: "codex app-server --model gpt-5-codex",
            arguments: ["codex", "app-server", "--model", "gpt-5-codex"],
            workingDirectory: "/Users/demo/Projects/api-gateway",
            startDate: now.addingTimeInterval(-1940),
            role: .agentCore, agentKind: .codex, agentRootIdentity: codexID,
            harnessKind: .t3Code, harnessName: "T3 Code", paneIdentifier: "thr_09a", sessionName: "gateway-tests",
            hostAppName: "T3 Code", model: codexModel,
            contextEnv: ["T3CODE_THREAD_ID": "thr_09a", "T3CODE_THREAD_NAME": "gateway-tests"],
            lineage: ["T3 Code", "Codex"], depthFromAgent: 0,
            cpuPercent: 11.2 + wave2 * 4.0, memoryBytes: 295_000_000, residentBytes: 270_000_000,
            diskReadBytesPerSec: 95_000, diskWriteBytesPerSec: 110_000, threadCount: 10, listeningPorts: []
        )
        let codexCargo = MonitoredProcess(
            identity: ProcessIdentity(pid: 49231, startTimeSec: 1_766_101_400, startTimeUsec: 0),
            pid: 49231, ppid: 49104, pgid: 49231,
            name: "cargo", executablePath: "/Users/demo/.cargo/bin/cargo",
            commandLine: "cargo test --workspace",
            arguments: ["cargo", "test", "--workspace"],
            workingDirectory: "/Users/demo/Projects/api-gateway",
            startDate: now.addingTimeInterval(-260),
            role: .spawned, agentKind: .codex, agentRootIdentity: codexID,
            harnessKind: .t3Code, harnessName: "T3 Code", paneIdentifier: "thr_09a",
            hostAppName: "T3 Code", model: codexModel,
            lineage: ["T3 Code", "Codex", "bash", "cargo"], depthFromAgent: 2,
            cpuPercent: 78.0 + wave * 20.0, memoryBytes: 760_000_000, residentBytes: 710_000_000,
            diskReadBytesPerSec: 6_200_000, diskWriteBytesPerSec: 3_400_000, threadCount: 16, listeningPorts: []
        )

        // 3. Cursor IDE Harness + Renderer Helper + MCP Server
        let cursorCore = MonitoredProcess(
            identity: cursorID, pid: 2100, ppid: 1, pgid: 2100,
            name: "Cursor", executablePath: "/Applications/Cursor.app/Contents/MacOS/Cursor",
            commandLine: "/Applications/Cursor.app/Contents/MacOS/Cursor",
            arguments: ["/Applications/Cursor.app/Contents/MacOS/Cursor"],
            workingDirectory: "/Users/demo/Projects/docs-site",
            startDate: now.addingTimeInterval(-4200),
            role: .agentCore, agentKind: .cursor, agentRootIdentity: cursorID,
            harnessKind: .cursor, harnessName: "Cursor", hostAppName: nil, model: cursorModel,
            lineage: ["Cursor"], depthFromAgent: 0,
            cpuPercent: 5.4 + wave2 * 2.0, memoryBytes: 610_000_000, residentBytes: 570_000_000,
            diskReadBytesPerSec: 80_000, diskWriteBytesPerSec: 45_000, threadCount: 28, listeningPorts: []
        )
        let cursorRenderer = MonitoredProcess(
            identity: ProcessIdentity(pid: 2145, startTimeSec: 1_766_096_012, startTimeUsec: 0),
            pid: 2145, ppid: 2100, pgid: 2100,
            name: "Cursor Helper (Renderer)", executablePath: "/Applications/Cursor.app/Contents/Frameworks/Cursor Helper (Renderer).app/Contents/MacOS/Cursor Helper (Renderer)",
            commandLine: "/Applications/Cursor.app/Contents/Frameworks/Cursor Helper (Renderer).app/Contents/MacOS/Cursor Helper (Renderer) --type=renderer",
            arguments: ["Cursor Helper (Renderer)", "--type=renderer"],
            workingDirectory: "/Users/demo/Projects/docs-site",
            startDate: now.addingTimeInterval(-4190),
            role: .spawned, agentKind: .cursor, agentRootIdentity: cursorID,
            harnessKind: .cursor, harnessName: "Cursor", hostAppName: nil, model: cursorModel,
            lineage: ["Cursor", "Cursor Helper (Renderer)"], depthFromAgent: 1,
            cpuPercent: 3.6 + abs(wave) * 1.4, memoryBytes: 342_000_000, residentBytes: 318_000_000,
            diskReadBytesPerSec: 22_000, diskWriteBytesPerSec: 8_000, threadCount: 18, listeningPorts: []
        )
        let cursorMCP = MonitoredProcess(
            identity: ProcessIdentity(pid: 2188, startTimeSec: 1_766_096_040, startTimeUsec: 0),
            pid: 2188, ppid: 2100, pgid: 2188,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            commandLine: "node /Users/demo/.npm/_npx/mcp-server-filesystem/dist/index.js /Users/demo/Projects/docs-site",
            arguments: ["node", "mcp-server-filesystem", "/Users/demo/Projects/docs-site"],
            workingDirectory: "/Users/demo/Projects/docs-site",
            startDate: now.addingTimeInterval(-4160),
            role: .spawned, agentKind: .cursor, agentRootIdentity: cursorID,
            harnessKind: .cursor, harnessName: "Cursor", hostAppName: nil, model: cursorModel,
            lineage: ["Cursor", "node"], depthFromAgent: 1,
            cpuPercent: 0.4, memoryBytes: 64_000_000, residentBytes: 58_000_000,
            diskReadBytesPerSec: 4_000, diskWriteBytesPerSec: 2_000, threadCount: 6, listeningPorts: []
        )
        let herdrRemoteSSH = MonitoredProcess(
            identity: ProcessIdentity(pid: 912, startTimeSec: 1_766_090_120, startTimeUsec: 0),
            pid: 912, ppid: 862, pgid: 912,
            name: "ssh", executablePath: "/usr/bin/ssh",
            commandLine: "ssh -T dev-box exec herdr-core connect",
            arguments: ["ssh", "-T", "dev-box", "exec herdr-core connect"],
            workingDirectory: "/Users/demo",
            startDate: now.addingTimeInterval(-9200),
            role: .spawned, agentKind: .herdr, agentRootIdentity: herdrID,
            harnessKind: .herdr, harnessName: "Herdr", hostAppName: nil, model: .unknown,
            lineage: ["Herdr", "herdr-core", "ssh"], depthFromAgent: 2,
            cpuPercent: 0.3, memoryBytes: 14_000_000, residentBytes: 12_000_000,
            diskReadBytesPerSec: 0, diskWriteBytesPerSec: 0, threadCount: 2, listeningPorts: []
        )

        // 4. Hermes standalone in Ghostty
        let hermesCore = MonitoredProcess(
            identity: hermesID, pid: 50310, ppid: 1120, pgid: 50310,
            name: "hermes", executablePath: "/Users/demo/.local/bin/hermes",
            commandLine: "hermes gateway --profile ops",
            arguments: ["hermes", "gateway", "--profile", "ops"],
            workingDirectory: "/Users/demo/Projects/ops-bot",
            startDate: now.addingTimeInterval(-1480),
            role: .agentCore, agentKind: .hermes, agentRootIdentity: hermesID,
            harnessKind: .hermes, harnessName: "Hermes", hostAppName: "Ghostty", model: hermesModel,
            lineage: ["Ghostty", "Hermes"], depthFromAgent: 0,
            cpuPercent: 7.5 + abs(wave) * 3.0, memoryBytes: 215_000_000, residentBytes: 198_000_000,
            diskReadBytesPerSec: 42_000, diskWriteBytesPerSec: 28_000, threadCount: 8, listeningPorts: []
        )

        // 5. Ollama Local Inference
        let ollamaCore = MonitoredProcess(
            identity: ollamaID, pid: 42012, ppid: 1, pgid: 42012,
            name: "ollama", executablePath: "/opt/homebrew/bin/ollama",
            commandLine: "ollama run qwen2.5-coder:7b",
            arguments: ["ollama", "run", "qwen2.5-coder:7b"],
            workingDirectory: "/Users/demo",
            startDate: now.addingTimeInterval(-8400),
            role: .agentCore, agentKind: .ollama, agentRootIdentity: ollamaID,
            harnessKind: .ollama, harnessName: "Ollama", hostAppName: "Terminal", model: ollamaModel,
            lineage: ["Terminal", "Ollama"], depthFromAgent: 0,
            cpuPercent: 48.0 + wave2 * 18.0, memoryBytes: 4_620_000_000, residentBytes: 4_540_000_000,
            diskReadBytesPerSec: 210_000, diskWriteBytesPerSec: 0, threadCount: 18,
            listeningPorts: [ListeningPort(port: 11434, protocolName: "TCP", address: "127.0.0.1")]
        )

        // 6. Orphaned dev server left behind by exited Claude Code
        let orphanVite = MonitoredProcess(
            identity: ProcessIdentity(pid: 41180, startTimeSec: 1_766_092_400, startTimeUsec: 0),
            pid: 41180, ppid: 1, pgid: 41180,
            name: "node", executablePath: "/opt/homebrew/bin/node",
            commandLine: "node ./node_modules/.bin/vite --port 5173",
            arguments: ["node", "vite", "--port", "5173"],
            workingDirectory: "/Users/demo/Projects/landing-page",
            startDate: now.addingTimeInterval(-5600),
            role: .orphaned, agentKind: .claudeCode, agentRootIdentity: orphanRootID,
            harnessKind: .claudeCode, harnessName: "Claude Code", hostAppName: "iTerm2", model: orphanModel,
            lineage: ["iTerm2", "Claude Code", "(detached)", "node"], depthFromAgent: 1,
            cpuPercent: 3.1 + abs(wave) * 1.4, memoryBytes: 348_000_000, residentBytes: 320_000_000,
            diskReadBytesPerSec: 0, diskWriteBytesPerSec: 12_000, threadCount: 8,
            listeningPorts: [ListeningPort(port: 5173, protocolName: "TCP", address: "127.0.0.1")]
        )

        let systemSample1 = MonitoredProcess(
            identity: ProcessIdentity(pid: 310, startTimeSec: 1_766_080_000, startTimeUsec: 0),
            pid: 310, ppid: 1, pgid: 310,
            name: "WindowServer", executablePath: "/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer",
            commandLine: "WindowServer", arguments: ["WindowServer"], workingDirectory: "/",
            startDate: now.addingTimeInterval(-28800), role: .system, agentKind: nil,
            agentRootIdentity: nil, hostAppName: nil, model: nil,
            lineage: ["WindowServer"], depthFromAgent: 0,
            cpuPercent: 14.2, memoryBytes: 680_000_000, residentBytes: 650_000_000,
            diskReadBytesPerSec: 0, diskWriteBytesPerSec: 0, threadCount: 19, listeningPorts: []
        )

        let all = [
            herdrApp, herdrCore, herdrRemoteSSH,
            claudeCore, claudeNext, claudeVitest,
            piCore, piPlaywright,
            t3App, codexCore, codexCargo,
            cursorCore, cursorRenderer, cursorMCP,
            hermesCore, ollamaCore,
            orphanVite, systemSample1
        ]

        let sessions = [
            AgentSessionSummary(
                id: "demo-ollama", rootIdentity: ollamaID, agentKind: .ollama, model: ollamaModel,
                harnessKind: .ollama, harnessName: "Ollama", hostAppName: "Terminal",
                workingDirectory: "/Users/demo", startDate: ollamaCore.startDate, isOrphanGroup: false,
                selfProcess: ollamaCore, spawnedProcesses: []
            ),
            AgentSessionSummary(
                id: "demo-herdr", rootIdentity: herdrID, agentKind: .herdr, model: .unknown,
                harnessKind: .herdr, harnessName: "Herdr", hostAppName: nil,
                workingDirectory: "/Users/demo", startDate: herdrApp.startDate, isOrphanGroup: false,
                selfProcess: herdrApp, spawnedProcesses: [herdrCore, herdrRemoteSSH]
            ),
            AgentSessionSummary(
                id: "demo-claude", rootIdentity: claudeID, agentKind: .claudeCode, model: claudeModel,
                harnessKind: .herdr, harnessName: "Herdr", paneIdentifier: "w1:p1", sessionName: "checkout-ui",
                parentHarnessSessionID: "demo-herdr", hostAppName: "Herdr",
                workingDirectory: "/Users/demo/Projects/checkout-web",
                startDate: claudeCore.startDate, isOrphanGroup: false,
                selfProcess: claudeCore, spawnedProcesses: [claudeNext, claudeVitest]
            ),
            AgentSessionSummary(
                id: "demo-pi", rootIdentity: piID, agentKind: .pi, model: piModel,
                harnessKind: .herdr, harnessName: "Herdr", paneIdentifier: "w1:p2", sessionName: "ux-overhaul",
                parentHarnessSessionID: "demo-herdr", hostAppName: "Herdr",
                workingDirectory: "/Users/demo/Projects/whats-up",
                startDate: piCore.startDate, isOrphanGroup: false,
                selfProcess: piCore, spawnedProcesses: [piPlaywright]
            ),
            AgentSessionSummary(
                id: "demo-t3", rootIdentity: t3ID, agentKind: .t3Code, model: .unknown,
                harnessKind: .t3Code, harnessName: "T3 Code", hostAppName: nil,
                workingDirectory: "/Users/demo/Projects/api-gateway",
                startDate: t3App.startDate, isOrphanGroup: false,
                selfProcess: t3App, spawnedProcesses: []
            ),
            AgentSessionSummary(
                id: "demo-codex", rootIdentity: codexID, agentKind: .codex, model: codexModel,
                harnessKind: .t3Code, harnessName: "T3 Code", paneIdentifier: "thr_09a", sessionName: "gateway-tests",
                parentHarnessSessionID: "demo-t3", hostAppName: "T3 Code",
                workingDirectory: "/Users/demo/Projects/api-gateway",
                startDate: codexCore.startDate, isOrphanGroup: false,
                selfProcess: codexCore, spawnedProcesses: [codexCargo]
            ),
            AgentSessionSummary(
                id: "demo-cursor", rootIdentity: cursorID, agentKind: .cursor, model: cursorModel,
                harnessKind: .cursor, harnessName: "Cursor", hostAppName: nil,
                workingDirectory: "/Users/demo/Projects/docs-site",
                startDate: cursorCore.startDate, isOrphanGroup: false,
                selfProcess: cursorCore, spawnedProcesses: [cursorRenderer, cursorMCP]
            ),
            AgentSessionSummary(
                id: "demo-hermes", rootIdentity: hermesID, agentKind: .hermes, model: hermesModel,
                harnessKind: .hermes, harnessName: "Hermes", hostAppName: "Ghostty",
                workingDirectory: "/Users/demo/Projects/ops-bot",
                startDate: hermesCore.startDate, isOrphanGroup: false,
                selfProcess: hermesCore, spawnedProcesses: []
            ),
            AgentSessionSummary(
                id: "demo-orphan", rootIdentity: orphanRootID, agentKind: .claudeCode, model: orphanModel,
                harnessKind: .claudeCode, harnessName: "Claude Code", hostAppName: "iTerm2",
                workingDirectory: "/Users/demo/Projects/landing-page",
                startDate: orphanVite.startDate, isOrphanGroup: true,
                selfProcess: nil, spawnedProcesses: [orphanVite]
            )
        ]

        let models = [
            ModelSummary(
                id: ollamaModel.modelName, modelName: ollamaModel.modelName, confidence: .cliFlag,
                agentKinds: [.ollama], sessionCount: 1, processCount: 1,
                totalCPUPercent: ollamaCore.cpuPercent, selfMemoryBytes: ollamaCore.memoryBytes,
                spawnedMemoryBytes: 0, totalDiskBytesPerSec: ollamaCore.diskTotalBytesPerSec
            ),
            ModelSummary(
                id: claudeModel.modelName, modelName: claudeModel.modelName, confidence: .sessionLog,
                agentKinds: [.claudeCode], sessionCount: 1, processCount: 3,
                totalCPUPercent: claudeCore.cpuPercent + claudeNext.cpuPercent + claudeVitest.cpuPercent,
                selfMemoryBytes: claudeCore.memoryBytes,
                spawnedMemoryBytes: claudeNext.memoryBytes + claudeVitest.memoryBytes,
                totalDiskBytesPerSec: claudeCore.diskTotalBytesPerSec + claudeNext.diskTotalBytesPerSec + claudeVitest.diskTotalBytesPerSec
            ),
            ModelSummary(
                id: codexModel.modelName, modelName: codexModel.modelName, confidence: .cliFlag,
                agentKinds: [.codex], sessionCount: 1, processCount: 2,
                totalCPUPercent: codexCore.cpuPercent + codexCargo.cpuPercent,
                selfMemoryBytes: codexCore.memoryBytes, spawnedMemoryBytes: codexCargo.memoryBytes,
                totalDiskBytesPerSec: codexCore.diskTotalBytesPerSec + codexCargo.diskTotalBytesPerSec
            ),
            ModelSummary(
                id: piModel.modelName, modelName: piModel.modelName, confidence: .sessionLog,
                agentKinds: [.pi], sessionCount: 1, processCount: 2,
                totalCPUPercent: piCore.cpuPercent + piPlaywright.cpuPercent,
                selfMemoryBytes: piCore.memoryBytes, spawnedMemoryBytes: piPlaywright.memoryBytes,
                totalDiskBytesPerSec: piCore.diskTotalBytesPerSec + piPlaywright.diskTotalBytesPerSec
            ),
            ModelSummary(
                id: cursorModel.modelName, modelName: cursorModel.modelName, confidence: .config,
                agentKinds: [.cursor], sessionCount: 1, processCount: 1,
                totalCPUPercent: cursorCore.cpuPercent, selfMemoryBytes: cursorCore.memoryBytes,
                spawnedMemoryBytes: 0, totalDiskBytesPerSec: cursorCore.diskTotalBytesPerSec
            ),
            ModelSummary(
                id: hermesModel.modelName, modelName: hermesModel.modelName, confidence: .config,
                agentKinds: [.hermes], sessionCount: 1, processCount: 1,
                totalCPUPercent: hermesCore.cpuPercent, selfMemoryBytes: hermesCore.memoryBytes,
                spawnedMemoryBytes: 0, totalDiskBytesPerSec: hermesCore.diskTotalBytesPerSec
            )
        ]

        let ports = [
            PortEntry(port: claudeNext.listeningPorts[0], process: claudeNext),
            PortEntry(port: t3App.listeningPorts[0], process: t3App),
            PortEntry(port: orphanVite.listeningPorts[0], process: orphanVite),
            PortEntry(port: ollamaCore.listeningPorts[0], process: ollamaCore)
        ]

        let cores = Double(max(1, baseSystem.coreCount))
        let totalProcCPUNorm = all.reduce(0.0) { $0 + ($1.cpuPercent / cores) }
        let totalProcMem = all.reduce(UInt64(0)) { $0 + $1.memoryBytes }
        let gib: UInt64 = 1_073_741_824
        let requiredTotalMem = totalProcMem &+ (3 * gib)
        let macMemoryTiers: [UInt64] = [16, 24, 32, 36, 48, 64, 96, 128].map { $0 * gib }
        let consistentTotalMem: UInt64 = {
            if baseSystem.totalMemoryBytes >= requiredTotalMem {
                return baseSystem.totalMemoryBytes
            }
            return macMemoryTiers.first(where: { $0 >= requiredTotalMem }) ?? requiredTotalMem
        }()
        let minConsistentUsed = totalProcMem &+ (1_400_000_000)
        let consistentUsedMem = min(consistentTotalMem, max(baseSystem.usedMemoryBytes, minConsistentUsed))
        let safeWired = min(baseSystem.wiredMemoryBytes, consistentUsedMem / 3)
        let safeCompressed = min(baseSystem.compressedMemoryBytes, (consistentUsedMem - safeWired) / 3)
        let nonActiveUsed = safeWired &+ safeCompressed
        let safeActive = consistentUsedMem > nonActiveUsed ? (consistentUsedMem - nonActiveUsed) : 0
        let safeFree = consistentTotalMem > consistentUsedMem ? (consistentTotalMem - consistentUsedMem) : 0
        let targetTotalCPU = min(100, totalProcCPUNorm + 3.2)
        let targetUserCPU = targetTotalCPU * 0.78
        let targetSysCPU = targetTotalCPU * 0.22
        let demoPressure: MemoryPressureLevel = {
            let ratio = consistentTotalMem > 0 ? Double(consistentUsedMem) / Double(consistentTotalMem) : 0
            if ratio >= 0.88 { return .critical }
            if ratio >= 0.78 { return .warn }
            return .normal
        }()
        let consistentSystem = SystemMetricsSnapshot(
            chipName: baseSystem.chipName,
            coreCount: baseSystem.coreCount,
            cpuUserPercent: targetUserCPU,
            cpuSystemPercent: targetSysCPU,
            cpuIdlePercent: max(0, 100 - targetTotalCPU),
            totalMemoryBytes: consistentTotalMem,
            activeMemoryBytes: safeActive,
            wiredMemoryBytes: safeWired,
            compressedMemoryBytes: safeCompressed,
            freeMemoryBytes: safeFree,
            swapUsedBytes: baseSystem.swapUsedBytes,
            memoryPressureLevel: demoPressure,
            thermalLevel: baseSystem.thermalLevel,
            gpuUtilizationPercent: max(baseSystem.gpuUtilizationPercent ?? 0, 38.0 + abs(wave2) * 24.0)
        )

        return MonitorSnapshot(
            timestamp: now,
            system: consistentSystem,
            allProcesses: all,
            agentSessions: sessions,
            modelSummaries: models,
            aiPorts: ports,
            isDemoData: true
        )
    }

    /// Generates a 30-minute synthetic history timeline with realistic past incidents
    /// (e.g. Cargo build spike under T3 Code/Codex, Ollama + Next.js RAM surge under Herdr/Claude, Playwright burst under Pi).
    public static func makeDemoHistory(
        now: Date = Date(),
        baseSystem: SystemMetricsSnapshot,
        titleResolver: ((MonitoredProcess) -> String)? = nil
    ) -> [HistoryPoint] {
        // 180 points @ 10s intervals covering -30m...-10s, plus 6 points @ 1.5s for the last 9s
        var offsets: [TimeInterval] = []
        for step in stride(from: 180, through: 1, by: -1) {
            offsets.append(-Double(step) * 10.0)
        }
        for step in stride(from: 6, through: 1, by: -1) {
            offsets.append(-Double(step) * 1.5)
        }

        let cores = Double(max(1, baseSystem.coreCount))
        var points: [HistoryPoint] = []
        points.reserveCapacity(offsets.count)

        for (idx, offset) in offsets.enumerated() {
            let ts = now.addingTimeInterval(offset)
            let minutesAgo = -offset / 60.0 // 30.0 -> 0.0
            let baseSnap = makeSnapshot(tick: idx, baseSystem: baseSystem)

            // Shape realistic multi-incident envelopes across the 30-minute span
            let cargoSpike = gaussian(minutesAgo, center: 18.2, sigma: 1.45)        // Big CPU spike from T3 Code -> Codex -> cargo test
            let ollamaSurge = gaussian(minutesAgo, center: 11.4, sigma: 2.1)        // Large RAM + CPU surge from Ollama + Claude next dev
            let playwrightBurst = gaussian(minutesAgo, center: 4.8, sigma: 1.15)    // Playwright + Vitest burst in Herdr -> Pi & Claude
            let cursorIndexSpike = gaussian(minutesAgo, center: 24.5, sigma: 1.3)   // Cursor IDE indexing burst early in window

            // Smoothly blend multipliers to 1.0 as minutesAgo -> 0 so live demo ticks connect seamlessly
            let liveBlend = min(1.0, max(0.0, 1.0 - (minutesAgo / 3.0)))
            func lerpToOne(_ factor: Double) -> Double {
                factor + (1.0 - factor) * liveBlend
            }

            let adjustedProcs: [MonitoredProcess] = baseSnap.allProcesses.map { proc in
                var cpu = proc.cpuPercent
                var mem = proc.memoryBytes
                var diskR = proc.diskReadBytesPerSec
                var diskW = proc.diskWriteBytesPerSec

                if proc.name == "cargo" {
                    let shapedCPU = max(4.0, (18.0 + cargoSpike * (cores * 42.0)))
                    cpu = shapedCPU + (proc.cpuPercent - shapedCPU) * liveBlend
                    mem = UInt64(Double(proc.memoryBytes) * lerpToOne(0.65 + cargoSpike * 1.35))
                    diskR *= lerpToOne(0.4 + cargoSpike * 2.4)
                    diskW *= lerpToOne(0.4 + cargoSpike * 2.2)
                } else if proc.agentKind == .codex && proc.role == .agentCore {
                    cpu = max(3.0, proc.cpuPercent * lerpToOne(0.6 + cargoSpike * 1.5))
                } else if proc.agentKind == .ollama {
                    cpu = max(6.0, proc.cpuPercent * lerpToOne(0.45 + ollamaSurge * 2.1))
                    mem = UInt64(Double(proc.memoryBytes) * lerpToOne(0.62 + ollamaSurge * 0.72))
                } else if proc.commandLine.contains("next dev") {
                    cpu = max(5.0, proc.cpuPercent * lerpToOne(0.55 + ollamaSurge * 1.15 + playwrightBurst * 0.85))
                    mem = UInt64(Double(proc.memoryBytes) * lerpToOne(0.78 + ollamaSurge * 0.65))
                } else if proc.commandLine.contains("playwright") {
                    cpu = max(2.0, proc.cpuPercent * lerpToOne(0.35 + playwrightBurst * 2.6))
                    mem = UInt64(Double(proc.memoryBytes) * lerpToOne(0.55 + playwrightBurst * 1.1))
                } else if proc.commandLine.contains("vitest") {
                    cpu = max(2.0, proc.cpuPercent * lerpToOne(0.4 + playwrightBurst * 1.8))
                    mem = UInt64(Double(proc.memoryBytes) * lerpToOne(0.7 + playwrightBurst * 0.6))
                } else if proc.agentKind == .cursor {
                    cpu = max(1.5, proc.cpuPercent * lerpToOne(0.7 + cursorIndexSpike * 3.8))
                    mem = UInt64(Double(proc.memoryBytes) * lerpToOne(0.85 + cursorIndexSpike * 0.55))
                }

                return MonitoredProcess(
                    identity: proc.identity,
                    pid: proc.pid,
                    ppid: proc.ppid,
                    pgid: proc.pgid,
                    name: proc.name,
                    executablePath: proc.executablePath,
                    commandLine: proc.commandLine,
                    arguments: proc.arguments,
                    workingDirectory: proc.workingDirectory,
                    startDate: proc.startDate,
                    role: proc.role,
                    agentKind: proc.agentKind,
                    agentRootIdentity: proc.agentRootIdentity,
                    harnessKind: proc.harnessKind,
                    harnessName: proc.harnessName,
                    paneIdentifier: proc.paneIdentifier,
                    sessionName: proc.sessionName,
                    hostAppName: proc.hostAppName,
                    model: proc.model,
                    contextEnv: proc.contextEnv,
                    lineage: proc.lineage,
                    depthFromAgent: proc.depthFromAgent,
                    cpuPercent: cpu,
                    memoryBytes: mem,
                    residentBytes: min(mem, proc.residentBytes),
                    diskReadBytesPerSec: diskR,
                    diskWriteBytesPerSec: diskW,
                    threadCount: proc.threadCount,
                    listeningPorts: proc.listeningPorts,
                    isSuspended: proc.isSuspended
                )
            }

            let aiTotalCPU = min(96.0, adjustedProcs.filter { $0.role.isAIRelated }.reduce(0.0) { $0 + ($1.cpuPercent / cores) })
            let sysTotalCPU = min(99.0, aiTotalCPU + 5.0 + abs(sin(Double(idx) * 0.17)) * 4.5)
            let aiMem = adjustedProcs.filter { $0.role.isAIRelated }.reduce(UInt64(0)) { $0 &+ $1.memoryBytes }
            let totalMem = baseSnap.system.totalMemoryBytes
            let usedMem = min(totalMem, max(aiMem &+ 2_400_000_000, baseSnap.system.usedMemoryBytes))
            let ratio = totalMem > 0 ? Double(usedMem) / Double(totalMem) : 0
            let pressure: MemoryPressureLevel = ratio >= 0.88 ? .critical : (ratio >= 0.78 ? .warn : .normal)
            let thermal: ThermalLevel = sysTotalCPU >= 65 ? .fair : .nominal
            let gpu = min(98.0, 14.0 + ollamaSurge * 64.0 + playwrightBurst * 18.0 + abs(cos(Double(idx) * 0.21)) * 6.0)

            let sys = SystemMetricsSnapshot(
                chipName: baseSnap.system.chipName,
                coreCount: baseSnap.system.coreCount,
                cpuUserPercent: sysTotalCPU * 0.78,
                cpuSystemPercent: sysTotalCPU * 0.22,
                cpuIdlePercent: max(0, 100.0 - sysTotalCPU),
                totalMemoryBytes: totalMem,
                activeMemoryBytes: usedMem > (baseSnap.system.wiredMemoryBytes &+ baseSnap.system.compressedMemoryBytes)
                    ? usedMem - baseSnap.system.wiredMemoryBytes - baseSnap.system.compressedMemoryBytes
                    : usedMem / 2,
                wiredMemoryBytes: baseSnap.system.wiredMemoryBytes,
                compressedMemoryBytes: baseSnap.system.compressedMemoryBytes,
                freeMemoryBytes: totalMem > usedMem ? totalMem - usedMem : 0,
                swapUsedBytes: ollamaSurge > 0.5 ? UInt64(ollamaSurge * 1_600_000_000) : baseSnap.system.swapUsedBytes,
                memoryPressureLevel: pressure,
                thermalLevel: thermal,
                gpuUtilizationPercent: gpu
            )

            let syntheticSnap = MonitorSnapshot(
                timestamp: ts,
                system: sys,
                allProcesses: adjustedProcs,
                agentSessions: baseSnap.agentSessions,
                modelSummaries: baseSnap.modelSummaries,
                aiPorts: baseSnap.aiPorts,
                isDemoData: true
            )
            points.append(HistoryPointBuilder.build(from: syntheticSnap, timestampOverride: ts, titleResolver: titleResolver))
        }

        return points
    }

    private static func gaussian(_ x: Double, center: Double, sigma: Double) -> Double {
        let d = (x - center) / max(0.001, sigma)
        return exp(-0.5 * d * d)
    }
}
