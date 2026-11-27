import AppKit

/// The Scale.gg mark redrawn as a one-color menu bar template image.
///
/// The color mark is four rounded squares tilted by -4 degrees: coral, lilac,
/// pistachio, and a dark navy square with a light outline. In one color the
/// first three are solid and the dark square becomes an outline, so the mark
/// keeps its "three plus one" look. macOS tints template images for light and
/// dark menu bars automatically.
enum MenuBarIcon {
    static func make(size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            draw(in: rect)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Scale Sales"
        return image
    }

    static func draw(in rect: NSRect, color: NSColor = .black) {
        // Work in the SVG's 64 x 64 space.
        let scale = rect.width / 64
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: 32, y: 32)
        context.rotate(by: -4 * .pi / 180)
        context.translateBy(x: -32, y: -32)

        color.setFill()
        color.setStroke()
        // Slightly larger tiles than the SVG so the mark reads at 18 pt.
        let tile: CGFloat = 26
        let gap: CGFloat = 4
        let origin: CGFloat = (64 - (tile * 2 + gap)) / 2
        let radius: CGFloat = 5
        let first = origin
        let second = origin + tile + gap

        for (x, y) in [(first, first), (second, first), (first, second)] {
            NSBezierPath(roundedRect: NSRect(x: x, y: y, width: tile, height: tile), xRadius: radius, yRadius: radius).fill()
        }
        let lineWidth: CGFloat = 5
        let outline = NSBezierPath(
            roundedRect: NSRect(x: second, y: second, width: tile, height: tile)
                .insetBy(dx: lineWidth / 2, dy: lineWidth / 2),
            xRadius: radius - lineWidth / 4, yRadius: radius - lineWidth / 4
        )
        outline.lineWidth = lineWidth
        outline.stroke()
        context.restoreGState()
    }

    /// Writes a PNG of the icon, for documentation and the Windows tray.
    static func writePNG(to url: URL, size: CGFloat, color: NSColor) throws {
        let pixels = Int(size)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return }
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext(bitmapImageRep: rep)!
        // Flip so the drawing matches the menu bar image.
        context.cgContext.translateBy(x: 0, y: size)
        context.cgContext.scaleBy(x: 1, y: -1)
        NSGraphicsContext.current = context
        draw(in: NSRect(x: 0, y: 0, width: size, height: size), color: color)
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
