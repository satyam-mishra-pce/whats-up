import Charts
import SwiftUI
import WhatsUpCore

struct CPUPieChartView: View {
    let slices: [CPUPieSlice]
    let totalCPUPercent: Double
    var coreCount: Int = 10
    var size: CGFloat = 152
    var innerRatio: CGFloat = 0.72
    var showLegend: Bool = true
    var interactive: Bool = false
    var externalHoveredID: Binding<String?>? = nil
    var centerTextOverride: String? = nil
    var centerCaptionOverride: String? = nil
    var sliceValueFormatter: ((CPUPieSlice) -> String)? = nil

    @State private var localHoveredID: String?

    private var hoveredID: String? {
        guard interactive else { return nil }
        return externalHoveredID?.wrappedValue ?? localHoveredID
    }

    private func setHovered(_ id: String?) {
        if let externalHoveredID {
            externalHoveredID.wrappedValue = id
        } else {
            localHoveredID = id
        }
    }

    private var activeSlice: CPUPieSlice? {
        guard let hoveredID else { return nil }
        return slices.first { $0.id == hoveredID }
    }

    private var hasMatchingHover: Bool {
        activeSlice != nil
    }

    var body: some View {
        HStack(alignment: .center, spacing: 22) {
            ZStack {
                Chart(slices) { slice in
                    let isActive = hoveredID == slice.id
                    SectorMark(
                        angle: .value("Share", max(0.01, slice.value)),
                        innerRadius: .ratio(innerRatio),
                        outerRadius: .ratio(isActive && !slice.isIdle ? 1.0 : 0.93),
                        angularInset: slice.isIdle ? 0.5 : (size < 80 ? 0.6 : 1.6)
                    )
                    .cornerRadius(slice.isIdle ? 1.5 : (size < 80 ? 1.5 : 3.5))
                    .foregroundStyle(slice.color)
                    .opacity(!hasMatchingHover || isActive || slice.isIdle ? 1.0 : 0.32)
                }
                .chartLegend(.hidden)
                .chartOverlay { proxy in
                    if interactive && externalHoveredID != nil {
                        GeometryReader { geo in
                            Color.clear
                                .contentShape(Circle())
                                .onContinuousHover { phase in
                                    switch phase {
                                    case .active(let location):
                                        let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                                        let dx = location.x - center.x
                                        let dy = location.y - center.y
                                        let dist = sqrt(dx * dx + dy * dy)
                                        let outer = min(geo.size.width, geo.size.height) / 2
                                        let inner = outer * innerRatio * 0.85
                                        guard dist >= inner, dist <= outer else {
                                            setHovered(nil)
                                            return
                                        }
                                        // Angle clockwise from 12 o'clock (Swift Charts SectorMark default)
                                        var angle = atan2(dx, -dy)
                                        if angle < 0 { angle += 2 * .pi }
                                        let hit = slice(atFraction: angle / (2 * .pi))
                                        let newID = (hit?.isIdle == true) ? nil : hit?.id
                                        if hoveredID != newID {
                                            withAnimation(Motion.resolved(Motion.snappy)) {
                                                setHovered(newID)
                                            }
                                        }
                                    case .ended:
                                        if hoveredID != nil {
                                            withAnimation(Motion.resolved(Motion.snappy)) {
                                                setHovered(nil)
                                            }
                                        }
                                    }
                                }
                        }
                    }
                }
                .frame(width: size, height: size)
                .animation(Motion.resolved(.easeOut(duration: 0.30)), value: slices.map(\.value))
                .animation(Motion.resolved(Motion.snappy), value: hoveredID)

                VStack(spacing: 0.5) {
                    if let active = activeSlice {
                        Text(sliceValueFormatter?(active) ?? active.formattedValue ?? MetricFormat.cpu(active.value))
                            .font(.system(size: max(11, size * 0.20), weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(maxWidth: size * 0.64)
                            .contentTransition(.numericText(value: active.value))
                        if size >= 76 {
                            Text(active.label)
                                .font(.system(size: max(9, size * 0.105), weight: .regular))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .frame(maxWidth: size * 0.62)
                        }
                    } else {
                        Text(centerTextOverride ?? MetricFormat.cpuCompact(totalCPUPercent))
                            .font(.system(size: max(11.5, size * 0.22), weight: size < 80 ? .semibold : .light))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .contentTransition(.numericText(value: totalCPUPercent))
                        if let centerCaptionOverride {
                            Text(centerCaptionOverride)
                                .font(.system(size: size < 70 ? 8.5 : 10.5, weight: .medium))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        } else if size >= 110 {
                            Text("\(coreCount) cores")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .allowsHitTesting(false)
            }
            .frame(width: size, height: size)
            .fixedSize()

            if showLegend {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(slices) { slice in
                        let isActive = hoveredID == slice.id
                        HStack(spacing: 8) {
                            Circle()
                                .fill(slice.color)
                                .frame(width: 7, height: 7)
                            Text(slice.label)
                                .font(.system(size: 12, weight: isActive ? .medium : .regular))
                                .foregroundStyle(slice.isIdle ? Color(nsColor: .tertiaryLabelColor) : Color.primary)
                                .lineLimit(1)
                            Spacer(minLength: 16)
                            Text(MetricFormat.cpu(slice.value))
                                .font(.system(size: 12, weight: .regular))
                                .monospacedDigit()
                                .foregroundStyle(slice.isIdle ? Color(nsColor: .tertiaryLabelColor) : Color.secondary)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(
                            isActive ? Color.primary.opacity(0.06) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                        .contentShape(Rectangle())
                        .onHover { inside in
                            withAnimation(Motion.resolved(Motion.snappy)) {
                                setHovered(inside ? slice.id : nil)
                            }
                        }
                    }
                }
                .frame(minWidth: 165, maxWidth: 230, alignment: .leading)
            }
        }
    }

    private func slice(atFraction fraction: Double) -> CPUPieSlice? {
        let total = slices.reduce(0.0) { $0 + max(0.01, $1.value) }
        guard total > 0 else { return nil }
        let target = fraction * total
        var cursor = 0.0
        for s in slices {
            cursor += max(0.01, s.value)
            if target <= cursor {
                return s
            }
        }
        return slices.last
    }
}
