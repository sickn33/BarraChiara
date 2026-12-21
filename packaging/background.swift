import AppKit

// Finder uses the two resolutions in the TIFF to match the display.
func rgb(_ n: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(n >> 16) / 255, green: CGFloat((n >> 8) & 255) / 255,
            blue: CGFloat(n & 255) / 255, alpha: 1)
}

for factor in [1, 2] {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 640 * factor,
        pixelsHigh: 388 * factor, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: image)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(factor), y: CGFloat(factor))
    let dusk = NSGradient(colors: [rgb(0x0B1633), rgb(0x213F6E), rgb(0x8194A8),
                                   rgb(0xEBAC7E), rgb(0xEB7028)])!
    dusk.draw(from: NSPoint(x: 235, y: 390), to: NSPoint(x: 334, y: -56), options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation])
    func label(_ text: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let attr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                    .foregroundColor: color]
        let t = text as NSString
        t.draw(at: NSPoint(x: (640 - t.size(withAttributes: attr).width) / 2, y: y), withAttributes: attr)
    }
    label("BarraChiara", y: 310, size: 36, weight: .semibold, color: rgb(0xFFF9F0))
    label("Drag BarraChiara to Applications.", y: 277, size: 17, weight: .medium, color: rgb(0xFFF9F0))
    let arrow = NSBezierPath()
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 5
    arrow.move(to: NSPoint(x: 285, y: 186))
    arrow.line(to: NSPoint(x: 355, y: 186))
    arrow.move(to: NSPoint(x: 338, y: 203))
    arrow.line(to: NSPoint(x: 355, y: 186))
    arrow.line(to: NSPoint(x: 338, y: 169))
    rgb(0xFFF9F0).setStroke()
    arrow.stroke()
    label("Apple silicon  ·  macOS 27.3.x  ·  Unnotarized beta", y: 30, size: 14, weight: .medium, color: rgb(0x0B1633))
    NSGraphicsContext.restoreGraphicsState()
    image.size = NSSize(width: 640, height: 388)
    let filename = factor == 1 ? "background.png" : "background@2x.png"
    try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: filename))
}
