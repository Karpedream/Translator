// Regenerates the app icon: swift scripts/generate-icon.swift
import AppKit

let output = URL(fileURLWithPath: "translator/Assets.xcassets/AppIcon.appiconset")
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func bubble(_ rect: NSRect, tailLeft: Bool) -> NSBezierPath {
    let path = NSBezierPath(roundedRect: rect, xRadius: 84, yRadius: 84)
    let x = tailLeft ? rect.minX + 70 : rect.maxX - 70
    let d: CGFloat = tailLeft ? 1 : -1
    let tail = NSBezierPath()
    tail.move(to: NSPoint(x: x, y: rect.minY + 40))
    tail.line(to: NSPoint(x: x - 10 * d, y: rect.minY - 72))
    tail.line(to: NSPoint(x: x + 120 * d, y: rect.minY + 10))
    tail.close()
    // Match the rounded rect's direction, otherwise the overlap is cut out.
    path.append(tailLeft ? tail : tail.reversed)
    return path
}

func letter(_ text: String, in rect: NSRect, _ ink: NSColor) {
    let font = NSFont(descriptor: NSFont.systemFont(ofSize: 225, weight: .bold).fontDescriptor.withDesign(.rounded)!, size: 225)!
    let path = CGMutablePath()
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        for i in 0..<CTRunGetGlyphCount(run) {
            var glyph = CGGlyph(), position = CGPoint()
            CTRunGetGlyphs(run, CFRange(location: i, length: 1), &glyph)
            CTRunGetPositions(run, CFRange(location: i, length: 1), &position)
            if let outline = CTFontCreatePathForGlyph(font, glyph, nil) {
                path.addPath(outline, transform: .init(translationX: position.x, y: position.y))
            }
        }
    }
    let box = path.boundingBoxOfPath
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    context.translateBy(x: rect.midX - box.midX, y: rect.midY - box.midY)
    context.addPath(path)
    context.setFillColor(ink.cgColor)
    context.fillPath()
    context.restoreGState()
}

func render(_ pixels: Int) -> Data {
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .high
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

    // Apple's macOS grid: an 824 pt tile centred on a 1024 pt canvas.
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: color(0x6D5DF6), ending: color(0x3B2BB8))!.draw(in: tile, angle: -90)

    let back = NSRect(x: 200, y: 470, width: 370, height: 330)
    let front = NSRect(x: 454, y: 290, width: 370, height: 330)
    NSColor.white.setFill()
    bubble(back, tailLeft: true).fill()
    letter("A", in: back.offsetBy(dx: -50, dy: 20), color(0x3B2BB8))

    let frontPath = bubble(front, tailLeft: false)
    color(0x4C3BD0).setStroke()
    frontPath.lineWidth = 44
    frontPath.lineJoinStyle = .round
    frontPath.stroke()
    color(0xFFC94D).setFill()
    frontPath.fill()
    letter("ñ", in: front, color(0x2A1E87))

    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

var images: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)@\(scale)x.png"
        try render(size * scale).write(to: output.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: output.appendingPathComponent("Contents.json"))
