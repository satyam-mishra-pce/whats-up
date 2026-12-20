import Foundation

public enum MetricFormat {
    public static func bytes(_ value: UInt64) -> String {
        let doubleValue = Double(value)
        if doubleValue >= 1_073_741_824 {
            return String(format: "%.2f GB", doubleValue / 1_073_741_824)
        } else if doubleValue >= 1_048_576 {
            let mb = doubleValue / 1_048_576
            return mb >= 100 ? String(format: "%.0f MB", mb) : String(format: "%.1f MB", mb)
        } else if doubleValue >= 1024 {
            return String(format: "%.0f KB", doubleValue / 1024)
        } else {
            return "\(value) B"
        }
    }

    public static func bytesCompact(_ value: UInt64) -> String {
        let d = Double(value)
        if d >= 1_048_576_000 { // >= 1000 MB renders as 1.0 GB instead of 1006M
            return String(format: "%.1f GB", d / 1_073_741_824)
        } else if d >= 1_048_576 {
            return String(format: "%.0f MB", d / 1_048_576)
        } else if d >= 1024 {
            return String(format: "%.0f KB", d / 1024)
        } else {
            return "0 MB"
        }
    }

    public static func bytesGauge(_ value: UInt64) -> String {
        let d = Double(value)
        if d >= 1_048_576_000 {
            return String(format: "%.1fG", d / 1_073_741_824)
        } else if d >= 1_048_576 {
            return String(format: "%.0fM", d / 1_048_576)
        } else if d >= 1024 {
            return String(format: "%.0fK", d / 1024)
        } else {
            return "0M"
        }
    }

    public static func bytesPerSec(_ value: Double) -> String {
        if value < 1024 {
            return "0 KB/s"
        } else if value < 1_048_576 {
            return String(format: "%.0f KB/s", value / 1024)
        } else {
            return String(format: "%.1f MB/s", value / 1_048_576)
        }
    }

    public static func cpu(_ value: Double) -> String {
        if value < 0.05 { return "0.0%" }
        if value >= 100 { return String(format: "%.0f%%", value) }
        return String(format: "%.1f%%", value)
    }

    public static func cpuCompact(_ value: Double) -> String {
        if value < 0.5 { return "0%" }
        return String(format: "%.0f%%", value)
    }

    public static func uptime(since date: Date?, now: Date = Date()) -> String {
        guard let date else { return "—" }
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 24 {
            let d = h / 24
            return "\(d)d \(h % 24)h"
        } else if h > 0 {
            return "\(h)h \(m)m"
        } else if m > 0 {
            return "\(m)m \(s)s"
        } else {
            return "\(s)s"
        }
    }
}
