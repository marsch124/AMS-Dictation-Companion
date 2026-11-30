import AppKit
import CoreGraphics

// Draws the app icon: a white hand-drawn microphone with three short sound lines to its right, on flat calm
// blue #2860D9. 24-point grid, one 1.9 stroke, round ends, no fill, no gradient, opaque (TestFlight refuses transparency).
// The app icon is hand-drawn because Apple's licence does not allow SF Symbols in app icons.
// Run from the repo:  swift Tools/make-icon.swift
let blue = CGColor(red: 0x28 / 255.0, green: 0x60 / 255.0, blue: 0xD9 / 255.0, alpha: 1)
func heart(_ ctx: CGContext) {
    // the microphone: capsule, cradle, stem, foot
    let cap = CGMutablePath()
    cap.addRoundedRect(in: CGRect(x: 5.6, y: 3.2, width: 6.4, height: 10.8), cornerWidth: 3.2, cornerHeight: 3.2)
    ctx.addPath(cap); ctx.strokePath()
    let cradle = CGMutablePath()
    cradle.move(to: CGPoint(x: 3.4, y: 11.4))
    cradle.addCurve(to: CGPoint(x: 8.8, y: 17.6), control1: CGPoint(x: 3.4, y: 14.8), control2: CGPoint(x: 5.6, y: 17.6))
    cradle.addCurve(to: CGPoint(x: 14.2, y: 11.4), control1: CGPoint(x: 12.0, y: 17.6), control2: CGPoint(x: 14.2, y: 14.8))
    cradle.move(to: CGPoint(x: 8.8, y: 17.6)); cradle.addLine(to: CGPoint(x: 8.8, y: 20.6))
    cradle.move(to: CGPoint(x: 6.0, y: 20.6)); cradle.addLine(to: CGPoint(x: 11.6, y: 20.6))
    ctx.addPath(cradle); ctx.strokePath()
    // three sound lines of different height
    for (x, h) in [(17.0, 2.4), (19.4, 5.4), (21.8, 3.4)] as [(CGFloat, CGFloat)] {
        let l = CGMutablePath()
        l.move(to: CGPoint(x: x, y: 8.6 - h / 2)); l.addLine(to: CGPoint(x: x, y: 8.6 + h / 2))
        ctx.addPath(l); ctx.strokePath()
    }
}
/// `tile`: the part of the canvas the coloured tile fills (1 = edge to edge, for iPhone; the Mac tile is smaller and rounded).
func draw(size: Int, tile: CGFloat, rounded: Bool, alpha: Bool) -> CGImage {
    let cs = CGColorSpaceCreateDeviceRGB()
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    let side = CGFloat(size) * tile, inset = (CGFloat(size) - side) / 2
    let rect = CGRect(x: inset, y: inset, width: side, height: side)
    ctx.setFillColor(blue)
    if rounded { ctx.addPath(CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)); ctx.fillPath() } else { ctx.fill(rect) }
    let share: CGFloat = 0.66, s = side * share / 24, off = inset + (side - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off + s * 0.3)   // flip so the 24 grid reads top-down like an SVG; nudged to sit optically centred
    ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    heart(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
func write(_ img: CGImage, _ name: String) { try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name)) }
write(draw(size: 1024, tile: 1, rounded: false, alpha: false), "icon-1024.png")
for (name, px) in [("mac-16", 16), ("mac-16@2x", 32), ("mac-32", 32), ("mac-32@2x", 64), ("mac-128", 128), ("mac-128@2x", 256), ("mac-256", 256), ("mac-256@2x", 512), ("mac-512", 512), ("mac-512@2x", 1024)] {
    write(draw(size: px, tile: 0.805, rounded: true, alpha: true), name + ".png")
}
print("wrote icons to", dir.path)
