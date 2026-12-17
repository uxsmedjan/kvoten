import AppKit

enum MenuBarIcon {
    private static let width = 18.0, height = 14.0, spacing = 2.5

    /// One horizontal meter per tool, in the same order as the panel.
    /// The image stays a template so macOS can tint it for any menu bar background.
    static func image(for levels: [Double?]) -> NSImage {
        guard !levels.isEmpty else {
            return NSImage(systemSymbolName: "gauge.with.dots.needle.50percent", accessibilityDescription: "Kvotvakt")!
        }
        let count = Double(levels.count)
        let meterHeight = min((height - spacing * (count - 1)) / count, 5)
        let bottom = (height - meterHeight * count - spacing * (count - 1)) / 2
        let image = NSImage(size: NSSize(width: width, height: height), flipped: true) { _ in
            for (index, level) in levels.enumerated() {
                let y = bottom + Double(index) * (meterHeight + spacing)
                let track = NSRect(x: 0, y: y, width: width, height: meterHeight)
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(roundedRect: track, xRadius: meterHeight / 2, yRadius: meterHeight / 2).addClip()
                NSColor.black.withAlphaComponent(level == nil ? 0.15 : 0.3).setFill()
                track.fill()
                NSColor.black.setFill()
                NSRect(x: 0, y: y, width: width * (level ?? 0) / 100, height: meterHeight).fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            return true
        }
        image.isTemplate = true
        let highest = levels.compactMap { $0 }.max()
        image.accessibilityDescription = highest.map { String(localized: "Kvotvakt, highest limit \(Int($0.rounded())) % used") } ?? "Kvotvakt"
        return image
    }
}
