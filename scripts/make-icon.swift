// Draws the app icon (a yellow folder in a blue holder) and writes it as PNGs.
// Usage: swift scripts/make-icon.swift <output.iconset>
import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func fill(_ path: NSBezierPath, _ top: Int, _ bottom: Int) {
    NSGradient(starting: color(bottom), ending: color(top))!.draw(in: path, angle: 90)
}

func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

/// Drawn on a 1024 point canvas.
func draw() {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 36
    shadow.shadowOffset = NSSize(width: 0, height: -18)
    shadow.set()

    // Back of the folder, with its tab.
    let back = NSBezierPath()
    back.move(to: NSPoint(x: 92, y: 230))
    back.line(to: NSPoint(x: 92, y: 790))
    back.appendArc(from: NSPoint(x: 92, y: 850), to: NSPoint(x: 152, y: 850), radius: 56)
    back.line(to: NSPoint(x: 370, y: 850))
    back.line(to: NSPoint(x: 470, y: 760))
    back.appendArc(from: NSPoint(x: 932, y: 760), to: NSPoint(x: 932, y: 700), radius: 56)
    back.line(to: NSPoint(x: 932, y: 230))
    back.close()
    color(0xE8A317).setFill()
    back.fill()
    NSGraphicsContext.restoreGraphicsState()

    // A sheet of paper peeking out.
    color(0xFFF6D6).setFill()
    rounded(150, 400, 724, 300, 28).fill()

    // Front of the folder.
    fill(rounded(92, 170, 840, 480, 56), 0xFFE17A, 0xFFC21F)

    // Blue holder along the bottom.
    let holder = NSBezierPath()
    holder.append(rounded(92, 170, 840, 190, 56))
    fill(holder, 0x41B2FF, 0x0A6FD6)
    fill(rounded(262, 290, 500, 160, 48), 0x41B2FF, 0x1E8BEA)
    // The slot in the holder.
    color(0xFFD046).setFill()
    rounded(342, 290, 340, 90, 30).fill()
}

let output = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let transform = NSAffineTransform()
        transform.scale(by: CGFloat(pixels) / 1024)
        transform.concat()
        draw()
        NSGraphicsContext.current?.flushGraphics()
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
    }
}
