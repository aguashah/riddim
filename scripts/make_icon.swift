// Renders the 1024×1024 app icon. Run: swift scripts/make_icon.swift && sips -z 1024 1024 Riddim/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
// A rhythm necklace (son clave: five bright beads on a ring of sixteen) around a chunky blue drum pad.
import AppKit

let size = 1024.0
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext
func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
let space = CGColorSpace(name: CGColorSpace.sRGB)!
ctx.setFillColor(c(0x000000)); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
let glow = CGGradient(colorsSpace: space, colors: [c(0x2F80FF, 0.45), c(0x2F80FF, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 512), startRadius: 0, endCenter: CGPoint(x: 512, y: 512), endRadius: 560, options: [])

let center = CGPoint(x: 512, y: 512)
let ring = 352.0
func pt(_ step: Int, _ r: Double) -> CGPoint {
    let a = Double(step) / 16 * 2 * .pi - .pi / 2
    // AppKit's y axis points up, so go clockwise by flipping.
    return CGPoint(x: center.x + cos(a) * r, y: center.y - sin(a) * r)
}
// Ring.
ctx.setStrokeColor(c(0x262B32)); ctx.setLineWidth(14)
ctx.strokeEllipse(in: CGRect(x: center.x - ring, y: center.y - ring, width: ring * 2, height: ring * 2))
let clave = [0, 3, 6, 10, 12]
// Clave polygon.
ctx.beginPath()
for (i, s) in clave.enumerated() { i == 0 ? ctx.move(to: pt(s, ring)) : ctx.addLine(to: pt(s, ring)) }
ctx.closePath()
ctx.setFillColor(c(0x2F80FF, 0.16)); ctx.setStrokeColor(c(0x8BBBFF, 0.55)); ctx.setLineWidth(10)
ctx.drawPath(using: .fillStroke)

// Pad: lip then face.
let pad = 190.0
ctx.setFillColor(c(0x1A56C4)); ctx.fillEllipse(in: CGRect(x: center.x - pad, y: center.y - pad - 26, width: pad * 2, height: pad * 2))
ctx.setFillColor(c(0x2F80FF)); ctx.fillEllipse(in: CGRect(x: center.x - pad, y: center.y - pad, width: pad * 2, height: pad * 2))
ctx.setStrokeColor(c(0xFFFFFF, 0.14)); ctx.setLineWidth(22)
ctx.strokeEllipse(in: CGRect(x: center.x - pad + 30, y: center.y - pad + 30, width: (pad - 30) * 2, height: (pad - 30) * 2))
ctx.setFillColor(c(0xFFFFFF, 0.2))
ctx.fillEllipse(in: CGRect(x: center.x - 110, y: center.y + 70, width: 190, height: 66))

// Beads.
for s in 0..<16 {
    let p = pt(s, ring)
    if clave.contains(s) {
        let r = 50.0
        ctx.setFillColor(c(0x1A56C4)); ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r - 12, width: r * 2, height: r * 2))
        ctx.setFillColor(s == 0 ? c(0xFFFFFF) : c(0x2F80FF)); ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    } else {
        let r = 16.0
        ctx.setFillColor(c(0x4D5560)); ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
}
img.unlockFocus()

let rep = NSBitmapImageRep(cgImage: img.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
rep.size = NSSize(width: size, height: size)
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Riddim/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
try! rep.representation(using: .png, properties: [:])!.write(to: out)
print("wrote", out.path)
