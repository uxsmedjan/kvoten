import AppKit
import KvotvaktCore

enum MenuBarIcon {
    private static let height = 15.0, barHeight = 11.0, barWidth = 3.5, spacing = 2.5

    /// One bar per tool. A dot above a bar marks a limit at the warning threshold.
    /// The image stays a template so macOS can tint it for any menu bar background.
    static func image(for levels: [Double?]) -> NSImage {
        guard !levels.isEmpty else {
            return NSImage(systemSymbolName: "gauge.with.dots.needle.50percent", accessibilityDescription: "Kvotvakt")!
        }
        let width = Double(levels.count) * (barWidth + spacing) - spacing
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            for (index, level) in levels.enumerated() {
                let x = Double(index) * (barWidth + spacing)
                let slot = NSRect(x: x, y: 0, width: barWidth, height: barHeight)
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(roundedRect: slot, xRadius: barWidth / 2, yRadius: barWidth / 2).addClip()
                NSColor.black.withAlphaComponent(level == nil ? 0.15 : 0.3).setFill()
                slot.fill()
                NSColor.black.setFill()
                NSRect(x: x, y: 0, width: barWidth, height: barHeight * (level ?? 0) / 100).fill()
                NSGraphicsContext.restoreGraphicsState()
                if let level, level >= Limit.warningThreshold {
                    NSBezierPath(ovalIn: NSRect(x: x + 0.25, y: barHeight + 1, width: 3, height: 3)).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        let highest = levels.compactMap { $0 }.max()
        image.accessibilityDescription = highest.map { String(localized: "Kvotvakt, highest limit \(Int($0.rounded())) % used") } ?? "Kvotvakt"
        return image
    }
}
