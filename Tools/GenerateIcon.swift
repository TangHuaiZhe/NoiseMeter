import AppKit

let destination = CommandLine.arguments[1]
let size = 1024
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                             bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false,
                             isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
NSColor(red: 0.035, green: 0.055, blue: 0.075, alpha: 1).setFill()
NSBezierPath(rect: NSRect(x: 0, y: 0, width: size, height: size)).fill()
let ring = NSBezierPath()
ring.appendArc(withCenter: NSPoint(x: 512, y: 512), radius: 340,
               startAngle: -45, endAngle: 225, clockwise: false)
ring.lineWidth = 48
ring.lineCapStyle = .round
NSColor(red: 0.35, green: 0.94, blue: 0.78, alpha: 1).setStroke()
ring.stroke()
for (index, height) in [100.0, 220, 340, 220, 100].enumerated() {
    let bar = NSBezierPath(roundedRect: NSRect(x: 326 + Double(index) * 78, y: 512 - height / 2,
                                             width: 60, height: height), xRadius: 30, yRadius: 30)
    NSColor.white.setFill()
    bar.fill()
}
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: destination))
