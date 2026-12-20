import AppKit
import SwiftUI
import WhatsUpCore

/// Main-actor cache resolving crisp native macOS `.app` bundle icons without repeated disk lookups.
@MainActor
final class AppIconCache {
    static let shared = AppIconCache()

    private var byBundlePath: [String: NSImage] = [:]
    private var byAgentKind: [AgentKind: NSImage?] = [:]
    private var byAppName: [String: NSImage?] = [:]

    private init() {}

    func icon(forExecutablePath path: String) -> NSImage? {
        guard let bundlePath = appBundlePath(from: path) else { return nil }
        if let cached = byBundlePath[bundlePath] {
            return cached
        }
        guard FileManager.default.isReadableFile(atPath: "\(bundlePath)/Contents/Info.plist") else { return nil }
        let image = NSWorkspace.shared.icon(forFile: bundlePath)
        image.size = NSSize(width: 64, height: 64)
        byBundlePath[bundlePath] = image
        return image
    }

    func icon(forAgentKind kind: AgentKind) -> NSImage? {
        if let cached = byAgentKind[kind] {
            return cached
        }
        let candidates: [String]
        switch kind {
        case .herdr: candidates = ["Herdr", "Herdr Core"]
        case .antigravity: candidates = ["Antigravity"]
        case .cursor: candidates = ["Cursor"]
        case .t3Code: candidates = ["T3 Code", "T3Code"]
        case .windsurf: candidates = ["Windsurf"]
        case .codex: candidates = ["Codex"]
        case .ollama: candidates = ["Ollama"]
        case .lmStudio: candidates = ["LM Studio"]
        case .claudeCode: candidates = ["Claude"]
        default: candidates = []
        }
        for name in candidates {
            if let img = icon(forAppName: name) {
                byAgentKind[kind] = img
                return img
            }
        }
        byAgentKind[kind] = nil
        return nil
    }

    func icon(forAppName name: String) -> NSImage? {
        let key = name.lowercased()
        if let cached = byAppName[key] {
            return cached
        }
        let home = NSHomeDirectory()
        let searchPaths = [
            "/Applications/\(name).app",
            "\(home)/Applications/\(name).app",
            "/System/Applications/\(name).app",
            "/System/Applications/Utilities/\(name).app"
        ]
        for path in searchPaths where FileManager.default.isReadableFile(atPath: "\(path)/Contents/Info.plist") {
            let img = NSWorkspace.shared.icon(forFile: path)
            img.size = NSSize(width: 64, height: 64)
            byAppName[key] = img
            return img
        }
        // Fallback: check running applications
        if let running = NSWorkspace.shared.runningApplications.first(where: {
            $0.localizedName?.lowercased() == key
        }), let img = running.icon {
            byAppName[key] = img
            return img
        }
        byAppName[key] = nil
        return nil
    }

    private func appBundlePath(from executablePath: String) -> String? {
        guard let range = executablePath.range(of: ".app/") else {
            return executablePath.hasSuffix(".app") ? executablePath : nil
        }
        return String(executablePath[..<range.upperBound].dropLast())
    }
}

// MARK: - Unified Entity Icon (Native .app Icon -> Agent Emblem -> Category Glyph)

struct EntityIconView: View {
    @Environment(\.isRowSelected) private var isRowSelected
    let process: MonitoredProcess?
    let agentKind: AgentKind?
    let category: ProcessCategory?
    let bucketKind: HarnessServiceBucketKind?
    let hostAppName: String?
    let customSymbol: String?
    let customTint: Color?
    var size: CGFloat = 20

    init(process: MonitoredProcess, size: CGFloat = 20) {
        self.process = process
        self.agentKind = process.agentKind
        self.category = process.category
        self.bucketKind = nil
        self.hostAppName = process.hostAppName
        self.customSymbol = nil
        self.customTint = nil
        self.size = size
    }

    init(agentKind: AgentKind, size: CGFloat = 20) {
        self.process = nil
        self.agentKind = agentKind
        self.category = agentKind.isWorkspaceHarness ? .harness : (agentKind.isLocalInference ? .localLLM : .agent)
        self.bucketKind = nil
        self.hostAppName = nil
        self.customSymbol = nil
        self.customTint = nil
        self.size = size
    }

    init(hostAppName: String, size: CGFloat = 18) {
        self.process = nil
        self.agentKind = nil
        self.category = nil
        self.bucketKind = nil
        self.hostAppName = hostAppName
        self.customSymbol = nil
        self.customTint = nil
        self.size = size
    }

    init(category: ProcessCategory, size: CGFloat = 18) {
        self.process = nil
        self.agentKind = nil
        self.category = category
        self.bucketKind = nil
        self.hostAppName = nil
        self.customSymbol = nil
        self.customTint = nil
        self.size = size
    }

    init(bucketKind: HarnessServiceBucketKind, size: CGFloat = 18) {
        self.process = nil
        self.agentKind = nil
        self.category = bucketKind.processCategory
        self.bucketKind = bucketKind
        self.hostAppName = nil
        self.customSymbol = nil
        self.customTint = nil
        self.size = size
    }

    init(symbol: String, tint: Color, size: CGFloat = 20) {
        self.process = nil
        self.agentKind = nil
        self.category = nil
        self.bucketKind = nil
        self.hostAppName = nil
        self.customSymbol = symbol
        self.customTint = tint
        self.size = size
    }

    var body: some View {
        if let native = resolvedNativeIcon {
            Image(nsImage: native)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
        } else if let customSymbol {
            let tint = customTint ?? Palette.cpu
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(isRowSelected ? Color.white.opacity(0.18) : tint.opacity(0.14))
                Image(systemName: customSymbol)
                    .font(.system(size: size * 0.50, weight: .medium))
                    .foregroundStyle(isRowSelected ? Color.white : tint)
            }
            .frame(width: size, height: size)
        } else if let bucketKind {
            let tint = bucketKind.semanticTint
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(isRowSelected ? Color.white.opacity(0.18) : tint.opacity(bucketKind == .otherServices ? 0.10 : 0.14))
                Image(systemName: bucketKind.symbolName)
                    .font(.system(size: size * 0.50, weight: .medium))
                    .foregroundStyle(isRowSelected ? Color.white : (bucketKind == .otherServices ? Color.primary.opacity(0.68) : tint))
            }
            .frame(width: size, height: size)
        } else if let kind = agentKind, shouldShowAgentEmblem {
            let tint = Color(hex: kind.accentHex)
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(isRowSelected ? Color.white.opacity(0.18) : tint.opacity(0.15))
                Image(systemName: kind.symbolName)
                    .font(.system(size: size * 0.50, weight: .semibold))
                    .foregroundStyle(isRowSelected ? Color.white : tint)
            }
            .frame(width: size, height: size)
        } else {
            let cat = category ?? .runtime
            let tint: Color = cat.semanticTint
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(isRowSelected ? Color.white.opacity(0.18) : tint.opacity(cat == .runtime ? 0.10 : 0.14))
                Image(systemName: cat.symbolName)
                    .font(.system(size: size * 0.48, weight: .medium))
                    .foregroundStyle(isRowSelected ? Color.white : (cat == .runtime ? Color.primary.opacity(0.68) : tint))
            }
            .frame(width: size, height: size)
        }
    }

    private var shouldShowAgentEmblem: Bool {
        guard let proc = process else { return true }
        return proc.role == .agentCore
    }

    private var resolvedNativeIcon: NSImage? {
        let cache = AppIconCache.shared
        if let proc = process {
            // Only use native .app icon for the agent/harness core itself (not spawned node/cargo children)
            if proc.role == .agentCore {
                if let direct = cache.icon(forExecutablePath: proc.executablePath) {
                    return direct
                }
                if let kind = proc.agentKind, kind.isWorkspaceHarness || kind.isLocalInference {
                    if let byKind = cache.icon(forAgentKind: kind) {
                        return byKind
                    }
                }
            }
            return nil
        }
        if let kind = agentKind {
            return cache.icon(forAgentKind: kind)
        }
        if let host = hostAppName {
            return cache.icon(forAppName: host)
        }
        return nil
    }
}

// MARK: - Subtle Borderless Monochrome Tags (Zero Outlined Pill Slop)

struct CategoryPill: View {
    @Environment(\.isRowSelected) private var isRowSelected
    let text: String
    var tint: Color = .secondary
    var compact: Bool = true
    var isAlert: Bool = false

    var body: some View {
        let fg: Color = isRowSelected ? Color.white.opacity(0.95) : (isAlert ? Palette.orphan : .secondary)
        let bg: Color = isRowSelected ? Color.white.opacity(0.20) : (isAlert ? Palette.orphan.opacity(0.12) : Color.primary.opacity(0.075))
        Text(text)
            .font(.system(size: compact ? 9.5 : 10.5, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, compact ? 6 : 7.5)
            .padding(.vertical, compact ? 1.5 : 2.5)
            .background(bg, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .fixedSize()
    }
}

extension ProcessCategory {
    /// Tasteful, readable icon tints tuned for both Dark and Light modes.
    var semanticTint: Color {
        switch self {
        case .harness: Palette.cpu
        case .agent: Color(hex: "#7C8CFF")
        case .localLLM: Color(hex: "#A78BFA")
        case .devServer: Palette.memory
        case .buildAndTest: Color(hex: "#F59E0B")
        case .mcpTool: Color(hex: "#38B2AC")
        case .runtime: Color.secondary
        case .orphan: Palette.orphan
        }
    }
}

extension HarnessServiceBucketKind {
    /// Readable, balanced icon palette (never unreadable dark indigo on dark surfaces).
    var semanticTint: Color {
        switch self {
        case .coreRuntime: Palette.cpu
        case .mcpAndLanguage: Color(hex: "#38B2AC")
        case .devServers: Palette.memory
        case .buildAndTest: Color(hex: "#F59E0B")
        case .uiAndHelpers: Color(hex: "#818CF8")
        case .orphaned: Palette.orphan
        case .otherServices: Color.secondary
        }
    }
}
