import AppKit
import Charts
import SwiftUI
import WhatsUpCore

// MARK: - Shared Column Metrics & Fixed Row Heights (keeps pinned + scrolled halves pixel-locked)

enum WorkspaceLayout {
    static let pinnedProcessWidth: CGFloat = 276
    static let agentWidth: CGFloat = 136
    static let cpuWidth: CGFloat = 112
    static let ramWidth: CGFloat = 108
    static let harnessWidth: CGFloat = 106
    static let modelWidth: CGFloat = 148
    static let portWidth: CGFloat = 88
    static let projectWidth: CGFloat = 128
    static let uptimeWidth: CGFloat = 68
    static let diskIOWidth: CGFloat = 84
    static let pidWidth: CGFloat = 62
    static let threadsWidth: CGFloat = 64
    static let statusWidth: CGFloat = 88

    static let columnSpacing: CGFloat = 12
    static let rowHorizontalPadding: CGFloat = 18
    static let trailingTablePadding: CGFloat = 16
    static let selectionInset: CGFloat = 8
    static let selectionCornerRadius: CGFloat = 8

    static let idleFoldHeight: CGFloat = 34
}

// MARK: - Interactive Scrubbable CPU Timeline

struct CPUSparklineView: View {
    let history: [HistoryPoint]
    var height: CGFloat = 62
    var showsLegend: Bool = true
    var interactive: Bool = true
    var compactLegend: Bool = false
    var windowLabel: String = "Last 1m"

    @State private var hoveredIndex: Int?

    private var maxY: Double {
        let peak = history.map { max($0.systemCPUPercent, $0.aiTotalCPUPercent) }.max() ?? 0
        return max(20, min(100, peak * 1.18))
    }

    var body: some View {
        let points = Array(history.enumerated())
        let activePoint: (Int, HistoryPoint)? = {
            guard let idx = hoveredIndex, idx >= 0, idx < points.count else { return nil }
            return points[idx]
        }()

        VStack(alignment: .leading, spacing: 5) {
            ZStack {
                if points.count >= 2 {
                    Chart {
                        ForEach(points, id: \.offset) { idx, pt in
                            AreaMark(
                                x: .value("Sample", idx),
                                yStart: .value("Base", 0),
                                yEnd: .value("Mac CPU", pt.systemCPUPercent)
                            )
                            .foregroundStyle(Color.secondary.opacity(0.09))
                            .interpolationMethod(.monotone)
                        }

                        ForEach(points, id: \.offset) { idx, pt in
                            LineMark(
                                x: .value("Sample", idx),
                                y: .value("Mac CPU", pt.systemCPUPercent),
                                series: .value("Series", "Mac")
                            )
                            .foregroundStyle(Color.secondary.opacity(0.38))
                            .lineStyle(StrokeStyle(lineWidth: 1.0))
                            .interpolationMethod(.monotone)
                        }

                        ForEach(points, id: \.offset) { idx, pt in
                            AreaMark(
                                x: .value("Sample", idx),
                                yStart: .value("Base", 0),
                                yEnd: .value("AI CPU", pt.aiTotalCPUPercent)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Palette.cpu.opacity(0.30), Palette.cpu.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.monotone)
                        }

                        ForEach(points, id: \.offset) { idx, pt in
                            LineMark(
                                x: .value("Sample", idx),
                                y: .value("AI CPU", pt.aiTotalCPUPercent),
                                series: .value("Series", "AI")
                            )
                            .foregroundStyle(Palette.cpu)
                            .lineStyle(StrokeStyle(lineWidth: 1.6))
                            .interpolationMethod(.monotone)
                        }

                        if let (hIdx, hPt) = activePoint {
                            RuleMark(x: .value("Selected", hIdx))
                                .foregroundStyle(Color.primary.opacity(0.28))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [2.5, 2.5]))
                            PointMark(x: .value("Selected", hIdx), y: .value("AI", hPt.aiTotalCPUPercent))
                                .foregroundStyle(Palette.cpu)
                                .symbolSize(26)
                        }
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: [0, maxY * 0.5, maxY]) { _ in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                .foregroundStyle(Color.primary.opacity(0.06))
                        }
                    }
                    .chartLegend(.hidden)
                    .chartXScale(domain: 0...max(1, points.count - 1))
                    .chartYScale(domain: 0...maxY)
                    .chartOverlay { proxy in
                        if interactive {
                            GeometryReader { geo in
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onContinuousHover { phase in
                                        switch phase {
                                        case .active(let loc):
                                            if let xVal: Int = proxy.value(atX: loc.x) {
                                                hoveredIndex = min(points.count - 1, max(0, xVal))
                                            }
                                        case .ended:
                                            hoveredIndex = nil
                                        }
                                    }
                            }
                        }
                    }
                    .clipped()
                } else {
                    Rectangle()
                        .fill(Color.primary.opacity(0.08))
                        .frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)

            if showsLegend {
                HStack(spacing: 4) {
                    if let (_, pt) = activePoint {
                        let ago = max(0, Int(Date().timeIntervalSince(pt.timestamp)))
                        let agoLabel = ago < 2 ? "Now" : (ago < 60 ? "\(ago)s" : "\(ago / 60)m")
                        Text(compactLegend ? agoLabel : (ago < 2 ? "Now" : "\(agoLabel) ago"))
                            .font(.system(size: 9.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Text(compactLegend ? "· \(MetricFormat.cpu(pt.aiTotalCPUPercent))" : "· AI \(MetricFormat.cpu(pt.aiTotalCPUPercent))")
                            .font(.system(size: 9.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.cpu)
                            .lineLimit(1)
                        if !compactLegend, let culprit = pt.topCulpritName {
                            Text("· \(culprit)")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        Spacer(minLength: 0)
                    } else {
                        Text(windowLabel)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        HStack(spacing: 6) {
                            Text("AI")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(Palette.cpu.opacity(0.88))
                            Text("Mac")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .frame(height: 13)
            }
        }
    }
}

// MARK: - Interactive Scrubbable RAM Timeline

struct RAMSparklineView: View {
    let history: [HistoryPoint]
    let totalMemoryBytes: UInt64
    var height: CGFloat = 52
    var showsLegend: Bool = true
    var interactive: Bool = true
    var compactLegend: Bool = false
    var windowLabel: String = "Last 1m"

    @State private var hoveredIndex: Int?

    private var maxYGB: Double {
        max(1.0, Double(totalMemoryBytes) / 1_073_741_824.0)
    }

    var body: some View {
        let points = Array(history.enumerated())
        let activePoint: (Int, HistoryPoint)? = {
            guard let idx = hoveredIndex, idx >= 0, idx < points.count else { return nil }
            return points[idx]
        }()

        VStack(alignment: .leading, spacing: 5) {
            ZStack {
                if points.count >= 2 {
                    Chart {
                        ForEach(points, id: \.offset) { idx, pt in
                            AreaMark(
                                x: .value("Sample", idx),
                                yStart: .value("Base", 0),
                                yEnd: .value("Mac RAM", Double(pt.systemUsedMemoryBytes) / 1_073_741_824.0)
                            )
                            .foregroundStyle(Color.secondary.opacity(0.09))
                            .interpolationMethod(.monotone)
                        }

                        ForEach(points, id: \.offset) { idx, pt in
                            LineMark(
                                x: .value("Sample", idx),
                                y: .value("Mac RAM", Double(pt.systemUsedMemoryBytes) / 1_073_741_824.0),
                                series: .value("Series", "Mac")
                            )
                            .foregroundStyle(Color.secondary.opacity(0.38))
                            .lineStyle(StrokeStyle(lineWidth: 1.0))
                            .interpolationMethod(.monotone)
                        }

                        ForEach(points, id: \.offset) { idx, pt in
                            AreaMark(
                                x: .value("Sample", idx),
                                yStart: .value("Base", 0),
                                yEnd: .value("AI RAM", Double(pt.aiTotalMemoryBytes) / 1_073_741_824.0)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Palette.memory.opacity(0.30), Palette.memory.opacity(0.03)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.monotone)
                        }

                        ForEach(points, id: \.offset) { idx, pt in
                            LineMark(
                                x: .value("Sample", idx),
                                y: .value("AI RAM", Double(pt.aiTotalMemoryBytes) / 1_073_741_824.0),
                                series: .value("Series", "AI")
                            )
                            .foregroundStyle(Palette.memory)
                            .lineStyle(StrokeStyle(lineWidth: 1.6))
                            .interpolationMethod(.monotone)
                        }

                        if let (hIdx, hPt) = activePoint {
                            RuleMark(x: .value("Selected", hIdx))
                                .foregroundStyle(Color.primary.opacity(0.28))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [2.5, 2.5]))
                            PointMark(x: .value("Selected", hIdx), y: .value("AI", Double(hPt.aiTotalMemoryBytes) / 1_073_741_824.0))
                                .foregroundStyle(Palette.memory)
                                .symbolSize(26)
                        }
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .trailing, values: [0, maxYGB * 0.5, maxYGB]) { _ in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                                .foregroundStyle(Color.primary.opacity(0.06))
                        }
                    }
                    .chartLegend(.hidden)
                    .chartXScale(domain: 0...max(1, points.count - 1))
                    .chartYScale(domain: 0...maxYGB)
                    .chartOverlay { proxy in
                        if interactive {
                            GeometryReader { geo in
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onContinuousHover { phase in
                                        switch phase {
                                        case .active(let loc):
                                            if let xVal: Int = proxy.value(atX: loc.x) {
                                                hoveredIndex = min(points.count - 1, max(0, xVal))
                                            }
                                        case .ended:
                                            hoveredIndex = nil
                                        }
                                    }
                            }
                        }
                    }
                    .clipped()
                } else {
                    Rectangle()
                        .fill(Color.primary.opacity(0.08))
                        .frame(height: 1)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)

            if showsLegend {
                HStack(spacing: 4) {
                    if let (_, pt) = activePoint {
                        let ago = max(0, Int(Date().timeIntervalSince(pt.timestamp)))
                        let agoLabel = ago < 2 ? "Now" : (ago < 60 ? "\(ago)s" : "\(ago / 60)m")
                        Text(compactLegend ? agoLabel : (ago < 2 ? "Now" : "\(agoLabel) ago"))
                            .font(.system(size: 9.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Text(compactLegend ? "· \(MetricFormat.bytesCompact(pt.aiTotalMemoryBytes))" : "· AI \(MetricFormat.bytesCompact(pt.aiTotalMemoryBytes))")
                            .font(.system(size: 9.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.memory)
                            .lineLimit(1)
                        if !compactLegend {
                            Text("· Mac \(MetricFormat.bytesCompact(pt.systemUsedMemoryBytes))")
                                .font(.system(size: 9.5))
                                .monospacedDigit()
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    } else {
                        Text(windowLabel)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        HStack(spacing: 6) {
                            Text("AI")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(Palette.memory.opacity(0.88))
                            Text("Mac")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .frame(height: 13)
            }
        }
    }
}

// MARK: - Shared Finder-Style Striped Row Surface Helpers

func rowSurfaceBackground(
    isSelected: Bool,
    isMultiSelected: Bool = false,
    isCrossLit: Bool,
    isHovered: Bool,
    isStriped: Bool,
    isGroup: Bool = false,
    isOrphan: Bool = false,
    colorScheme: ColorScheme
) -> Color {
    if isSelected || isMultiSelected {
        return Palette.selectionBlue
    }
    if isCrossLit {
        return Color.primary.opacity(0.08)
    }
    if isHovered {
        return Color.primary.opacity(colorScheme == .dark ? 0.065 : 0.055)
    }
    if isOrphan {
        return Palette.orphan.opacity(colorScheme == .dark ? 0.055 : 0.042)
    }
    if isGroup {
        return Palette.groupRowTint(for: colorScheme)
    }
    if isStriped {
        return Palette.rowStripe(for: colorScheme)
    }
    return Color.clear
}

enum RowBackgroundSpan {
    case full
    case leadingHalf
    case trailingHalf
    case none
}

struct FinderRowSurface: View {
    let color: Color
    let span: RowBackgroundSpan

    var body: some View {
        let r = WorkspaceLayout.selectionCornerRadius
        let inset = WorkspaceLayout.selectionInset
        switch span {
        case .none:
            Color.clear
        case .full:
            RoundedRectangle(cornerRadius: r, style: .continuous)
                .fill(color)
                .padding(.horizontal, inset)
        case .leadingHalf:
            UnevenRoundedRectangle(
                topLeadingRadius: r,
                bottomLeadingRadius: r,
                bottomTrailingRadius: 0,
                topTrailingRadius: 0,
                style: .continuous
            )
            .fill(color)
            .padding(.leading, inset)
        case .trailingHalf:
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: r,
                topTrailingRadius: r,
                style: .continuous
            )
            .fill(color)
            .padding(.trailing, inset)
        }
    }
}

/// Scoped hover state used only by horizontally-split (Developer/Full) table rows so
/// hovering a row never invalidates `MainMonitorView`, `buildTableRows()`, or `RightPanelView`.
@MainActor
@Observable
final class SplitTableHoverState {
    var hoveredRowID: String?
}

/// Unified hover wrapper for zero-horizontal-scroll rows: owns `@State isHovered` locally
/// and suppresses hover churn completely while the scroll view is moving.
struct LocalHoverRow<Content: View>: View {
    let scrollGate: ScrollHoverGate
    @State private var isHovered: Bool = false
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        content(isHovered)
            .onHover { inside in
                if scrollGate.isScrolling {
                    if isHovered { isHovered = false }
                    return
                }
                if inside {
                    isHovered = true
                    scrollGate.registerActiveHover {
                        isHovered = false
                    }
                } else if isHovered {
                    isHovered = false
                    scrollGate.clearIfCurrent()
                }
            }
            .onDisappear {
                if isHovered { isHovered = false }
            }
    }
}

// MARK: - Pinned Left Group Cell (Agents / Projects / Models)

struct PinnedGroupCell: View {
    @Environment(\.colorScheme) private var colorScheme
    let groupID: String
    let title: String
    let subtitle: String
    let agentKind: AgentKind?
    var bucketKind: HarnessServiceBucketKind? = nil
    var hostAppName: String? = nil
    let fallbackCategory: ProcessCategory
    var customSymbol: String? = nil
    var customTint: Color? = nil
    let badgeText: String?
    let badgeTint: Color
    let isOrphanSubtitle: Bool
    let selfMemoryBytes: UInt64
    let spawnedMemoryBytes: UInt64
    let isExpanded: Bool
    let hasChildren: Bool
    let rowHeight: CGFloat
    var indentLevel: Int = 0
    var isLastChild: Bool = false
    let isSelected: Bool
    let isHovered: Bool
    let isCrossDimmed: Bool
    let isCrossHighlighted: Bool
    var backgroundSpan: RowBackgroundSpan = .leadingHalf
    var onToggle: () -> Void
    var onSelect: () -> Void
    var onHoverChange: ((Bool) -> Void)? = nil

    var body: some View {
        let compact = rowHeight < 42
        let bgColor = rowSurfaceBackground(
            isSelected: isSelected,
            isCrossLit: isCrossHighlighted,
            isHovered: isHovered,
            isStriped: false,
            isGroup: indentLevel == 0,
            isOrphan: isOrphanSubtitle,
            colorScheme: colorScheme
        )

        HStack(spacing: 0) {
            if indentLevel > 0 {
                WorkspaceTreeConnector(isLast: isLastChild)
                    .frame(width: 20, height: rowHeight)
            }

            HStack(spacing: 7) {
                Button(action: onToggle) {
                    Group {
                        if hasChildren {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: 16, height: 22)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if let customSymbol {
                    EntityIconView(symbol: customSymbol, tint: customTint ?? Palette.cpu, size: compact ? 18 : 20)
                } else if let bucketKind {
                    EntityIconView(bucketKind: bucketKind, size: compact ? 17 : 19)
                } else if let kind = agentKind {
                    EntityIconView(agentKind: kind, size: compact ? 18 : (indentLevel > 0 ? 19 : 21))
                } else if let hostAppName {
                    EntityIconView(hostAppName: hostAppName, size: compact ? 18 : 21)
                } else {
                    EntityIconView(category: fallbackCategory, size: compact ? 18 : 20)
                }

                VStack(alignment: .leading, spacing: compact ? 0.5 : 2) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.system(size: indentLevel > 0 ? 12.5 : 13, weight: bucketKind != nil ? .medium : .semibold))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        if let badgeText, !badgeText.isEmpty {
                            CategoryPill(text: badgeText, compact: true)
                        }
                    }

                    if !compact {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(
                                isSelected
                                    ? Color.white.opacity(0.80)
                                    : (isOrphanSubtitle ? Palette.orphan.opacity(0.9) : Color.secondary)
                            )
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
            }
        }
        .environment(\.isRowSelected, isSelected)
        .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
        .background(FinderRowSurface(color: bgColor, span: backgroundSpan))
        .overlay(alignment: .bottom) {
            if indentLevel == 0 && !isSelected {
                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 0.5)
                    .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
            }
        }
        .opacity(isSelected ? 1.0 : (isCrossDimmed ? 0.36 : 1.0))
        .contentShape(Rectangle())
        .onHover { inside in
            onHoverChange?(inside)
        }
        .onTapGesture(perform: onSelect)
    }
}

// MARK: - Scrollable Right Group Cells (Agents / Projects / Models)

struct ScrollableGroupCells: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: MonitorStore
    let groupID: String
    var showAgentColumn: Bool = true
    var showExtendedColumns: Bool = true
    let agentSummary: String
    let cpuPercent: Double
    let cpuBarRatio: Double
    let memoryBytes: UInt64
    let memoryBarRatio: Double
    let harnessText: String
    let modelText: String
    let portText: String
    let projectText: String
    let uptimeText: String
    let diskBytesPerSec: Double
    let pidText: String
    let threadsText: String
    let statusText: String
    let isOrphan: Bool
    var isTopLevelGroup: Bool = true
    let rowHeight: CGFloat
    let isSelected: Bool
    let isHovered: Bool
    let isCrossDimmed: Bool
    let isCrossHighlighted: Bool
    var backgroundSpan: RowBackgroundSpan = .trailingHalf
    var onSelect: () -> Void
    var onHoverChange: ((Bool) -> Void)? = nil

    var body: some View {
        let bgColor = rowSurfaceBackground(
            isSelected: isSelected,
            isCrossLit: isCrossHighlighted,
            isHovered: isHovered,
            isStriped: false,
            isGroup: isTopLevelGroup,
            isOrphan: isOrphan,
            colorScheme: colorScheme
        )

        HStack(spacing: WorkspaceLayout.columnSpacing) {
            if showAgentColumn {
                Text(agentSummary)
                    .font(.system(size: 11.5))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(width: WorkspaceLayout.agentWidth, alignment: .leading)
            }

            // CPU (blue, neutral white when selected for contrast)
            HStack(spacing: 8) {
                MeterBar(
                    ratio: cpuBarRatio,
                    tint: isSelected ? Color.white.opacity(0.92) : Palette.cpu,
                    trackTint: isSelected ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
                .frame(width: 46)
                Text(MetricFormat.cpu(cpuPercent))
                    .font(.system(size: 12.5, weight: cpuPercent >= 5 ? .semibold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : Palette.cpu)
                    .frame(width: 52, alignment: .trailing)
            }
            .frame(width: WorkspaceLayout.cpuWidth, alignment: .trailing)

            // RAM (green, neutral white when selected for contrast)
            HStack(spacing: 8) {
                MeterBar(
                    ratio: memoryBarRatio,
                    tint: isSelected ? Color.white.opacity(0.92) : Palette.memory,
                    trackTint: isSelected ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
                .frame(width: 40)
                Text(MetricFormat.bytesCompact(memoryBytes))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white : Palette.memory)
                    .frame(width: 56, alignment: .trailing)
            }
            .frame(width: WorkspaceLayout.ramWidth, alignment: .trailing)

            if showExtendedColumns {
                if store.isColumnVisibleInCurrentPreset(.harness) {
                    Text(harnessText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(width: WorkspaceLayout.harnessWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.model) {
                    Text(modelText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(width: WorkspaceLayout.modelWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.port) {
                    Text(portText)
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Color.secondary)
                        .lineLimit(1)
                        .frame(width: WorkspaceLayout.portWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.project) {
                    Text(projectText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(width: WorkspaceLayout.projectWidth, alignment: .leading)
                }
                if store.isColumnVisibleInCurrentPreset(.uptime) {
                    Text(uptimeText)
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Color.secondary)
                        .frame(width: WorkspaceLayout.uptimeWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.diskIO) {
                    Text(MetricFormat.bytesPerSec(diskBytesPerSec))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Color.secondary)
                        .frame(width: WorkspaceLayout.diskIOWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.pid) {
                    Text(pidText)
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? Color.white.opacity(0.70) : Color(nsColor: .tertiaryLabelColor))
                        .frame(width: WorkspaceLayout.pidWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.threads) {
                    Text(threadsText)
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? Color.white.opacity(0.70) : Color(nsColor: .tertiaryLabelColor))
                        .frame(width: WorkspaceLayout.threadsWidth, alignment: .trailing)
                }
                if store.isColumnVisibleInCurrentPreset(.status) {
                    Text(statusText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.88) : (isOrphan ? Palette.orphan : Color.secondary))
                        .frame(width: WorkspaceLayout.statusWidth, alignment: .leading)
                }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, WorkspaceLayout.trailingTablePadding)
        .frame(height: rowHeight, alignment: .center)
        .background(FinderRowSurface(color: bgColor, span: backgroundSpan))
        .overlay(alignment: .bottom) {
            if isTopLevelGroup && !isSelected {
                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 0.5)
                    .padding(.trailing, WorkspaceLayout.trailingTablePadding)
            }
        }
        .opacity(isSelected ? 1.0 : (isCrossDimmed ? 0.36 : 1.0))
        .contentShape(Rectangle())
        .onHover { inside in
            onHoverChange?(inside)
        }
        .onTapGesture(perform: onSelect)
    }
}

// MARK: - Pinned Left Process Cell (Finder-style selection, Real Icons & Pills)

struct PinnedProcessCell: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: MonitorStore
    let process: MonitoredProcess
    let title: String
    let subtitle: String
    let isOrphanSubtitle: Bool
    var isSelfAgentProcess: Bool = false
    let indentLevel: Int
    let isLastChild: Bool
    var parentHasMoreSiblings: Bool = false
    let rowHeight: CGFloat
    let isStriped: Bool
    let isSelected: Bool
    let isMultiSelected: Bool
    let isHovered: Bool
    let isCrossDimmed: Bool
    let isCrossHighlighted: Bool
    let isDimIdle: Bool
    var backgroundSpan: RowBackgroundSpan = .leadingHalf
    var onHoverChange: ((Bool) -> Void)? = nil

    var body: some View {
        let compact = rowHeight < 40
        let isFrozen = store.isFrozen(process)
        let isActive = isSelected || isMultiSelected
        let showAgentPill = process.category == .agent || process.category == .localLLM
        let bgColor = rowSurfaceBackground(
            isSelected: isSelected,
            isMultiSelected: isMultiSelected,
            isCrossLit: isCrossHighlighted,
            isHovered: isHovered,
            isStriped: isStriped,
            isOrphan: process.role == .orphaned,
            colorScheme: colorScheme
        )

        HStack(spacing: 0) {
            if indentLevel >= 2 {
                WorkspaceVerticalRail(visible: parentHasMoreSiblings)
                    .frame(width: 20, height: rowHeight)
            }
            if indentLevel >= 1 {
                WorkspaceTreeConnector(isLast: isLastChild)
                    .frame(width: 20, height: rowHeight)
            }

            EntityIconView(process: process, size: compact ? 17 : 20)
                .padding(.trailing, 8)

            VStack(alignment: .leading, spacing: compact ? 0 : 1.5) {
                HStack(spacing: 5) {
                    Text(title)
                        .font(.system(size: compact ? 12 : 12.5, weight: isActive ? .semibold : .regular))
                        .foregroundStyle(isActive ? Color.white : (isFrozen ? Color.secondary : Color.primary))
                        .lineLimit(1)
                        .truncationMode(.tail)

                    if isFrozen {
                        CategoryPill(text: "Frozen", compact: true)
                    } else if isSelfAgentProcess {
                        CategoryPill(text: "Self", compact: true)
                    } else if let sess = process.sessionName, !sess.isEmpty, showAgentPill {
                        CategoryPill(text: sess, compact: true)
                    }
                }

                if !compact {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(
                            isActive
                                ? Color.white.opacity(0.80)
                                : (isOrphanSubtitle ? Palette.orphan.opacity(0.92) : Color.secondary)
                        )
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .environment(\.isRowSelected, isActive)
        .padding(.leading, WorkspaceLayout.rowHorizontalPadding)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
        .background(FinderRowSurface(color: bgColor, span: backgroundSpan))
        .opacity(isActive ? 1.0 : (isCrossDimmed ? 0.34 : (isFrozen ? 0.72 : (isDimIdle ? 0.74 : 1.0))))
        .contentShape(Rectangle())
        .onHover { inside in
            onHoverChange?(inside)
        }
        .onTapGesture {
            handleProcessTap(store: store, process: process, isSelected: isSelected)
        }
        .contextMenu {
            ProcessRowContextMenu(store: store, process: process)
        }
    }
}

// MARK: - Scrollable Right Process Cells (Finder-style neutral metrics when active, zero hover CTAs)

struct ScrollableProcessCells: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: MonitorStore
    let process: MonitoredProcess
    let info: ProcessPresentation
    var showAgentColumn: Bool = true
    var showExtendedColumns: Bool = true
    let cpuBarScale: Double
    let rowHeight: CGFloat
    let isStriped: Bool
    let isSelected: Bool
    let isMultiSelected: Bool
    let isHovered: Bool
    let isCrossDimmed: Bool
    let isCrossHighlighted: Bool
    let isDimIdle: Bool
    var backgroundSpan: RowBackgroundSpan = .trailingHalf
    var onHoverChange: ((Bool) -> Void)? = nil

    var body: some View {
        let compact = rowHeight < 40
        let isActive = isSelected || isMultiSelected
        let normCPU = store.normalizedCPU(for: process)
        let peakCPU = store.peakCPU(for: process)
        let memRatio = Double(process.memoryBytes) / Double(max(1, store.snapshot.system.totalMemoryBytes))
        let isFrozen = store.isFrozen(process)
        let status = store.statusLabel(for: process)
        let primaryPort = process.listeningPorts.min(by: { $0.port < $1.port })
        let bgColor = rowSurfaceBackground(
            isSelected: isSelected,
            isMultiSelected: isMultiSelected,
            isCrossLit: isCrossHighlighted,
            isHovered: isHovered,
            isStriped: isStriped,
            isOrphan: process.role == .orphaned,
            colorScheme: colorScheme
        )

        HStack(spacing: WorkspaceLayout.columnSpacing) {
            if showAgentColumn {
                VStack(alignment: .leading, spacing: compact ? 0 : 1.5) {
                    Text(info.causeTitle)
                        .font(.system(size: compact ? 11.5 : 12))
                        .foregroundStyle(isActive ? Color.white : (process.role == .orphaned ? Palette.orphan : Color.primary))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if !compact, let sub = info.causeSubtitle, !sub.isEmpty {
                        Text(sub)
                            .font(.system(size: 10.5))
                            .foregroundStyle(isActive ? Color.white.opacity(0.78) : Color.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .frame(width: WorkspaceLayout.agentWidth, alignment: .leading)
            }

            // CPU column (blue normally, neutral white when selected)
            HStack(spacing: 8) {
                MeterBar(
                    ratio: isFrozen ? 0 : (normCPU / cpuBarScale),
                    peakRatio: isFrozen ? nil : (peakCPU / cpuBarScale),
                    tint: isActive ? Color.white.opacity(0.92) : (isFrozen ? Palette.frozen : Palette.cpu),
                    trackTint: isActive ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
                .frame(width: 46)

                Text(MetricFormat.cpu(isFrozen ? 0 : normCPU))
                    .font(.system(size: 12.5, weight: normCPU >= 5 || isActive ? .medium : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? Color.white : (isFrozen ? Palette.frozen : Palette.cpu))
                    .frame(width: 52, alignment: .trailing)
            }
            .frame(width: WorkspaceLayout.cpuWidth, alignment: .trailing)

            // RAM column (green normally, neutral white when selected)
            HStack(spacing: 8) {
                MeterBar(
                    ratio: memRatio,
                    tint: isActive ? Color.white.opacity(0.92) : Palette.memory,
                    trackTint: isActive ? Color.white.opacity(0.24) : nil,
                    height: 3.5
                )
                .frame(width: 40)

                Text(MetricFormat.bytesCompact(process.memoryBytes))
                    .font(.system(size: 12, weight: isActive ? .medium : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? Color.white : Palette.memory)
                    .frame(width: 56, alignment: .trailing)
            }
            .frame(width: WorkspaceLayout.ramWidth, alignment: .trailing)

            if showExtendedColumns {
                if store.isColumnVisibleInCurrentPreset(.harness) {
                    Text(info.harnessLabel ?? "—")
                        .font(.system(size: 11.5))
                        .foregroundStyle(
                            isActive
                                ? (info.harnessLabel != nil ? Color.white.opacity(0.88) : Color.white.opacity(0.48))
                                : (info.harnessLabel != nil ? Color.primary.opacity(0.84) : Color.secondary.opacity(0.4))
                        )
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(width: WorkspaceLayout.harnessWidth, alignment: .leading)
                }

                if store.isColumnVisibleInCurrentPreset(.model) {
                    Text(info.modelLabel ?? "—")
                        .font(.system(size: 11.5))
                        .foregroundStyle(
                            isActive
                                ? (info.modelLabel != nil ? Color.white.opacity(0.88) : Color.white.opacity(0.48))
                                : (info.modelLabel != nil ? Color.primary.opacity(0.85) : Color.secondary.opacity(0.4))
                        )
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(width: WorkspaceLayout.modelWidth, alignment: .leading)
                }

                if store.isColumnVisibleInCurrentPreset(.port) {
                    if let port = primaryPort, let badge = info.portBadge {
                        Button {
                            store.openPortInBrowser(port)
                        } label: {
                            HStack(spacing: 3) {
                                Text(badge)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(isActive ? Color.white : (process.role == .orphaned ? Palette.orphan : Palette.cpu))
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 8.5, weight: .semibold))
                                    .foregroundStyle(isActive ? Color.white.opacity(0.75) : Color(nsColor: .tertiaryLabelColor))
                            }
                        }
                        .buttonStyle(.plain)
                        .frame(width: WorkspaceLayout.portWidth, alignment: .leading)
                        .help("Open http://127.0.0.1:\(String(port.port))")
                    } else {
                        Text("—")
                            .font(.system(size: 11.5))
                            .foregroundStyle(isActive ? Color.white.opacity(0.48) : Color(nsColor: .quaternaryLabelColor))
                            .frame(width: WorkspaceLayout.portWidth, alignment: .leading)
                    }
                }

                if store.isColumnVisibleInCurrentPreset(.project) {
                    Text(info.projectLabel ?? "—")
                        .font(.system(size: 11.5))
                        .foregroundStyle(
                            isActive
                                ? (info.projectLabel != nil ? Color.white.opacity(0.85) : Color.white.opacity(0.48))
                                : (info.projectLabel != nil ? Color.secondary : Color.secondary.opacity(0.4))
                        )
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(width: WorkspaceLayout.projectWidth, alignment: .leading)
                }

                if store.isColumnVisibleInCurrentPreset(.uptime) {
                    Text(MetricFormat.uptime(since: process.startDate))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(isActive ? Color.white.opacity(0.85) : Color.secondary)
                        .frame(width: WorkspaceLayout.uptimeWidth, alignment: .trailing)
                }

                if store.isColumnVisibleInCurrentPreset(.diskIO) {
                    Text(MetricFormat.bytesPerSec(process.diskTotalBytesPerSec))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(
                            isActive
                                ? Color.white.opacity(process.diskTotalBytesPerSec >= 1024 ? 0.85 : 0.55)
                                : (process.diskTotalBytesPerSec >= 1024 ? Color.secondary : Color.secondary.opacity(0.45))
                        )
                        .frame(width: WorkspaceLayout.diskIOWidth, alignment: .trailing)
                }

                if store.isColumnVisibleInCurrentPreset(.pid) {
                    Button {
                        store.copyToClipboard(String(process.pid), label: "Copied PID \(process.pid)")
                    } label: {
                        Text(String(process.pid))
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(isActive ? Color.white.opacity(0.85) : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .frame(width: WorkspaceLayout.pidWidth, alignment: .trailing)
                    .help("Click to copy PID")
                }

                if store.isColumnVisibleInCurrentPreset(.threads) {
                    Text(String(process.threadCount))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(isActive ? Color.white.opacity(0.85) : Color.secondary)
                        .frame(width: WorkspaceLayout.threadsWidth, alignment: .trailing)
                }

                if store.isColumnVisibleInCurrentPreset(.status) {
                    Text(status)
                        .font(.system(size: 11.5, weight: process.role == .orphaned || isFrozen ? .medium : .regular))
                        .foregroundStyle(
                            isActive
                                ? Color.white.opacity(0.92)
                                : (process.role == .orphaned ? Palette.orphan : (isFrozen ? Palette.frozen : Color.secondary))
                        )
                        .frame(width: WorkspaceLayout.statusWidth, alignment: .leading)
                }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, WorkspaceLayout.trailingTablePadding)
        .frame(height: rowHeight, alignment: .center)
        .background(FinderRowSurface(color: bgColor, span: backgroundSpan))
        .opacity(isActive ? 1.0 : (isCrossDimmed ? 0.34 : (isFrozen ? 0.72 : (isDimIdle ? 0.74 : 1.0))))
        .contentShape(Rectangle())
        .onHover { inside in
            onHoverChange?(inside)
        }
        .onTapGesture {
            handleProcessTap(store: store, process: process, isSelected: isSelected)
        }
        .contextMenu {
            ProcessRowContextMenu(store: store, process: process)
        }
    }
}

@MainActor
private func handleProcessTap(store: MonitorStore, process: MonitoredProcess, isSelected: Bool) {
    let flags = NSApp.currentEvent?.modifierFlags ?? []
    if flags.contains(.command) {
        withAnimation(Motion.resolved(Motion.snappy)) {
            store.toggleMultiSelect(process.identity)
        }
    } else {
        withAnimation(Motion.resolved(Motion.smooth)) {
            store.clearMultiSelect()
            if isSelected {
                store.clearInspector()
            } else {
                store.inspect(.process(process.identity))
            }
        }
    }
}

struct ProcessRowContextMenu: View {
    @Bindable var store: MonitorStore
    let process: MonitoredProcess

    var body: some View {
        let childCount = store.descendants(of: process).count
        let forceReady = store.forceKillReadyIdentities.contains(process.identity)
        let isFrozen = store.isFrozen(process)

        Button(isFrozen ? "Resume Process (SIGCONT)" : "Freeze Process (SIGSTOP)") {
            if isFrozen {
                store.resume(process: process)
            } else {
                store.freeze(process: process)
            }
        }
        Divider()
        if childCount > 0 {
            Button("Stop \(process.name) + \(childCount) child\(childCount == 1 ? "" : "ren")") {
                store.terminate(process: process, force: false, includeChildren: true)
            }
            Button("Stop Only This Process") {
                store.terminate(process: process, force: false, includeChildren: false)
            }
        } else {
            Button(forceReady ? "Force Quit" : "Stop Process") {
                store.stop(process: process, includeChildren: false)
            }
        }
        Button("Force Quit (SIGKILL)", role: .destructive) {
            store.terminate(process: process, force: true, includeChildren: false)
        }
        if !process.listeningPorts.isEmpty {
            Divider()
            ForEach(process.listeningPorts.sorted { $0.port < $1.port }) { port in
                Button("Open :\(String(port.port)) in Browser") {
                    store.openPortInBrowser(port)
                }
                Button("Copy http://127.0.0.1:\(String(port.port))") {
                    store.copyToClipboard("http://127.0.0.1:\(port.port)", label: "Copied URL")
                }
            }
        }
        Divider()
        if process.hostAppName != nil || process.harnessName != nil {
            Button("Focus Host App") {
                store.focusHostApp(for: process)
            }
        }
        if !process.workingDirectory.isEmpty && process.workingDirectory != "/" {
            Button("Reveal Folder in Finder") {
                store.revealInFinder(path: process.workingDirectory)
            }
            Button("Open Folder in Terminal") {
                store.openInTerminal(path: process.workingDirectory)
            }
        }
        Button("Copy PID") {
            store.copyToClipboard(String(process.pid), label: "Copied PID \(process.pid)")
        }
        Button("Copy Command") {
            store.copyToClipboard(process.commandLine, label: "Copied command")
        }
    }
}

// MARK: - Hairline Tree Connector & Vertical Rail

struct WorkspaceVerticalRail: View {
    @Environment(\.isRowSelected) private var isRowSelected
    let visible: Bool

    var body: some View {
        GeometryReader { geo in
            if visible {
                let stemX: CGFloat = 8.0
                Path { path in
                    path.move(to: CGPoint(x: stemX, y: 0))
                    path.addLine(to: CGPoint(x: stemX, y: geo.size.height))
                }
                .stroke(isRowSelected ? Color.white.opacity(0.38) : Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            }
        }
    }
}

struct WorkspaceTreeConnector: View {
    @Environment(\.isRowSelected) private var isRowSelected
    let isLast: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let stemX: CGFloat = 8.0
            let midY = h * 0.5

            Path { path in
                path.move(to: CGPoint(x: stemX, y: 0))
                path.addLine(to: CGPoint(x: stemX, y: isLast ? midY : h))
                path.move(to: CGPoint(x: stemX, y: midY))
                path.addLine(to: CGPoint(x: w - 4, y: midY))
            }
            .stroke(isRowSelected ? Color.white.opacity(0.38) : Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, lineCap: .round))
        }
    }
}
