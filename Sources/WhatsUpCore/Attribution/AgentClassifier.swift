import Foundation

/// Classifies processes into known AI coding agents, orchestrator harnesses,
/// local LLM runtimes, and host apps (terminals/IDEs).
public enum AgentClassifier {
    private static let shellNames: Set<String> = [
        "zsh", "bash", "sh", "fish", "dash", "tcsh", "csh", "nu", "login"
    ]

    /// Search, viewer, and indexing utilities that may reference AI tool names in arguments without being AI processes.
    private static let nonAgentUtilityNames: Set<String> = [
        "grep", "egrep", "fgrep", "rg", "ag", "ack", "fd", "find",
        "cat", "less", "more", "tail", "head", "sed", "awk", "ps", "lsof", "pgrep", "pkill",
        "vim", "nvim", "vi", "nano", "emacs", "mdworker", "mdworker_shared", "mds", "spotlight"
    ]

    /// True for WhatsUp itself so the monitor never reports itself as an AI process even when launched from an agent terminal.
    public static func isSelfMonitorProcess(_ process: RawProcessInfo) -> Bool {
        let name = process.name.lowercased()
        let path = process.executablePath.lowercased()
        return name == "whatsup" || path.contains("whatsup.app") || path.hasSuffix("/whatsup")
    }

    /// Detects if a single process is itself an AI agent root, workspace harness, or local model runtime.
    public static func classifyAgent(for process: RawProcessInfo) -> AgentKind? {
        let name = process.name.lowercased()
        let path = process.executablePath.lowercased()
        let cmd = process.commandLine.lowercased()
        let firstArg = process.arguments.first?.lowercased() ?? ""

        // Ignore our own monitor app and macOS system XPC/framework services
        if isSelfMonitorProcess(process) {
            return nil
        }
        if path.hasPrefix("/system/") || path.hasPrefix("/usr/libexec/") || path.hasPrefix("/usr/sbin/") {
            return nil
        }

        // Ignore shells and text/search utilities simply referencing an agent keyword in arguments
        if shellNames.contains(name) || nonAgentUtilityNames.contains(name) {
            return nil
        }

        // 1. Herdr (agent-native workspace manager & persistent terminal runtime: Herdr.app + herdr-core / hc)
        if path.contains("/herdr.app/") || path.contains("/herdr core.app/") || path.contains("/herdr-core/") {
            if name.contains("helper") && !name.contains("herdr-core") {
                return nil
            }
            return .herdr
        }
        if name == "herdr" || name == "herdr-core" || (name == "hc" && path.contains("herdr")) {
            return .herdr
        }
        if name == "ssh" && (cmd.contains("herdr-core") || cmd.contains("/herdr-core/")) {
            return .herdr
        }

        // 2. T3 Code (multi-agent control plane: T3 Code.app + t3 / t3code server daemon)
        if path.contains("/t3 code.app/") || path.contains("/t3code.app/") {
            if name.contains("helper") {
                return nil
            }
            return .t3Code
        }
        if name == "t3code" || name == "t3-code" ||
            path.contains("/t3code/") || path.contains("/t3-code/") ||
            isNodeOrBunScript(name: name, cmd: cmd, markers: [
                "@t3code/",
                "/t3code/",
                "/t3-code/",
                "pingdotgg/t3code",
                "t3-code/dist"
            ]) {
            return .t3Code
        }
        if name == "t3" {
            let hasT3Signal = path.contains("t3code") ||
                path.contains("t3-code") ||
                path.contains("/.t3/") ||
                process.contextEnvVars["T3CODE_HOME"] != nil ||
                process.contextEnvVars["T3_CODE_HOME"] != nil ||
                process.arguments.dropFirst().contains { arg in
                    let low = arg.lowercased()
                    return low == "serve" || low == "server" || low == "desktop" || low == "thread" || low == "pair"
                }
            if hasT3Signal {
                return .t3Code
            }
        }

        // 3. Antigravity IDE / Language Server / agy CLI
        if name == "antigravity" ||
            name == "agy" ||
            name.contains("antigravity") ||
            path.contains("/antigravity.app/") ||
            (name.hasPrefix("language_server") && (path.contains("antigravity") || cmd.contains("antigravity"))) {
            // Let standard Electron GPU/Renderer/Utility helpers roll up under the main app
            if name.contains("helper") && !name.contains("plugin") && !cmd.contains("sidecar_sdk") {
                return nil
            }
            return .antigravity
        }

        // 4. Cursor IDE & Cursor CLI Agent (never matches macOS CursorUIViewService)
        if path.contains("/cursor.app/") && !name.contains("helper") {
            return .cursor
        }
        if name == "cursor-agent" ||
            path.contains("/cursor-agent/") ||
            (path.contains("/cursor.app/") && cmd.contains("cursor-agent")) ||
            (name == "agent" && (path.contains("/cursor") || path.contains("/.cursor/"))) ||
            isNodeOrBunScript(name: name, cmd: cmd, markers: ["cursor-agent", "/.cursor/agent"]) {
            return .cursor
        }

        // 5. Claude Code
        if name == "claude" || name == "claude-code" ||
            path.contains("/.local/share/claude/") ||
            path.contains("/@anthropic-ai/claude-code") ||
            isNodeOrBunScript(name: name, cmd: cmd, markers: [
                "@anthropic-ai/claude-code",
                "/claude-code/cli.js",
                "/claude/cli.js",
                "claude-code/bin/claude"
            ]) {
            return .claudeCode
        }

        // 6. OpenAI Codex (CLI + Desktop Codex.app + codex app-server)
        if path.contains("/codex.app/") {
            if name.contains("helper") && !cmd.contains("app-server") {
                return nil
            }
            return .codex
        }
        if name == "codex" ||
            name.hasPrefix("codex-") ||
            path.contains("/@openai/codex") ||
            isNodeOrBunScript(name: name, cmd: cmd, markers: [
                "@openai/codex",
                "/codex/bin/codex",
                "codex-cli"
            ]) {
            return .codex
        }

        // 7. Pi Coding Agent (@earendil-works/pi-coding-agent / @mariozechner/pi-coding-agent)
        // Guard: NEVER match ~/.local/share/pi-node/ alone as Pi (that's a Node runtime symlink).
        if name == "pi" && !path.hasPrefix("/usr/bin/") && !path.hasPrefix("/bin/") {
            return .pi
        }
        if path.contains("pi-coding-agent") || path.contains("/.pi/agent/") {
            return .pi
        }
        if isNodeOrBunScript(name: name, cmd: cmd, markers: [
            "@earendil-works/pi-coding-agent",
            "@mariozechner/pi-coding-agent",
            "/pi-coding-agent/",
            "pi-coding-agent/dist"
        ]) {
            return .pi
        }
        if isJSRuntime(name: name),
           let scriptArg = process.arguments.dropFirst().first(where: { !$0.hasPrefix("-") })?.lowercased(),
           (scriptArg.hasSuffix("/bin/pi") || scriptArg.hasSuffix("/pi.js") || scriptArg.contains("pi-coding-agent")) {
            return .pi
        }

        // 8. Hermes Agent (NousResearch/hermes-agent)
        if name == "hermes" || name == "hermes-agent" ||
            path.contains("/.hermes/") || path.contains("/hermes-agent/") {
            return .hermes
        }
        if (name.hasPrefix("python") || name == "uv" || name == "uvx") && (
            cmd.contains("hermes_cli") ||
            cmd.contains("hermes_agent") ||
            cmd.contains("hermes-agent") ||
            cmd.contains("/.hermes/") ||
            cmd.contains(" -m hermes") ||
            cmd.contains("/bin/hermes") ||
            firstArg.hasSuffix("/hermes")
        ) {
            return .hermes
        }

        // 9. Gemini CLI
        if name == "gemini" ||
            path.contains("/@google/gemini-cli") ||
            isNodeOrBunScript(name: name, cmd: cmd, markers: [
                "@google/gemini-cli",
                "/gemini-cli/"
            ]) {
            return .geminiCLI
        }

        // 10. Windsurf / Codeium
        if (path.contains("/windsurf.app/") && !name.contains("helper")) ||
            name == "windsurf" ||
            (name.hasPrefix("language_server") && cmd.contains("codeium")) {
            return .windsurf
        }

        // 11. Aider
        if name == "aider" ||
            (name.hasPrefix("python") && (cmd.contains(" -m aider") || cmd.contains("/aider") || firstArg.hasSuffix("/aider"))) {
            return .aider
        }

        // 12. OpenCode
        if name == "opencode" || path.contains("/opencode/") ||
            isNodeOrBunScript(name: name, cmd: cmd, markers: ["opencode-ai", "/opencode/bin/"]) {
            return .openCode
        }

        // 13. Goose
        if name == "goose" && (path.contains("goose") || cmd.contains("session") || cmd.contains("run") || cmd.contains("mcp")) {
            return .goose
        }

        // 14. Amp
        if name == "amp" && (path.contains("/amp") || cmd.contains("ampcode") || cmd.contains("@sourcegraph/amp")) {
            return .amp
        }

        // 15. GitHub Copilot CLI / agent
        if name == "copilot" || name == "copilot-agent" || cmd.contains("copilot-language-server") {
            return .copilot
        }

        // 16. Local LLM Runtimes
        if name == "ollama" || path.contains("/ollama.app/") || name == "ollama_llama_server" {
            return .ollama
        }
        if name == "llama-server" || name == "llama-cli" || (name == "main" && cmd.contains(".gguf")) {
            return .llamaCpp
        }
        if (path.contains("/lm studio.app/") || name == "lm studio") && !name.contains("helper") {
            return .lmStudio
        }
        if name.hasPrefix("python") && (cmd.contains("mlx_lm.server") || cmd.contains("mlx_lm.generate") || cmd.contains("mlx_vlm")) {
            return .mlx
        }

        // 17. Standalone local AI proxy or unattached MCP server (explicitly AI infrastructure, unknown owning agent)
        if isNodeOrBunScript(name: name, cmd: cmd, markers: [
            "claude-openai-proxy",
            "@modelcontextprotocol/server-",
            "mcp-server-"
        ]) || (name.hasPrefix("python") && (cmd.contains("fastmcp") || cmd.contains("mcp_server"))) {
            return .unknownAI
        }

        return nil
    }

    /// True if the process is a bare interactive login shell (e.g. `/bin/zsh -l` sitting in a terminal pane)
    /// rather than a command execution (`zsh -c "..."`) or listening server.
    public static func isBareInteractiveShell(_ process: RawProcessInfo) -> Bool {
        let name = process.name.lowercased()
        guard shellNames.contains(name) else { return false }
        guard process.listeningPorts.isEmpty else { return false }

        // Check arguments after argv[0]
        let tail = process.arguments.dropFirst()
        if tail.isEmpty { return true }

        for arg in tail {
            if arg == "-c" || arg == "--command" { return false }
            if !arg.hasPrefix("-") {
                // Executing a script file (e.g. `zsh ./script.sh`)
                return false
            }
            // Combined short flags like `-lc`
            if arg.hasPrefix("-"), !arg.hasPrefix("--"), arg.contains("c") {
                return false
            }
        }
        return true
    }

    /// Infers a workspace/orchestrator harness from a single process in the ancestry chain.
    public static func workspaceHarness(for process: RawProcessInfo) -> (kind: AgentKind, name: String)? {
        let name = process.name.lowercased()
        let path = process.executablePath.lowercased()
        let cmd = process.commandLine.lowercased()

        if path.contains("/herdr.app/") || path.contains("/herdr core.app/") || path.contains("/herdr-core/") ||
            name == "herdr" || name == "herdr-core" || (name == "hc" && path.contains("herdr")) {
            return (.herdr, "Herdr")
        }
        if path.contains("/t3 code.app/") || path.contains("/t3code.app/") ||
            name == "t3code" || name == "t3-code" ||
            (name == "t3" && (path.contains("t3code") || path.contains("/.t3/") || cmd.contains("serve"))) {
            return (.t3Code, "T3 Code")
        }
        if path.contains("/antigravity.app/") || name == "antigravity" ||
            (name.hasPrefix("language_server") && (path.contains("antigravity") || cmd.contains("antigravity"))) {
            return (.antigravity, "Antigravity")
        }
        if path.contains("/cursor.app/") {
            return (.cursor, "Cursor")
        }
        if path.contains("/windsurf.app/") {
            return (.windsurf, "Windsurf")
        }
        return nil
    }

    /// Infers harness attribution and optional pane/thread ID from non-secret environment variables.
    public static func harnessFromEnv(_ env: [String: String]) -> (kind: AgentKind, name: String, paneID: String?)? {
        if env["HERDR_ENV"] == "1" || env["HERDR_PANE_ID"] != nil {
            return (.herdr, "Herdr", env["HERDR_PANE_ID"])
        }
        if env["T3CODE_HOME"] != nil || env["T3_CODE_HOME"] != nil || env["T3CODE_THREAD_ID"] != nil {
            return (.t3Code, "T3 Code", env["T3CODE_THREAD_ID"])
        }
        if env["ANTIGRAVITY_AGENT"] != nil {
            return (.antigravity, "Antigravity", nil)
        }
        if env["CURSOR_AGENT"] != nil {
            return (.cursor, "Cursor", nil)
        }
        return nil
    }

    /// Infers owning agent for an already-detached process (orphaned before WhatsUp launched)
    /// using non-secret agent session environment markers.
    public static func detachedAgentFromEnv(_ process: RawProcessInfo) -> AgentKind? {
        guard !isBareInteractiveShell(process) else { return nil }
        let env = process.contextEnvVars
        if env["CLAUDECODE"] == "1" || env["CLAUDE_CODE_ENTRYPOINT"] != nil {
            return .claudeCode
        }
        if env["CODEX_THREAD_ID"] != nil || env["CODEX_SANDBOX"] != nil {
            return .codex
        }
        if env["HERMES_SESSION_ID"] != nil {
            return .hermes
        }
        if env["CURSOR_AGENT"] == "1" {
            return .cursor
        }
        return nil
    }

    /// Returns a friendly host app name (harness, terminal, IDE, launcher) when the process is a known host.
    public static func hostAppName(for process: RawProcessInfo) -> String? {
        if let harness = workspaceHarness(for: process) {
            return harness.name
        }

        let path = process.executablePath
        // Extract .app bundle name if present (skip helpers)
        if let appRange = path.range(of: ".app/") {
            let prefix = String(path[..<appRange.lowerBound])
            if let lastSlash = prefix.lastIndex(of: "/") {
                let appName = String(prefix[prefix.index(after: lastSlash)...])
                if !appName.isEmpty && !appName.lowercased().contains("helper") {
                    return canonicalHostName(appName)
                }
            }
        }

        let lower = process.name.lowercased()
        switch lower {
        case "ghostty": return "Ghostty"
        case "iterm2", "itermserver": return "iTerm2"
        case "warp": return "Warp"
        case "terminal": return "Terminal"
        case "alacritty": return "Alacritty"
        case "kitty": return "kitty"
        case "wezterm-gui", "wezterm": return "WezTerm"
        case "tmux": return "tmux"
        case "screen": return "screen"
        case "zed": return "Zed"
        case "xcode": return "Xcode"
        case "codex": return "Codex"
        case "code", "electron":
            let lowPath = path.lowercased()
            if lowPath.contains("visual studio code") { return "VS Code" }
            if lowPath.contains("cursor.app") { return "Cursor" }
            if lowPath.contains("windsurf.app") { return "Windsurf" }
            if lowPath.contains("antigravity.app") { return "Antigravity" }
            if lowPath.contains("t3 code.app") || lowPath.contains("t3code.app") { return "T3 Code" }
            if lowPath.contains("herdr.app") { return "Herdr" }
            if lowPath.contains("codex.app") { return "Codex" }
            return nil
        default:
            return nil
        }
    }

    public static func hostAppNameFromTermProgram(_ termProgram: String?) -> String? {
        guard let raw = termProgram?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        switch raw.lowercased() {
        case "ghostty": return "Ghostty"
        case "iterm.app", "iterm2": return "iTerm2"
        case "apple_terminal": return "Terminal"
        case "warpterminal", "warp": return "Warp"
        case "vscode": return "VS Code"
        case "cursor": return "Cursor"
        case "zed": return "Zed"
        case "wezterm": return "WezTerm"
        case "herdr": return "Herdr"
        case "tmux": return "tmux"
        default: return nil
        }
    }

    private static func canonicalHostName(_ raw: String) -> String {
        switch raw {
        case "Visual Studio Code": "VS Code"
        case "iTerm", "iTerm2": "iTerm2"
        case "Terminal": "Terminal"
        case "Ghostty": "Ghostty"
        case "Antigravity": "Antigravity"
        case "Cursor": "Cursor"
        case "Windsurf": "Windsurf"
        case "Herdr", "Herdr Core": "Herdr"
        case "T3 Code", "T3Code": "T3 Code"
        case "Codex": "Codex"
        case "Claude": "Claude Desktop"
        case "Xcode": "Xcode"
        case "Zed": "Zed"
        case "Warp": "Warp"
        default: raw
        }
    }

    private static func isJSRuntime(name: String) -> Bool {
        ["node", "bun", "deno", "electron"].contains(name) || name.hasPrefix("node")
    }

    private static func isNodeOrBunScript(name: String, cmd: String, markers: [String]) -> Bool {
        guard isJSRuntime(name: name) else { return false }
        return markers.contains { cmd.contains($0) }
    }
}
