// Draws the Zapret2Mac app icon: a green planet with a white "Z", a Saturn-like ring,
// and badges of unblocked services (video, chat, web, photo) riding on the ring.
// Usage: swift make-icon.swift <out.png> [size]
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
let space = CGColorSpaceCreateDeviceRGB()
func gradient(_ colors: [CGColor], _ locs: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locs)!
}

// ---- macOS icon shape (824 px rounded square inside 1024 canvas)
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)

// soft drop shadow under the tile
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.35))
ctx.addPath(tilePath); ctx.setFillColor(rgb(0x0B0E24)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()

// ---- deep space background
ctx.drawLinearGradient(gradient([rgb(0x24296A), rgb(0x10133A), rgb(0x070918)], [0, 0.55, 1]),
                       start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
let C = CGPoint(x: 512, y: 520)            // planet centre
ctx.drawRadialGradient(gradient([rgb(0x2EE68A, 0.28), rgb(0x2EE68A, 0)], [0, 1]),
                       startCenter: C, startRadius: 0, endCenter: C, endRadius: 420, options: [])

// stars (fixed pseudo-random, so the icon is always the same)
var seed: UInt64 = 20261205
func rnd() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1) }
for _ in 0..<70 {
    let p = CGPoint(x: 110 + rnd() * 804, y: 110 + rnd() * 804)
    if hypot(p.x - C.x, p.y - C.y) < 300 { continue }
    let r = 1.2 + rnd() * 2.6
    ctx.setFillColor(rgb(0xFFFFFF, 0.35 + rnd() * 0.55))
    ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
}

// ---- ring geometry (tilted ellipse)
let RX: CGFloat = 335, RY: CGFloat = 150, tilt: CGFloat = -0.26   // radians
func ringPoint(_ t: CGFloat) -> CGPoint {
    let x = RX * cos(t), y = RY * sin(t)
    return CGPoint(x: C.x + x * cos(tilt) - y * sin(tilt), y: C.y + x * sin(tilt) + y * cos(tilt))
}
func drawRing(front: Bool) {
    ctx.saveGState()
    ctx.translateBy(x: C.x, y: C.y); ctx.rotate(by: tilt)
    // front half = lower half in the ring's own frame
    ctx.clip(to: front ? CGRect(x: -600, y: -600, width: 1200, height: 600) : CGRect(x: -600, y: 0, width: 1200, height: 600))
    let rect = CGRect(x: -RX, y: -RY, width: 2 * RX, height: 2 * RY)
    for (w, col) in [(CGFloat(46), rgb(0x9FD8FF, 0.20)), (30, rgb(0xC9ECFF, 0.55)), (12, rgb(0xFFFFFF, 0.85))] {
        ctx.setLineWidth(w); ctx.setStrokeColor(col); ctx.strokeEllipse(in: rect)
    }
    ctx.restoreGState()
}

// ---- badges
enum Glyph { case play, chat, globe, game }
func badge(_ t: CGFloat, _ glyph: Glyph, _ c1: UInt32, _ c2: UInt32, r: CGFloat = 60) {
    let p = ringPoint(t)
    let box = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: rgb(0x000000, 0.45))
    ctx.setFillColor(rgb(0xFFFFFF)); ctx.fillEllipse(in: box.insetBy(dx: -9, dy: -9))
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addEllipse(in: box); ctx.clip()
    ctx.drawLinearGradient(gradient([rgb(c1), rgb(c2)], [0, 1]),
                           start: CGPoint(x: p.x, y: p.y + r), end: CGPoint(x: p.x, y: p.y - r), options: [])
    ctx.restoreGState()
    ctx.saveGState()
    ctx.translateBy(x: p.x, y: p.y)
    ctx.setFillColor(rgb(0xFFFFFF)); ctx.setStrokeColor(rgb(0xFFFFFF))
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    switch glyph {
    case .play:      // rounded "play" button
        let tri = CGMutablePath()
        tri.move(to: CGPoint(x: -18, y: 28)); tri.addLine(to: CGPoint(x: 32, y: 0)); tri.addLine(to: CGPoint(x: -18, y: -28)); tri.closeSubpath()
        ctx.addPath(tri); ctx.setLineWidth(12); ctx.drawPath(using: .fillStroke)
    case .chat:      // friendly game-chat face
        let body = CGPath(roundedRect: CGRect(x: -38, y: -24, width: 76, height: 50), cornerWidth: 24, cornerHeight: 24, transform: nil)
        ctx.addPath(body); ctx.fillPath()
        ctx.fillEllipse(in: CGRect(x: -34, y: 12, width: 18, height: 22)); ctx.fillEllipse(in: CGRect(x: 16, y: 12, width: 18, height: 22))
        ctx.setFillColor(rgb(c1))
        ctx.fillEllipse(in: CGRect(x: -20, y: -6, width: 13, height: 16)); ctx.fillEllipse(in: CGRect(x: 7, y: -6, width: 13, height: 16))
    case .globe:     // web
        ctx.setLineWidth(7)
        ctx.strokeEllipse(in: CGRect(x: -36, y: -36, width: 72, height: 72))
        ctx.strokeEllipse(in: CGRect(x: -15, y: -36, width: 30, height: 72))
        ctx.move(to: CGPoint(x: -36, y: 0)); ctx.addLine(to: CGPoint(x: 36, y: 0))
        ctx.move(to: CGPoint(x: -31, y: 17)); ctx.addLine(to: CGPoint(x: 31, y: 17))
        ctx.move(to: CGPoint(x: -31, y: -17)); ctx.addLine(to: CGPoint(x: 31, y: -17))
        ctx.strokePath()
    case .game:      // games: simple gamepad
        let pad = CGPath(roundedRect: CGRect(x: -40, y: -22, width: 80, height: 44), cornerWidth: 22, cornerHeight: 22, transform: nil)
        ctx.addPath(pad); ctx.fillPath()
        ctx.setFillColor(rgb(c2))
        ctx.fill(CGRect(x: -27, y: -3, width: 22, height: 7)); ctx.fill(CGRect(x: -19.5, y: -11, width: 7, height: 22))
        ctx.fillEllipse(in: CGRect(x: 12, y: 2, width: 10, height: 10)); ctx.fillEllipse(in: CGRect(x: 22, y: -9, width: 10, height: 10))
    }
    ctx.restoreGState()
}

// ---- back of the ring, badge behind the planet
drawRing(front: false)

// ---- planet
let PR: CGFloat = 228
let planet = CGRect(x: C.x - PR, y: C.y - PR, width: 2 * PR, height: 2 * PR)
ctx.saveGState()
ctx.setShadow(offset: .zero, blur: 50, color: rgb(0x2EE68A, 0.55))
ctx.setFillColor(rgb(0x18A757)); ctx.fillEllipse(in: planet)
ctx.restoreGState()
ctx.saveGState()
ctx.addEllipse(in: planet); ctx.clip()
let hi = CGPoint(x: C.x - 80, y: C.y + 95)
ctx.drawRadialGradient(gradient([rgb(0x8BFFC0), rgb(0x2BD37A), rgb(0x119A4E), rgb(0x06552A)], [0, 0.35, 0.75, 1]),
                       startCenter: hi, startRadius: 0, endCenter: C, endRadius: PR + 20, options: [.drawsAfterEndLocation])
// soft bands, like a gas giant
for (dy, a) in [(CGFloat(-120), 0.10), (-40, 0.07), (60, 0.06), (150, 0.08)] {
    ctx.setFillColor(rgb(0xFFFFFF, CGFloat(a)))
    ctx.fill(CGRect(x: C.x - PR, y: C.y + dy, width: 2 * PR, height: 22))
}
// ring shadow on the planet
ctx.saveGState()
ctx.translateBy(x: C.x, y: C.y); ctx.rotate(by: tilt)
ctx.setStrokeColor(rgb(0x000000, 0.22)); ctx.setLineWidth(26)
ctx.strokeEllipse(in: CGRect(x: -RX + 10, y: -RY - 26, width: 2 * RX - 20, height: 2 * RY))
ctx.restoreGState()
ctx.restoreGState()

// ---- the Z
let font = NSFont.systemFont(ofSize: 280, weight: .black)
let shadow = NSShadow(); shadow.shadowColor = NSColor(white: 0, alpha: 0.35); shadow.shadowBlurRadius = 18; shadow.shadowOffset = NSSize(width: 0, height: -8)
let z = NSAttributedString(string: "Z", attributes: [.font: font, .foregroundColor: NSColor.white, .shadow: shadow])
let zs = z.size()
z.draw(at: NSPoint(x: C.x - zs.width / 2, y: C.y - zs.height / 2 + 40))

// ---- front of the ring and its badges
drawRing(front: true)
badge(3.00, .play, 0xFF4B4B, 0xD90F0F)
badge(4.20, .chat, 0x7B86FF, 0x4C55E0)
badge(5.30, .game, 0xFFB340, 0xF07A10)
badge(0.10, .globe, 0x3FB6FF, 0x1478E0)

ctx.restoreGState()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
