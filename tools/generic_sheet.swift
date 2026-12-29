// Preview of the Android and Linux/BSD copies as they will be seen:
// the adaptive icon under several launcher masks, the themed (monochrome) icon,
// the legacy icons, and every hicolor size at 1:1 on a light and a dark panel.
//   swift tools/generic_sheet.swift <project-dir> out.png
import AppKit

let a = CommandLine.arguments
let root = URL(fileURLWithPath: a.count > 1 ? a[1] : ".")
let outPath = a.count > 2 ? a[2] : root.appendingPathComponent("preview/generic-overview.png").path

func img(_ rel: String) -> NSImage {
    guard let i = NSImage(contentsOf: root.appendingPathComponent(rel)) else { fatalError("missing \(rel)") }
    return i
}
func col(_ h: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}

// the background drawable, read back from the XML the exporter wrote
let bgXML = try! String(contentsOf: root.appendingPathComponent("android/res/drawable/ic_launcher_background.xml"), encoding: .utf8)
func attr(_ n: String) -> String {
    let r = bgXML.range(of: "android:\(n)=\"")!
    return String(bgXML[r.upperBound...].prefix { $0 != "\"" })
}
let gy0 = CGFloat(Double(attr("startY"))!), gy1 = CGFloat(Double(attr("endY"))!)
let gc0 = col(UInt32(attr("startColor").dropFirst(3), radix: 16)!), gc1 = col(UInt32(attr("endColor").dropFirst(3), radix: 16)!)

let W = 1400, H = 1250
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.saveGraphicsState()
let gctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = gctx
gctx.imageInterpolation = .high
let cg = gctx.cgContext
// y down, like a page
cg.translateBy(x: 0, y: CGFloat(H)); cg.scaleBy(x: 1, y: -1)
func flipped(_ body: () -> Void) {
    // NSImage and text draw upright in a flipped context only with respectFlipped / flipped graphics context
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
    body()
}
col(0xECEFF1).setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()

let label: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: col(0x263238)]
let small: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12, weight: .regular), .foregroundColor: col(0x546E7A)]
func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ at: [NSAttributedString.Key: Any] = label) {
    flipped { (s as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: at) }
}
func draw(_ i: NSImage, _ r: NSRect) {
    flipped { i.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue]) }
}

// ── adaptive icon under launcher masks ──
let fg = img("android/res/mipmap-xxxhdpi/ic_launcher_foreground.png")
let mono = img("android/res/mipmap-xxxhdpi/ic_launcher_monochrome.png")
let S: CGFloat = 176                       // shown size of the 72 dp visible area
func adaptive(_ x: CGFloat, _ y: CGFloat, _ mask: CGPath, themed: (NSColor, NSColor)? = nil) {
    cg.saveGState()
    cg.translateBy(x: x, y: y)
    cg.addPath(mask); cg.clip()
    let k = S / 72, full = 108 * k, o = -18 * k      // the 108 dp canvas, its middle 72 dp at the origin
    if let (back, ink) = themed {
        back.setFill(); NSRect(x: 0, y: 0, width: S, height: S).fill()
        // tint the monochrome layer: its alpha, filled with the ink colour
        cg.beginTransparencyLayer(auxiliaryInfo: nil)
        draw(mono, NSRect(x: o, y: o, width: full, height: full))
        cg.setBlendMode(.sourceIn); ink.setFill(); cg.fill(CGRect(x: o, y: o, width: full, height: full))
        cg.endTransparencyLayer()
    } else {
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [gc0.cgColor, gc1.cgColor] as CFArray, locations: [0, 1])!
        cg.drawLinearGradient(g, start: CGPoint(x: 0, y: o + gy0 * k), end: CGPoint(x: 0, y: o + gy1 * k),
                              options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        draw(fg, NSRect(x: o, y: o, width: full, height: full))
    }
    cg.restoreGState()
}
let r = CGRect(x: 0, y: 0, width: S, height: S)
func squircle(_ n: CGFloat) -> CGPath {
    let p = CGMutablePath()
    for i in 0..<720 {
        let t = 2 * CGFloat.pi * CGFloat(i) / 720, c = cos(t), s = sin(t)
        let pt = CGPoint(x: S / 2 + S / 2 * (c < 0 ? -1 : 1) * pow(abs(c), 2 / n), y: S / 2 + S / 2 * (s < 0 ? -1 : 1) * pow(abs(s), 2 / n))
        i == 0 ? p.move(to: pt) : p.addLine(to: pt)
    }
    p.closeSubpath(); return p
}
let teardrop: CGPath = {
    let p = CGMutablePath(), h = S / 2
    p.move(to: CGPoint(x: S, y: h)); p.addLine(to: CGPoint(x: S, y: S - 12)); p.addQuadCurve(to: CGPoint(x: S - 12, y: S), control: CGPoint(x: S, y: S))
    p.addLine(to: CGPoint(x: h, y: S)); p.addArc(center: CGPoint(x: h, y: h), radius: h, startAngle: .pi / 2, endAngle: 2 * .pi, clockwise: false)
    p.closeSubpath(); return p
}()
let masks: [(String, CGPath)] = [("circle", CGPath(ellipseIn: r, transform: nil)), ("squircle", squircle(4)),
                                  ("rounded square", CGPath(roundedRect: r, cornerWidth: S * 0.16, cornerHeight: S * 0.16, transform: nil)),
                                  ("teardrop", teardrop)]
text("Android adaptive icon — launcher masks", 40, 28)
for (i, m) in masks.enumerated() {
    let x = 40 + CGFloat(i) * (S + 34)
    adaptive(x, 60, m.1)
    text(m.0, x, 60 + S + 8, small)
}
text("Themed icons (Android 13+, monochrome layer)", 40, 290)
let themes: [(NSColor, NSColor)] = [(col(0xE8E3DA), col(0x2B2D34)), (col(0x2B2D34), col(0xE8E3DA))]
for (i, t) in themes.enumerated() {
    adaptive(40 + CGFloat(i) * (S + 34), 322, CGPath(ellipseIn: r, transform: nil), themed: t)
}

// ── legacy and Play Store ──
let rx: CGFloat = 900
text("Legacy (Android 7 and older)", rx, 28)
draw(img("android/res/mipmap-xxxhdpi/ic_launcher.png"), NSRect(x: rx, y: 60, width: 192, height: 192))
draw(img("android/res/mipmap-xxxhdpi/ic_launcher_round.png"), NSRect(x: rx + 220, y: 60, width: 192, height: 192))
text("ic_launcher", rx, 260, small); text("ic_launcher_round", rx + 220, 260, small)
text("Google Play 512 px (Play rounds the corners)", rx, 290)
cg.saveGState()
cg.addPath(CGPath(roundedRect: CGRect(x: rx, y: 322, width: S, height: S), cornerWidth: S * 0.2, cornerHeight: S * 0.2, transform: nil)); cg.clip()
draw(img("android/play-store-512.png"), NSRect(x: rx, y: 322, width: S, height: S))
cg.restoreGState()

// ── Linux / BSD hicolor sizes at 1:1 ──
let sizes = [16, 22, 24, 32, 48, 64, 96, 128, 256]
for (j, panel) in [(col(0xF6F5F4), col(0x241F31), "on a light panel"), (col(0x242424), col(0xFFFFFF), "on a dark panel")].enumerated() {
    let y0 = CGFloat(560 + j * 340)
    text("Linux / BSD hicolor, actual pixels — \(panel.2)", 40, y0)
    panel.0.setFill(); NSRect(x: 40, y: y0 + 30, width: CGFloat(W - 80), height: 290).fill()
    var x: CGFloat = 64
    for s in sizes {
        let i = img("linux-bsd/hicolor/\(s)x\(s)/apps/deriba.png")
        let cs = CGFloat(s)
        flipped { i.draw(in: NSRect(x: x, y: y0 + 30 + (290 - cs) / 2 - 8, width: cs, height: cs), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.none.rawValue]) }
        text("\(s)", x + cs / 2 - 8, y0 + 30 + 290 - 20, [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: panel.1.withAlphaComponent(0.6)])
        x += cs + 40
    }
}
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: outPath))
print("wrote \(outPath)")
