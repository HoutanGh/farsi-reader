// Draws the app's icon: a Persian f and a Latin f back to back, like the two columns in the app.
// Run it from the repository with `swift scripts/make-icon.swift`. It writes App/AppIcon.icns.
import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(
        srgbRed: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255,
        alpha: 1)
}

/// The outline of a letter, so it can be placed by its true edges.
func outline(_ letter: String, _ font: NSFont) -> CGPath {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: letter, attributes: [.font: font]))
    let path = CGMutablePath()
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        for index in 0..<CTRunGetGlyphCount(run) {
            var glyph = CGGlyph()
            var position = CGPoint()
            CTRunGetGlyphs(run, CFRange(location: index, length: 1), &glyph)
            CTRunGetPositions(run, CFRange(location: index, length: 1), &position)
            guard let shape = CTFontCreatePathForGlyph(used, glyph, nil) else { continue }
            path.addPath(shape, transform: .init(translationX: position.x, y: position.y))
        }
    }
    return path
}

func draw(size: Int) -> Data {
    let image = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    let context = NSGraphicsContext.current!.cgContext
    context.scaleBy(x: Double(size) / 1024, y: Double(size) / 1024)

    // The size, corners and margin of Apple's template.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    context.addPath(CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil))
    context.clip()
    context.setFillColor(color(0x12294A).cgColor)
    context.fill(tile)
    context.setFillColor(color(0x1BA3A3).cgColor)
    context.fill(CGRect(x: 512, y: 100, width: 412, height: 824))

    func place(_ path: CGPath, height: Double, x: Double, isLeft: Bool, _ fill: NSColor) {
        let box = path.boundingBoxOfPath
        let scale = height / box.height
        let left = isLeft ? x - box.width * scale : x
        var move = CGAffineTransform(translationX: left, y: 512 - height / 2).scaledBy(x: scale, y: scale)
            .translatedBy(x: -box.minX, y: -box.minY)
        context.addPath(path.copy(using: &move)!)
        context.setFillColor(fill.cgColor)
        context.fillPath()
    }
    place(outline("ف", .systemFont(ofSize: 500, weight: .semibold)), height: 262, x: 462, isLeft: true, color(0xFFFFFF))
    place(outline("f", NSFont(name: "AvenirNext-DemiBoldItalic", size: 500)!), height: 372, x: 576, isLeft: false, color(0xFFFFFF))
    NSGraphicsContext.restoreGraphicsState()
    return image.representation(using: .png, properties: [:])!
}

let set = URL.temporaryDirectory.appending(path: "AppIcon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try draw(size: points).write(to: set.appending(path: "icon_\(points)x\(points).png"))
    try draw(size: points * 2).write(to: set.appending(path: "icon_\(points)x\(points)@2x.png"))
}
let tool = Process()
tool.executableURL = URL(filePath: "/usr/bin/iconutil")
tool.arguments = ["--convert", "icns", "--output", "App/AppIcon.icns", set.path(percentEncoded: false)]
try tool.run()
tool.waitUntilExit()
try FileManager.default.removeItem(at: set)
