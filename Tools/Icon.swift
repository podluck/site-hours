// Original Site Hours app icon. Vector artwork drawn with AppKit at each size.
import AppKit

let dir = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("SiteHours.iconset")
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
let ocean = NSColor(white: 0.92, alpha: 1)
let sky = NSColor.white
let skyArc = NSColor(srgbRed: 0.46, green: 0.78, blue: 0.97, alpha: 1)
let ink = NSColor(srgbRed: 0.21, green: 0.40, blue: 0.82, alpha: 1)
for size in [16,32,128,256,512] {
    for zoom in [1,2] {
        let n = size * zoom
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: image)!
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: CGFloat(n)/1024, y: CGFloat(n)/1024)
        let base = NSBezierPath(roundedRect: NSRect(x: 100,y: 100,width: 824,height: 824), xRadius: 184,yRadius: 184)
        context.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowOffset = .init(width: 0,height: -13)
        shadow.shadowBlurRadius = 23
        shadow.shadowColor = .black.withAlphaComponent(0.28)
        shadow.set()
        ocean.setFill()
        base.fill()
        context.restoreGraphicsState()
        NSGradient(starting: ocean, ending: sky)!.draw(in: base, angle: 76)
        NSColor.white.withAlphaComponent(0.32).setStroke()
        base.lineWidth = 5
        base.stroke()
        let center = NSPoint(x:512,y:512)
        for (start,end,color) in [(109.0,336.0,ink),(1.0,85.0,skyArc)] {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: 276, startAngle: start, endAngle: end)
            arc.lineCapStyle = .round
            arc.lineWidth = 67
            color.setStroke()
            arc.stroke()
        }
        let hand = NSBezierPath()
        hand.move(to: NSPoint(x:512,y:686))
        hand.line(to: center)
        hand.line(to: NSPoint(x:633,y:431))
        hand.lineWidth = 68
        hand.lineCapStyle = .round
        hand.lineJoinStyle = .round
        ink.setStroke()
        hand.stroke()
        context.flushGraphics()
        NSGraphicsContext.current = nil
        let name = "icon_\(size)x\(size)" + (zoom == 2 ? "@2x" : "") + ".png"
        try image.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
    }
}
