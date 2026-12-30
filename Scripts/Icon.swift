import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for side in [16, 32, 128, 256, 512] {
    for factor in 1...2 {
        let pixels = side * factor
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let scale = CGFloat(pixels) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
        let face = NSBezierPath(
            roundedRect: NSRect(x: 92, y: 92, width: 840, height: 840), xRadius: 196, yRadius: 196)
        NSGradient(
            starting: NSColor(red: 0.10, green: 0.11, blue: 0.32, alpha: 1),
            ending: NSColor(red: 0.19, green: 0.28, blue: 0.61, alpha: 1))!.draw(in: face, angle: 65)
        let ring = NSBezierPath()
        ring.appendArc(
            withCenter: NSPoint(x: 512, y: 488), radius: 276, startAngle: 212, endAngle: -32, clockwise: true)
        ring.lineWidth = 72
        ring.lineCapStyle = .round
        NSColor(red: 0.32, green: 0.95, blue: 0.86, alpha: 1).setStroke()
        ring.stroke()
        NSColor.white.setFill()
        for (x, h) in [(364, 110), (480, 205), (596, 310)] {
            NSBezierPath(roundedRect: NSRect(x: x, y: 292, width: 66, height: h), xRadius: 32, yRadius: 32).fill()
        }
        NSGraphicsContext.current = nil
        let file = "icon_\(side)x\(side)" + (factor == 2 ? "@2x" : "") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(file))
    }
}
