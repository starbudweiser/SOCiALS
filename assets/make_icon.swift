// Dessine l'icône de SOCiALS (1024 × 1024) : carré arrondi à dégradé diagonal indigo, bulle blanche à trois points colorés.
// Usage : swift make_icon.swift sortie.png   (assets/make_icon.sh en tire SOCiALS.icns)
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "SOCiALS_1024.png"
let S: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
ctx.translateBy(x: 0, y: S); ctx.scaleBy(x: 1, y: -1)   // origine en haut à gauche

let body = CGRect(x: 96, y: 96, width: 832, height: 832)
let radius = body.width * 0.2237
let bodyPath = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)

// ombre douce sous le carré
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 26, color: NSColor.black.withAlphaComponent(0.32).cgColor)
ctx.addPath(bodyPath); ctx.setFillColor(NSColor(srgbRed: 0x4a / 255, green: 0x38 / 255, blue: 0xd4 / 255, alpha: 1).cgColor); ctx.fillPath()
ctx.restoreGState()

// dégradé diagonal
ctx.saveGState()
ctx.addPath(bodyPath); ctx.clip()
let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
    NSColor(srgbRed: 0x9a / 255, green: 0x86 / 255, blue: 1, alpha: 1).cgColor,
    NSColor(srgbRed: 0x4a / 255, green: 0x38 / 255, blue: 0xd4 / 255, alpha: 1).cgColor] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(g, start: CGPoint(x: body.minX, y: body.minY), end: CGPoint(x: body.maxX, y: body.maxY), options: [])
// reflet léger en haut
let hl = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [NSColor.white.withAlphaComponent(0.16).cgColor, NSColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(hl, start: CGPoint(x: body.midX, y: body.minY), end: CGPoint(x: body.midX, y: body.midY), options: [])
ctx.restoreGState()

// bulle (repère 64 × 64 de la maquette, posée comme dans l'icône HTML)
let k = body.width / 64
ctx.saveGState()
ctx.translateBy(x: body.minX + 12.4 * k, y: body.minY + 10.6 * k)
ctx.scaleBy(x: 0.62 * k, y: 0.62 * k)
let p = CGMutablePath()
p.move(to: CGPoint(x: 23, y: 8)); p.addLine(to: CGPoint(x: 41, y: 8))
p.addArc(tangent1End: CGPoint(x: 56, y: 8), tangent2End: CGPoint(x: 56, y: 23), radius: 15)
p.addLine(to: CGPoint(x: 56, y: 31))
p.addArc(tangent1End: CGPoint(x: 56, y: 46), tangent2End: CGPoint(x: 41, y: 46), radius: 15)
p.addLine(to: CGPoint(x: 32, y: 46)); p.addLine(to: CGPoint(x: 20, y: 57)); p.addLine(to: CGPoint(x: 20, y: 46)); p.addLine(to: CGPoint(x: 23, y: 46))
p.addArc(tangent1End: CGPoint(x: 8, y: 46), tangent2End: CGPoint(x: 8, y: 31), radius: 15)
p.addLine(to: CGPoint(x: 8, y: 23))
p.addArc(tangent1End: CGPoint(x: 8, y: 8), tangent2End: CGPoint(x: 23, y: 8), radius: 15)
p.closeSubpath()
ctx.setShadow(offset: CGSize(width: 0, height: -2.4), blur: 5, color: NSColor.black.withAlphaComponent(0.22).cgColor)
ctx.addPath(p); ctx.setFillColor(NSColor.white.cgColor); ctx.fillPath()
ctx.setShadow(offset: .zero, blur: 0, color: nil)
for (x, c) in [(22.0, "#25d366"), (32.0, "#2aabee"), (42.0, "#ff5c87")] {
    let v = UInt32(c.dropFirst(), radix: 16)!
    ctx.setFillColor(NSColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1).cgColor)
    ctx.fillEllipse(in: CGRect(x: x - 3.9, y: 27 - 3.9, width: 7.8, height: 7.8))
}
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("OK : \(out)")
