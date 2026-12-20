import AppKit
import SwiftUI
import WhatsUpCore

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (120, 128, 140)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: 1
        )
    }
}

/// Consistent semantic palette: Blue = CPU, Green = RAM, Red = Orphan/Destructive.
/// Pie charts use harmonious distinct system colors.
public enum Palette {
    public static let cpu = Color(nsColor: .systemBlue)
    public static let memory = Color(nsColor: .systemGreen)
    public static let orphan = Color(nsColor: .systemRed)
    public static let warning = Color(nsColor: .systemOrange)
    public static let frozen = Color(nsColor: .systemIndigo)
    public static let system = Color.secondary.opacity(0.32)
    public static let idle = Color.primary.opacity(0.08)

    /// Finder-style solid selection blue that keeps white text legible in both Dark and Light modes.
    public static var selectionBlue: Color {
        Color(nsColor: .selectedContentBackgroundColor)
    }

    /// Whisper-quiet Finder-style alternating row stripe tint.
    public static func rowStripe(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.028) : Color.black.opacity(0.026)
    }

    public static func groupRowTint(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.042) : Color.black.opacity(0.036)
    }

    public static let chart: [Color] = [
        Color(nsColor: .systemBlue),
        Color(nsColor: .systemIndigo),
        Color(nsColor: .systemTeal),
        Color(nsColor: .systemOrange),
        Color(nsColor: .systemPurple),
        Color(nsColor: .systemCyan)
    ]

    public static func chartColor(at index: Int) -> Color {
        chart[abs(index) % chart.count]
    }
}

public enum Motion {
    @MainActor static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    public static let snappy = Animation.snappy(duration: 0.22)
    public static let smooth = Animation.smooth(duration: 0.30)
    public static let morph = Animation.spring(duration: 0.38, bounce: 0.14)

    @MainActor public static func resolved(_ animation: Animation) -> Animation? {
        reduceMotion ? nil : animation
    }
}

// MARK: - Liquid Glass Environment & Helpers (following native macOS 26 pattern)

extension EnvironmentValues {
    @Entry var glassNamespace: Namespace.ID?
    @Entry var isRowSelected: Bool = false
}

struct NativeWindowGlass: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .underWindowBackground

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}

/// Calmer frosted window backing that preserves native feel while eliminating
/// bright desktop or editor bleed-through behind dense tables.
struct CalmWindowBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            NativeWindowGlass(material: .windowBackground)
            Color(nsColor: .windowBackgroundColor)
                .opacity(colorScheme == .dark ? 0.64 : 0.74)
        }
        .ignoresSafeArea()
    }
}

private struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat
    var padding: CGFloat
    var id: String?
    @Environment(\.glassNamespace) private var namespace

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let card = content
            .padding(padding)
            .glassEffect(.regular, in: shape)
        if let id, let namespace {
            card
                .glassEffectID(id, in: namespace)
                .glassEffectTransition(.matchedGeometry)
        } else {
            card.glassEffectTransition(.materialize)
        }
    }
}

private struct LiquidGlassCapsuleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .glassEffect(.regular, in: Capsule())
    }
}

private struct HoverLiftModifier: ViewModifier {
    let scale: CGFloat
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering && isEnabled && !reduceMotion ? scale : 1)
            .animation(.snappy(duration: 0.18), value: hovering)
            .onHover { hovering = $0 }
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 14, padding: CGFloat = 14, id: String? = nil) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, padding: padding, id: id))
    }

    func glassCapsule() -> some View {
        modifier(LiquidGlassCapsuleModifier())
    }

    func hoverLift(_ scale: CGFloat = 1.06) -> some View {
        modifier(HoverLiftModifier(scale: scale))
    }
}

// MARK: - Process Display Helpers

extension MonitoredProcess {
    var cleanProjectLabel: String? {
        let p = projectName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty, p != "/", p != "." else { return nil }
        return p
    }

    var attributionText: String {
        if role == .orphaned {
            let origin = agentKind?.shortName ?? "Unknown AI"
            return "Orphaned · \(origin)"
        }
        guard let kind = agentKind, kind != .unknownAI else {
            return "Unknown AI"
        }
        if let model, model.confidence != .unknown {
            return "\(kind.shortName) · \(model.displayName)"
        }
        return kind.shortName
    }
}

// MARK: - Compact Open-Arc Gauge (CPU = Blue, RAM = Green)

struct MiniGauge: View {
    let ratio: Double
    let tint: Color
    let valueText: String
    var width: CGFloat = 46
    var arcSize: CGFloat = 46
    var lineWidth: CGFloat = 3.0

    private let sweepFraction: Double = 1.0 / 3.0 // 120° top arch
    private let startDegrees: Double = 210.0      // 210° (left) → 270° (top) → 330° (right)

    var body: some View {
        let clamped = min(1, max(0, ratio))
        let visibleRatio = clamped > 0.0005 ? max(0.04, clamped) : 0

        ZStack(alignment: .top) {
            ZStack {
                Circle()
                    .trim(from: 0, to: sweepFraction)
                    .stroke(
                        tint.opacity(0.24),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(startDegrees))

                if visibleRatio > 0 {
                    Circle()
                        .trim(from: 0, to: sweepFraction * visibleRatio)
                        .stroke(
                            tint,
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(startDegrees))
                }
            }
            .frame(width: arcSize, height: arcSize)
            .padding(.top, 2)

            Text(valueText)
                .font(.system(size: 9.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 17)
        }
        .frame(width: width, height: 32, alignment: .top)
        .transaction { $0.animation = nil }
    }
}

// MARK: - Minimal Bars

struct MeterBar: View {
    let ratio: Double
    var peakRatio: Double? = nil
    let tint: Color
    var trackTint: Color? = nil
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            let clamped = min(1, max(0, ratio))
            let clampedPeak = peakRatio.map { min(1, max(0, $0)) }
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackTint ?? tint.opacity(0.16))
                if clamped > 0.005 {
                    Capsule()
                        .fill(tint)
                        .frame(width: max(height, geo.size.width * clamped))
                }
                if let p = clampedPeak, p > clamped + 0.06, p > 0.08 {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(tint.opacity(0.55))
                        .frame(width: 1.5, height: height + 1.5)
                        .offset(x: max(0, min(geo.size.width - 1.5, geo.size.width * p - 0.75)))
                }
            }
        }
        .frame(height: height)
        .transaction { $0.animation = nil }
    }
}

struct SplitBar: View {
    let selfRatio: Double
    let spawnedRatio: Double
    var tint: Color = Palette.memory
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            let s = min(1, max(0, selfRatio))
            let sp = min(1 - s, max(0, spawnedRatio))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(tint.opacity(0.14))
                HStack(spacing: 1.5) {
                    if s > 0.004 {
                        Rectangle()
                            .fill(tint)
                            .frame(width: max(3, geo.size.width * s))
                    }
                    if sp > 0.004 {
                        Rectangle()
                            .fill(tint.opacity(0.45))
                            .frame(width: max(3, geo.size.width * sp))
                    }
                }
                .clipShape(Capsule())
            }
        }
        .frame(height: height)
        .transaction { $0.animation = nil }
    }
}

/// Non-observable scroll-phase gate so rows never trigger hover churn or re-layout while scrolling.
@MainActor
final class ScrollHoverGate {
    private(set) var isScrolling: Bool = false
    private var clearActiveHover: (() -> Void)?

    func setScrolling(_ scrolling: Bool) {
        guard isScrolling != scrolling else { return }
        isScrolling = scrolling
        if scrolling {
            clearActiveHover?()
            clearActiveHover = nil
        }
    }

    func registerActiveHover(clear: @escaping () -> Void) {
        clearActiveHover = clear
    }

    func clearIfCurrent() {
        clearActiveHover = nil
    }
}
