// Image steps for tools/export.sh and tools/export_generic.py (no dependencies). All pictures are square.
//
//   compose shrink in.png out.png SIZE [CANVAS]
//       A picture, averaged down; in the middle of a larger transparent canvas if one is given.
//
//   compose svg in.svg out.png SIZE [out.png SIZE ...]
//       A drawing made of plain shapes, on a transparent ground.
//
//   compose tile lit.png cover.svg out.png SIZE key=value... [-- out.png SIZE key=value... ...]
//       The drawing on another tile, or on none. lit.png: Icon Composer's render of it on a plain black tile; cover.svg: its outline, which cuts it out.
//       shape=squircle|circle|square|none  tile=0.875 (side, fraction of the picture; the drawing keeps its place in the tile, also where shape=none leaves that out)
//       bg=#rrggbb,#rrggbb  span=0.0977,0.9023 (where the gradient starts and ends, fractions of the tile, top down)
import AppKit
import ImageIO
import UniformTypeIdentifiers

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
func die(_ s: String) -> Never { FileHandle.standardError.write((s + "\n").data(using: .utf8)!); exit(1) }

/// premultiplied 16-bit pixels, side x side: Icon Composer's engine writes 16 bits, and at 8 its soft gradients would already be steps
struct Pixels { let side: Int; var rgba: [UInt16] }

/// what `draw` paints on a transparent canvas, y up
func painted(_ side: Int, _ draw: (CGContext) -> Void) -> Pixels {
    var buffer = [UInt16](repeating: 0, count: side * side * 4)
    buffer.withUnsafeMutableBytes { b in
        draw(CGContext(data: b.baseAddress, width: side, height: side, bitsPerComponent: 16, bytesPerRow: side * 8, space: sRGB,
                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder16Little.rawValue)!)
    }
    return Pixels(side: side, rgba: buffer)
}

func read(_ path: String) -> Pixels {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
          img.width == img.height else { die("cannot read a square picture from \(path)") }
    return painted(img.width) { $0.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.width)) }
}

func read(svg path: String, _ side: Int) -> Pixels {
    guard let img = NSImage(contentsOfFile: path) else { die("cannot read \(path)") }
    return painted(side) {
        NSGraphicsContext.current = NSGraphicsContext(cgContext: $0, flipped: false)
        img.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
    }
}

/// The picture, `w` px wide, in the middle of a canvas of n x n px: each new pixel is the mean of the area under it, in full precision (0...255, premultiplied).
/// Sharper filters ring, which shows as a halo round every edge of a small icon.
func averaged(_ p: Pixels, _ n: Int, w: Double) -> [Float] {
    let W = p.side, scale = Double(W) / w, start = (Double(n) - w) / 2
    // the pixels under each new one, across or down, and their shares in it
    let under = (0..<n).map { t -> (first: Int, shares: [Float]) in
        let lo = max(0, (Double(t) - start) * scale), hi = min(Double(W), (Double(t + 1) - start) * scale), first = Int(lo)
        guard hi > lo else { return (0, []) }
        return (first, (first..<min(W, max(first + 1, Int(hi.rounded(.up))))).map { Float((min(hi, Double($0 + 1)) - max(lo, Double($0))) / scale) })
    }
    var out = [Float](repeating: 0, count: n * n * 4)
    out.withUnsafeMutableBufferPointer { o in
        p.rgba.withUnsafeBufferPointer { s in
            DispatchQueue.concurrentPerform(iterations: n) { ty in
                var line = [Float](repeating: 0, count: W * 4)
                line.withUnsafeMutableBufferPointer { l in
                    for (j, share) in under[ty].shares.enumerated() {
                        let from = (under[ty].first + j) * W * 4
                        for i in 0..<(W * 4) { l[i] += share / 257 * Float(s[from + i]) }
                    }
                    for (tx, u) in under.enumerated() {
                        for (j, share) in u.shares.enumerated() {
                            for k in 0..<4 { o[(ty * n + tx) * 4 + k] += share * l[(u.first + j) * 4 + k] }
                        }
                    }
                }
            }
        }
    }
    return out
}

/// 64 evenly spread steps from 0 up to 1 for each 8 x 8 px (a Bayer matrix). Random noise would hide bands as well, but it doubles the size of the files.
let steps: [Float] = (0..<64).map { i in
    let x = i % 8, y = i / 8
    return Float((0..<3).reduce(0) { $0 | (((x ^ y) >> $1 & 1) << (5 - 2 * $1)) | ((y >> $1 & 1) << (4 - 2 * $1)) }) / 64
}

/// Writes 8-bit colours. What plain rounding would drop decides how many pixels of an area get the next higher value: rounding alone turns a soft gradient into bands.
func save(_ f: [Float], _ n: Int, _ path: String) {
    var out = [UInt8](repeating: 0, count: n * n * 4)
    for y in 0..<n {
        for x in 0..<n {
            let o = (y * n + x) * 4, alpha = f[o + 3]
            guard alpha >= 0.5 else { continue }
            for k in 0..<3 { out[o + k] = UInt8(max(0, min(255, (f[o + k] / alpha * 255 + 0.004 + steps[y % 8 * 8 + x % 8]).rounded(.down)))) }
            out[o + 3] = UInt8(min(255, alpha.rounded()))
        }
    }
    let img = CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: sRGB, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                      provider: CGDataProvider(data: Data(out) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let dst = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { die("cannot write \(path)") }
    CGImageDestinationAddImage(dst, img, nil)
    guard CGImageDestinationFinalize(dst) else { die("cannot write \(path)") }
}

/// how much of each pixel the shape covers, 0...1. The squircle is a superellipse with exponent 5
func coverage(_ shape: String, _ n: Int, side: Double) -> [Float] {
    let fine = 8, r = side / 2 * Double(fine), c = Double(n * fine) / 2
    let p = painted(n * fine) { ctx in
        switch shape {
        case "circle": ctx.addEllipse(in: CGRect(x: c - r, y: c - r, width: 2 * r, height: 2 * r))
        case "square": ctx.addRect(CGRect(x: c - r, y: c - r, width: 2 * r, height: 2 * r))
        default:
            ctx.addLines(between: (0..<1440).map { i in
                let t = Double.pi * Double(i) / 720, u = cos(t), v = sin(t)
                return CGPoint(x: c + r * (u < 0 ? -1 : 1) * pow(abs(u), 2 / 5), y: c + r * (v < 0 ? -1 : 1) * pow(abs(v), 2 / 5))
            })
        }
        ctx.fillPath()
    }
    let a = averaged(p, n, w: Double(n))
    return (0..<(n * n)).map { a[$0 * 4 + 3] / 255 }
}

func tile(_ a: [String]) {
    var art = read(a[0])
    let cover = read(svg: a[1], art.side)
    for i in 0..<(art.side * art.side) {
        let A = cover.rgba[i * 4 + 3]
        for k in 0..<3 { art.rgba[i * 4 + k] = min(art.rgba[i * 4 + k], A) }
        art.rgba[i * 4 + 3] = A
    }
    for job in a.dropFirst(2).split(separator: "--").map(Array.init) {
        guard job.count >= 2, let n = Int(job[1]) else { die("tile: needs out.png SIZE") }
        var opt = ["shape": "none", "tile": "1", "span": "0,1", "bg": "#000000,#000000"]
        for kv in job.dropFirst(2) {
            let parts = kv.split(separator: "=", maxSplits: 1).map(String.init)
            opt[parts[0]] = parts[1]
        }
        let side = Double(opt["tile"]!)! * Double(n), off = (Double(n) - side) / 2, span = opt["span"]!.split(separator: ",").map { Double($0)! }
        var out = averaged(art, n, w: side)
        if opt["shape"] != "none" {
            let shape = coverage(opt["shape"]!, n, side: side)
            let ends = opt["bg"]!.split(separator: ",").map { h -> [Double] in
                let v = Int(h.dropFirst(), radix: 16)!
                return [Double(v >> 16), Double(v >> 8 & 255), Double(v & 255)]
            }
            for y in 0..<n {
                let t = max(0, min(1, ((Double(y) + 0.5 - off) / side - span[0]) / (span[1] - span[0])))
                let ground = (0..<3).map { Float(ends[0][$0] + (ends[1][$0] - ends[0][$0]) * t) } + [255]
                for x in 0..<n {
                    let i = y * n + x, open = 1 - out[i * 4 + 3] / 255
                    for k in 0..<4 { out[i * 4 + k] = shape[i] * (out[i * 4 + k] + open * ground[k]) }
                }
            }
        }
        save(out, n, job[0])
    }
}

let argv = Array(CommandLine.arguments.dropFirst())
switch argv.first {
case "shrink" where argv.count >= 4: let n = Int(argv[argv.count - 1])!; save(averaged(read(argv[1]), n, w: Double(argv[3])!), n, argv[2])
case "svg" where argv.count >= 4:
    for i in stride(from: 2, to: argv.count - 1, by: 2) {
        let n = Int(argv[i + 1])!
        save(averaged(read(svg: argv[1], n * max(1, 4096 / n)), n, w: Double(n)), n, argv[i])
    }
case "tile" where argv.count >= 5: tile(Array(argv.dropFirst()))
default: die("usage: compose shrink|svg|tile ...")
}
