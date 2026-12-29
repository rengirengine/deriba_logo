// Lay PNGs out on a labelled contact sheet.
//   swift tools/sheet.swift out.png columns cell-size label=path [label=path ...]
import AppKit

let a = CommandLine.arguments
guard a.count >= 5, let cols = Int(a[2]), let cell = Int(a[3]) else {
    FileHandle.standardError.write("usage: sheet.swift out.png columns cell-size label=path ...\n".data(using: .utf8)!)
    exit(2)
}
let items = a[4...].map { s -> (String, String) in
    let p = s.split(separator: "=", maxSplits: 1).map(String.init)
    return (p[0], p[1])
}
let pad = 18, labelH = 30
let rows = (items.count + cols - 1) / cols
let W = cols * (cell + pad) + pad, H = rows * (cell + labelH + pad) + pad
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(calibratedRed: 0.42, green: 0.45, blue: 0.50, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: W, height: H).fill()
let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white]
for (i, item) in items.enumerated() {
    let x = pad + (i % cols) * (cell + pad)
    let top = pad + (i / cols) * (cell + labelH + pad)
    let y = H - top - cell
    if let img = NSImage(contentsOfFile: item.1) {
        img.draw(in: NSRect(x: x, y: y, width: cell, height: cell), from: .zero, operation: .sourceOver, fraction: 1)
    }
    (item.0 as NSString).draw(at: NSPoint(x: x, y: y - labelH + 6), withAttributes: attrs)
}
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
