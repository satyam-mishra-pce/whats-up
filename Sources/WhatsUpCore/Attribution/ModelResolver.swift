import Foundation
import SQLite3

/// Resolves the active LLM model for an AI agent process using non-secret signals:
/// 1. CLI arguments (`--model`, `-m`, `--model=`, `-c model=...`, `.gguf` paths)
/// 2. Whitelisted model environment variables (never API keys or tokens)
/// 3. Optional local agent config / session metadata (read-only)
public final class ModelResolver: @unchecked Sendable {
    private struct FileCacheEntry {
        let mtime: Date
        let value: String?
    }

    private var fileCache: [String: FileCacheEntry] = [:]
    private let maxFileCacheEntries = 256
    private let fileManager = FileManager.default
    private let homeDir: String

    private func setFileCache(_ key: String, entry: FileCacheEntry) {
        if fileCache.count >= maxFileCacheEntries, fileCache[key] == nil {
            // Evict oldest-modified entries when the cache grows large over long-lived sessions
            let dropCount = max(1, fileCache.count / 4)
            let oldestKeys = fileCache.sorted { $0.value.mtime < $1.value.mtime }.prefix(dropCount).map(\.key)
            for k in oldestKeys { fileCache.removeValue(forKey: k) }
        }
        fileCache[key] = entry
    }

    public init(homeDirectory: String = NSHomeDirectory()) {
        self.homeDir = homeDirectory
    }

    public func resolve(
        for process: RawProcessInfo,
        agentKind: AgentKind,
        readSessionLogs: Bool = true
    ) -> ModelAttribution {
        // 1. CLI flags (highest confidence)
        if let fromArgs = Self.parseModelFromArguments(process.arguments, agentKind: agentKind) {
            return ModelAttribution(
                modelName: fromArgs.name,
                confidence: .cliFlag,
                sourceDetail: fromArgs.detail
            )
        }

        // 2. Whitelisted environment variables
        if let fromEnv = Self.parseModelFromEnv(process.modelEnvVars, agentKind: agentKind) {
            return ModelAttribution(
                modelName: fromEnv.name,
                confidence: .envVar,
                sourceDetail: "Env var \(fromEnv.key)"
            )
        }

        // 3. Local agent session logs / config files (optional, cached by mtime)
        if readSessionLogs {
            if agentKind == .codex, let session = codexSessionModel(pid: process.pid) {
                return session
            }
            if let fromLog = resolveFromLocalFiles(
                agentKind: agentKind,
                workingDirectory: process.workingDirectory,
                contextEnv: process.contextEnvVars
            ) {
                return fromLog
            }
        }

        // 4. Fallback unknown
        return ModelAttribution(
            modelName: "Unknown Model",
            confidence: .unknown,
            sourceDetail: "\(agentKind.displayName) did not expose an active model via flags or local metadata"
        )
    }

    // MARK: - CLI Argument Parsing

    public static func parseModelFromArguments(
        _ arguments: [String],
        agentKind: AgentKind
    ) -> (name: String, detail: String)? {
        guard !arguments.isEmpty else { return nil }

        // Handle `ollama run <model>`
        if agentKind == .ollama {
            if let runIdx = arguments.firstIndex(of: "run"), runIdx + 1 < arguments.count {
                let candidate = arguments[runIdx + 1]
                if !candidate.hasPrefix("-") {
                    return (cleanModelName(candidate), "ollama run arg")
                }
            }
            if let gguf = arguments.first(where: { $0.lowercased().hasSuffix(".gguf") }) {
                let file = (gguf as NSString).lastPathComponent
                return (file.replacingOccurrences(of: ".gguf", with: ""), "GGUF model file")
            }
        }

        var i = 0
        while i < arguments.count {
            let arg = arguments[i]
            if arg == "--model" || arg == "-m" || arg == "-model" {
                if i + 1 < arguments.count {
                    let next = arguments[i + 1]
                    if !next.isEmpty && !next.hasPrefix("-") {
                        return (cleanModelName(next), "CLI flag \(arg)")
                    }
                }
            } else if arg.hasPrefix("--model=") {
                let val = String(arg.dropFirst("--model=".count))
                if !val.isEmpty {
                    return (cleanModelName(val), "CLI flag --model=")
                }
            } else if arg.hasPrefix("-m=") {
                let val = String(arg.dropFirst("-m=".count))
                if !val.isEmpty {
                    return (cleanModelName(val), "CLI flag -m=")
                }
            } else if (arg == "-c" || arg == "--config"), i + 1 < arguments.count {
                // Codex supports `-c model="gpt-5-codex"`
                let next = arguments[i + 1]
                if next.hasPrefix("model=") {
                    let raw = String(next.dropFirst("model=".count)).trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                    if !raw.isEmpty {
                        return (cleanModelName(raw), "CLI flag \(arg) model=")
                    }
                }
            } else if arg.lowercased().hasSuffix(".gguf") {
                let file = (arg as NSString).lastPathComponent
                return (file.replacingOccurrences(of: ".gguf", with: ""), "GGUF argument")
            }
            i += 1
        }

        return nil
    }

    public static func parseModelFromEnv(
        _ envVars: [String: String],
        agentKind: AgentKind
    ) -> (key: String, name: String)? {
        guard !envVars.isEmpty else { return nil }
        let priority: [String]
        switch agentKind {
        case .claudeCode:
            priority = ["ANTHROPIC_MODEL", "CLAUDE_CODE_MODEL", "CLAUDE_MODEL", "CLAUDE_CODE_SUBAGENT_MODEL"]
        case .codex:
            priority = ["CODEX_MODEL", "OPENAI_MODEL"]
        case .pi:
            priority = ["PI_MODEL", "PI_DEFAULT_MODEL"]
        case .hermes:
            priority = ["HERMES_MODEL", "OPENROUTER_MODEL", "LLM_MODEL"]
        case .cursor:
            priority = ["CURSOR_MODEL"]
        case .t3Code:
            priority = ["T3CODE_MODEL"]
        case .geminiCLI, .antigravity:
            priority = ["GEMINI_MODEL"]
        case .aider:
            priority = ["AIDER_MODEL"]
        case .openCode:
            priority = ["OPENCODE_MODEL"]
        case .ollama:
            priority = ["OLLAMA_MODEL"]
        case .goose:
            priority = ["GOOSE_MODEL"]
        case .amp:
            priority = ["AMP_MODEL"]
        default:
            priority = ["LLM_MODEL", "DEFAULT_MODEL"]
        }

        for key in priority {
            if let val = envVars[key], !val.isEmpty {
                return (key, cleanModelName(val))
            }
        }
        // Fallback to any whitelisted model key present (ignoring provider-only keys)
        for (key, val) in envVars.sorted(by: { $0.key < $1.key })
        where !val.isEmpty && !key.hasSuffix("_PROVIDER") {
            return (key, cleanModelName(val))
        }
        return nil
    }

    // MARK: - Local Agent Metadata (non-secret model field only)

    /// A shared app-server can have several rollouts open, even in the same project.
    /// Query only model metadata by indexed thread ID and verify the full path.
    private func codexSessionModel(pid: Int32) -> ModelAttribution? {
        let directory = "\(homeDir)/.codex"
        let paths = ProcessSampler.codexRolloutPaths(pid: pid, sessionsDirectory: "\(directory)/sessions")
        guard !paths.isEmpty else { return nil }

        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2("\(directory)/state_5.sqlite", &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            return nil
        }
        var statement: OpaquePointer?
        let query = "SELECT model FROM threads WHERE id = ? AND rollout_path = ? AND archived = 0"
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(statement) }

        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        var models = Set<String>()
        for path in paths {
            let id = String(path.dropLast(".jsonl".count).suffix(36))
            guard UUID(uuidString: id) != nil,
                  sqlite3_reset(statement) == SQLITE_OK,
                  sqlite3_bind_text(statement, 1, id, -1, transient) == SQLITE_OK,
                  sqlite3_bind_text(statement, 2, path, -1, transient) == SQLITE_OK,
                  sqlite3_step(statement) == SQLITE_ROW,
                  let value = sqlite3_column_text(statement, 0) else { return nil }
            let model = String(cString: value).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !model.isEmpty else { return nil }
            models.insert(model)
        }
        guard models.count == 1, let model = models.first else { return .unknown }
        return ModelAttribution(modelName: model, confidence: .sessionLog, sourceDetail: "Codex thread metadata")
    }

    private func resolveFromLocalFiles(
        agentKind: AgentKind,
        workingDirectory: String,
        contextEnv: [String: String]
    ) -> ModelAttribution? {
        switch agentKind {
        case .claudeCode:
            if !workingDirectory.isEmpty,
               let model = readClaudeSessionModel(forWorkingDirectory: workingDirectory) {
                return ModelAttribution(
                    modelName: model,
                    confidence: .sessionLog,
                    sourceDetail: "Claude Code session log (~/.claude/projects)"
                )
            }
            let settingsPath = "\(homeDir)/.claude/settings.json"
            if let model = readJSONStringField(at: settingsPath, key: "model") {
                return ModelAttribution(
                    modelName: Self.cleanModelName(model),
                    confidence: .config,
                    sourceDetail: "~/.claude/settings.json"
                )
            }

        case .codex:
            if !workingDirectory.isEmpty {
                let projectConfig = "\(workingDirectory)/.codex/config.toml"
                if let model = readTOMLModelField(at: projectConfig) {
                    return ModelAttribution(
                        modelName: Self.cleanModelName(model),
                        confidence: .config,
                        sourceDetail: ".codex/config.toml"
                    )
                }
            }
            let configPath = "\(homeDir)/.codex/config.toml"
            if let model = readTOMLModelField(at: configPath) {
                return ModelAttribution(
                    modelName: Self.cleanModelName(model),
                    confidence: .config,
                    sourceDetail: "~/.codex/config.toml"
                )
            }

        case .pi:
            let agentDir = contextEnv["PI_CODING_AGENT_DIR"] ?? "\(homeDir)/.pi/agent"
            let sessionRoot = contextEnv["PI_CODING_AGENT_SESSION_DIR"] ?? "\(agentDir)/sessions"
            if !workingDirectory.isEmpty,
               let model = readPiSessionModel(forWorkingDirectory: workingDirectory, sessionRoot: sessionRoot) {
                return ModelAttribution(
                    modelName: model,
                    confidence: .sessionLog,
                    sourceDetail: "Pi session log (~/.pi/agent/sessions)"
                )
            }
            if !workingDirectory.isEmpty {
                let projSettings = "\(workingDirectory)/.pi/settings.json"
                if let model = readJSONStringField(at: projSettings, key: "defaultModel") ??
                    readJSONStringField(at: projSettings, key: "model") {
                    return ModelAttribution(
                        modelName: Self.cleanModelName(model),
                        confidence: .config,
                        sourceDetail: ".pi/settings.json"
                    )
                }
            }
            let globalSettings = "\(agentDir)/settings.json"
            if let model = readJSONStringField(at: globalSettings, key: "defaultModel") ??
                readJSONStringField(at: globalSettings, key: "model") {
                return ModelAttribution(
                    modelName: Self.cleanModelName(model),
                    confidence: .config,
                    sourceDetail: globalSettings.replacingOccurrences(of: homeDir, with: "~")
                )
            }

        case .hermes:
            let hermesHome = contextEnv["HERMES_HOME"] ?? "\(homeDir)/.hermes"
            let configPath = "\(hermesHome)/config.yaml"
            if let model = readYAMLModelField(at: configPath) {
                return ModelAttribution(
                    modelName: Self.cleanModelName(model),
                    confidence: .config,
                    sourceDetail: configPath.replacingOccurrences(of: homeDir, with: "~")
                )
            }

        case .cursor:
            var candidates: [String] = []
            if !workingDirectory.isEmpty {
                candidates.append("\(workingDirectory)/.cursor/cli-config.json")
                candidates.append("\(workingDirectory)/.cursor/cli.json")
            }
            candidates.append("\(homeDir)/.cursor/cli-config.json")
            candidates.append("\(homeDir)/.cursor/cli.json")
            for path in candidates {
                if let model = readJSONStringField(at: path, key: "model") ??
                    readJSONStringField(at: path, key: "defaultModel") ??
                    readNestedJSONStringField(at: path, path: ["model", "modelId"]) {
                    return ModelAttribution(
                        modelName: Self.cleanModelName(model),
                        confidence: .config,
                        sourceDetail: path.replacingOccurrences(of: homeDir, with: "~")
                    )
                }
            }

        case .t3Code:
            let t3Home = contextEnv["T3CODE_HOME"] ?? contextEnv["T3_CODE_HOME"] ?? "\(homeDir)/.t3"
            let candidates = [
                "\(t3Home)/userdata/settings.json",
                "\(t3Home)/settings.json"
            ]
            for path in candidates {
                if let model = readJSONStringField(at: path, key: "defaultModel") ??
                    readJSONStringField(at: path, key: "model") {
                    return ModelAttribution(
                        modelName: Self.cleanModelName(model),
                        confidence: .config,
                        sourceDetail: path.replacingOccurrences(of: homeDir, with: "~")
                    )
                }
            }

        case .geminiCLI:
            let settingsPath = "\(homeDir)/.gemini/settings.json"
            if let model = readJSONStringField(at: settingsPath, key: "model") ??
                readNestedJSONStringField(at: settingsPath, path: ["model", "name"]) {
                return ModelAttribution(
                    modelName: Self.cleanModelName(model),
                    confidence: .config,
                    sourceDetail: "~/.gemini/settings.json"
                )
            }

        case .openCode:
            let candidates = [
                "\(homeDir)/.config/opencode/opencode.json",
                "\(homeDir)/.config/opencode/config.json"
            ]
            for path in candidates {
                if let model = readJSONStringField(at: path, key: "model") {
                    return ModelAttribution(
                        modelName: Self.cleanModelName(model),
                        confidence: .config,
                        sourceDetail: path.replacingOccurrences(of: homeDir, with: "~")
                    )
                }
            }

        default:
            break
        }
        return nil
    }

    private func readClaudeSessionModel(forWorkingDirectory cwd: String) -> String? {
        let encodedDirect = cwd.replacingOccurrences(of: "/", with: "-")
        let encodedSanitized = encodedDirect
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "_", with: "-")
        let candidates = encodedDirect == encodedSanitized
            ? ["\(homeDir)/.claude/projects/\(encodedDirect)"]
            : ["\(homeDir)/.claude/projects/\(encodedDirect)", "\(homeDir)/.claude/projects/\(encodedSanitized)"]

        for dir in candidates {
            if let model = readLatestJSONLModel(inDirectory: dir, cachePrefix: "claude_jsonl") {
                return model
            }
        }
        return nil
    }

    private func readPiSessionModel(forWorkingDirectory cwd: String, sessionRoot: String) -> String? {
        let trimmed = cwd.hasPrefix("/") ? String(cwd.dropFirst()) : cwd
        let encoded = trimmed.replacingOccurrences(of: "/", with: "-")
        let candidates = [
            "\(sessionRoot)/--\(encoded)--",
            "\(sessionRoot)/-\(encoded)",
            "\(sessionRoot)/\(encoded)"
        ]
        for dir in candidates {
            if let model = readLatestJSONLModel(inDirectory: dir, cachePrefix: "pi_jsonl") {
                return model
            }
        }
        return nil
    }

    private func readLatestJSONLModel(inDirectory dir: String, cachePrefix: String) -> String? {
        guard let contents = try? fileManager.contentsOfDirectory(
            at: URL(fileURLWithPath: dir),
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        let latestJSONL = contents
            .filter { $0.pathExtension == "jsonl" }
            .compactMap { url -> (URL, Date)? in
                let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
                guard let mtime = values?.contentModificationDate else { return nil }
                return (url, mtime)
            }
            .max { $0.1 < $1.1 }

        guard let (url, mtime) = latestJSONL else { return nil }
        let cacheKey = "\(cachePrefix):\(url.path)"
        if let cached = fileCache[cacheKey], cached.mtime == mtime {
            return cached.value
        }

        let parsed = Self.extractLastModelFromJSONLTail(url: url, maxTailBytes: 128 * 1024)
        setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: parsed))
        return parsed
    }

    /// Reads only the tail of a JSONL session file and extracts the latest `"model"` / `"modelId"` string field.
    public static func extractLastModelFromJSONLTail(url: URL, maxTailBytes: UInt64 = 128 * 1024) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        let fileSize = (try? handle.seekToEnd()) ?? 0
        guard fileSize > 0 else { return nil }
        let offset = fileSize > maxTailBytes ? fileSize - maxTailBytes : 0
        try? handle.seek(toOffset: offset)
        guard let data = try? handle.readToEnd(), !data.isEmpty,
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }

        return extractLastModelFromJSONLText(text)
    }

    public static func extractLastModelFromJSONLText(_ text: String) -> String? {
        let lines = text.split(separator: "\n").reversed()
        for line in lines {
            guard line.contains("\"model") else { continue }
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                continue
            }
            if let direct = (obj["model"] as? String) ?? (obj["modelId"] as? String),
               !direct.isEmpty, !direct.hasPrefix("<") {
                return cleanModelName(direct)
            }
            if let message = obj["message"] as? [String: Any],
               let nested = (message["model"] as? String) ?? (message["modelId"] as? String),
               !nested.isEmpty, !nested.hasPrefix("<") {
                return cleanModelName(nested)
            }
        }
        return nil
    }

    private func readJSONStringField(at path: String, key: String) -> String? {
        guard let attrs = try? fileManager.attributesOfItem(atPath: path),
              let mtime = attrs[.modificationDate] as? Date else {
            return nil
        }
        let cacheKey = "json:\(path):\(key)"
        if let cached = fileCache[cacheKey], cached.mtime == mtime {
            return cached.value
        }

        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: nil))
            return nil
        }
        let val = obj[key] as? String
        setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: val))
        return val
    }

    private func readNestedJSONStringField(at path: String, path keys: [String]) -> String? {
        guard let attrs = try? fileManager.attributesOfItem(atPath: path),
              let mtime = attrs[.modificationDate] as? Date else {
            return nil
        }
        let cacheKey = "json:\(path):\(keys.joined(separator: "."))"
        if let cached = fileCache[cacheKey], cached.mtime == mtime {
            return cached.value
        }

        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              var current = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: nil))
            return nil
        }

        for (index, key) in keys.enumerated() {
            if index == keys.count - 1 {
                let val = current[key] as? String
                setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: val))
                return val
            } else if let next = current[key] as? [String: Any] {
                current = next
            } else {
                setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: nil))
                return nil
            }
        }
        return nil
    }

    private func readTOMLModelField(at path: String) -> String? {
        guard let attrs = try? fileManager.attributesOfItem(atPath: path),
              let mtime = attrs[.modificationDate] as? Date else {
            return nil
        }
        let cacheKey = "toml:\(path)"
        if let cached = fileCache[cacheKey], cached.mtime == mtime {
            return cached.value
        }

        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
            setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: nil))
            return nil
        }
        let value = Self.parseTOMLTopLevelString(text, key: "model")
        setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: value))
        return value
    }

    public static func parseTOMLTopLevelString(_ text: String, key: String) -> String? {
        for rawLine in text.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") { break } // Stop at first section header
            if line.hasPrefix("#") || line.isEmpty { continue }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let lhs = line[..<eq].trimmingCharacters(in: .whitespaces)
            guard lhs == key else { continue }
            var rhs = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            if let comment = rhs.firstIndex(of: "#") {
                rhs = rhs[..<comment].trimmingCharacters(in: .whitespaces)
            }
            if (rhs.hasPrefix("\"") && rhs.hasSuffix("\"")) || (rhs.hasPrefix("'") && rhs.hasSuffix("'")) {
                rhs = String(rhs.dropFirst().dropLast())
            }
            if !rhs.isEmpty { return rhs }
        }
        return nil
    }

    private func readYAMLModelField(at path: String) -> String? {
        guard let attrs = try? fileManager.attributesOfItem(atPath: path),
              let mtime = attrs[.modificationDate] as? Date else {
            return nil
        }
        let cacheKey = "yaml:\(path)"
        if let cached = fileCache[cacheKey], cached.mtime == mtime {
            return cached.value
        }

        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
            setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: nil))
            return nil
        }
        let value = Self.parseYAMLModelField(text)
        setFileCache(cacheKey, entry: FileCacheEntry(mtime: mtime, value: value))
        return value
    }

    /// Parses Hermes `config.yaml` model configuration:
    /// supports both nested `model:\n  default: ...` and scalar `model: ...`.
    public static func parseYAMLModelField(_ text: String) -> String? {
        var inModelBlock = false
        var modelBlockIndent = 0

        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let lineStr = String(rawLine)
            let trimmed = lineStr.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

            let indent = lineStr.prefix(while: { $0 == " " || $0 == "\t" }).count

            if inModelBlock {
                if indent <= modelBlockIndent {
                    inModelBlock = false
                } else if let colon = trimmed.firstIndex(of: ":") {
                    let k = trimmed[..<colon].trimmingCharacters(in: .whitespaces)
                    if k == "default" || k == "name" || k == "id" {
                        let val = cleanYAMLValue(String(trimmed[trimmed.index(after: colon)...]))
                        if !val.isEmpty { return val }
                    }
                    continue
                }
            }

            if indent == 0, let colon = trimmed.firstIndex(of: ":") {
                let k = trimmed[..<colon].trimmingCharacters(in: .whitespaces)
                if k == "model" {
                    let rest = cleanYAMLValue(String(trimmed[trimmed.index(after: colon)...]))
                    if !rest.isEmpty {
                        return rest
                    }
                    inModelBlock = true
                    modelBlockIndent = indent
                }
            }
        }
        return nil
    }

    private static func cleanYAMLValue(_ raw: String) -> String {
        var val = raw.trimmingCharacters(in: .whitespaces)
        if let comment = val.firstIndex(of: "#") {
            val = val[..<comment].trimmingCharacters(in: .whitespaces)
        }
        if (val.hasPrefix("\"") && val.hasSuffix("\"")) || (val.hasPrefix("'") && val.hasSuffix("'")) {
            val = String(val.dropFirst().dropLast())
        }
        return val.trimmingCharacters(in: .whitespaces)
    }

    public static func cleanModelName(_ raw: String) -> String {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.contains("/"), name.lowercased().hasSuffix(".gguf") {
            name = (name as NSString).lastPathComponent
        }
        if name.lowercased().hasSuffix(".gguf") {
            name = String(name.dropLast(5))
        }
        return name
    }
}
