import Foundation
import CoreGraphics
import ImageIO
// usage: compare <render1024.png> <figma120.png> <out-noalpha.png>
// 1) writes the 1024 render as RGB PNG with no alpha channel
// 2) downsamples it to 120x120 and compares with Figma's own 120 render inside the rounded (rx 26.8) area
func load(_ p: String) -> CGImage { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }
func pixels(_ img: CGImage, _ w: Int, _ h: Int) -> [UInt8] {
  var buf = [UInt8](repeating: 0, count: w*h*4)
  let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.interpolationQuality = .high
  ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h)); return buf }
let a = CommandLine.arguments
let render = load(a[1]), figma = load(a[2])
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.draw(render, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
let out = ctx.makeImage()!
let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[3]) as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dst, out, nil); CGImageDestinationFinalize(dst)
let p1 = pixels(out, 120, 120), p2 = pixels(figma, 120, 120)
var sum = 0.0, n = 0, maxd = 0
let r = 26.8
for y in 0..<120 { for x in 0..<120 {
  let cx = Double(x)+0.5, cy = Double(y)+0.5
  let dx = max(r - cx, cx - (120 - r), 0), dy = max(r - cy, cy - (120 - r), 0)
  if dx*dx + dy*dy > (r-1.5)*(r-1.5) { continue } // inside the rounded shape, 1.5px away from its edge
  for c in 0..<3 { let d = abs(Int(p1[(y*120+x)*4+c]) - Int(p2[(y*120+x)*4+c])); sum += Double(d); maxd = max(maxd, d) }
  n += 1 } }
print("source alphaInfo=\(render.alphaInfo.rawValue) output alphaInfo=\(out.alphaInfo.rawValue) (5 = noneSkipLast)")
print(String(format: "pixels compared=%d meanAbsDiff/channel=%.3f maxDiff=%d (0-255)", n, sum/Double(n*3), maxd))
