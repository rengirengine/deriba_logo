// Place the finished icon, unchanged, on a flat background for a GitHub social preview.
//   swift tools/social.swift icon.png out.png [bg-hex=F2EEE6] [icon-height=480] [width=1280] [height=640]
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
guard a.count >= 3 else {
    FileHandle.standardError.write("usage: social.swift icon.png out.png [bg-hex] [icon-height] [width] [height]\n".data(using: .utf8)!)
    exit(2)
}
let hex = a.count > 3 ? a[3] : "F2EEE6"
let side = a.count > 4 ? Int(a[4])! : 480
let W = a.count > 5 ? Int(a[5])! : 1280
let H = a.count > 6 ? Int(a[6])! : 640

guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil),
      let icon = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("cannot read \(a[1])") }

let v = UInt32(hex, radix: 16)!
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(colorSpace: sRGB, components: [CGFloat((v >> 16) & 255) / 255,
                                                        CGFloat((v >> 8) & 255) / 255,
                                                        CGFloat(v & 255) / 255, 1])!)
ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
ctx.interpolationQuality = .high
ctx.draw(icon, in: CGRect(x: (W - side) / 2, y: (H - side) / 2, width: side, height: side))

let out = ctx.makeImage()!
let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dst, out, nil)
guard CGImageDestinationFinalize(dst) else { fatalError("cannot write \(a[2])") }
