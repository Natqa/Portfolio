// Custom Roles case: looped 3-step animation of the full Edit role shot, no zoom.
// A (879:240172) all off, Reset + Save disabled → click AI assistant → B (973:149448) Automated actions enabled,
// Reset + Save active → click Automated actions → C (975:149524) it turns on → click Reset → back to A.
// The last frame equals the first, so the video loops seamlessly.
// Inputs (1x exports, 1600×1200): state-a.png, state-b.png, state-c.png.
// Build: swiftc -O tools/roles-ai-steps.swift -o x && ./x <dir with pngs> assets/roles-ai-steps.mp4 poster.png
import AVFoundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Foundation

let dir = CommandLine.arguments[1]
let out = URL(fileURLWithPath: CommandLine.arguments[2])
let posterPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
let W = 1600, H = 1200, FPS = 30

func load(_ n: String) -> CGImage { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(dir)/\(n).png") as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }
let stA = load("state-a"), stB = load("state-b"), stC = load("state-c")

func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a) }
let INK = rgb(0x0f0f0f), WHITE = rgb(0xffffff)
func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4*t*t*t : 1 - pow(-2*t + 2, 3)/2 }
func prog(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a)/(b - a)) }
func lerp(_ a: CGFloat, _ b: CGFloat, _ k: Double) -> CGFloat { a + (b - a) * CGFloat(k) }
func lerpP(_ a: CGPoint, _ b: CGPoint, _ k: Double) -> CGPoint { CGPoint(x: lerp(a.x, b.x, k), y: lerp(a.y, b.y, k)) }
func drawImg(_ c: CGContext, _ im: CGImage, alpha: CGFloat = 1) {
  c.saveGState(); c.setAlpha(alpha); c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)
  c.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H)); c.restoreGState()
}
func cursor(_ c: CGContext, _ p: CGPoint, press: Double) {
  if press > 0 && press < 1 {
    let r = 6 + 22 * CGFloat(ease(press))
    c.setFillColor(rgb(0x0f0f0f, 0.10 * CGFloat(1 - press))); c.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2*r, height: 2*r))
  }
  let s: CGFloat = (press > 0 && press < 0.35) ? 1.28 : 1.42
  let pts: [(CGFloat, CGFloat)] = [(0,0),(0,21),(5.2,16),(8.8,24),(12,22.6),(8.5,14.9),(15.2,14.9)]
  let path = CGMutablePath(); for (i, q) in pts.enumerated() { let pt = CGPoint(x: p.x + q.0*s, y: p.y + q.1*s); i == 0 ? path.move(to: pt) : path.addLine(to: pt) }; path.closeSubpath()
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 2), blur: 5, color: rgb(0x000000, 0.28)); c.addPath(path); c.setFillColor(INK); c.fillPath(); c.restoreGState()
  c.addPath(path); c.setStrokeColor(WHITE); c.setLineWidth(1.9); c.setLineJoin(.round); c.strokePath()
}

// ---- geometry (cursor tips, top-left, from Figma 879:240172) ----
let t1 = CGPoint(x: 984, y: 658)      // AI assistant toggle (966,647 32×20)
let t2 = CGPoint(x: 984, y: 738)      // Automated actions toggle (966,727 32×20)
let reset = CGPoint(x: 884, y: 1010)  // Reset button (842,989 80×40)
let rest = CGPoint(x: 1180, y: 820)   // page background right of the card

// ---- timeline (seconds) ----
let M1 = (0.8, 1.6), P1 = 1.65, AB = (1.75, 2.0)
let M2 = (2.6, 3.1), P2 = 3.15, BC = (3.25, 3.5)
let M3 = (4.6, 5.4), P3 = 5.45, CA = (5.55, 5.8)
let M4 = (6.4, 7.2)
let TOTAL = 7.8

func drawFrame(_ c: CGContext, _ t: Double) {
  // state layering: A → B → C → A
  if t < CA.0 { drawImg(c, stA); let ab = prog(t, AB.0, AB.1); if ab > 0 { drawImg(c, stB, alpha: CGFloat(ab)) }
    let bc = prog(t, BC.0, BC.1); if bc > 0 { drawImg(c, stC, alpha: CGFloat(bc)) } }
  else { drawImg(c, stC); let ca = prog(t, CA.0, CA.1); if ca > 0 { drawImg(c, stA, alpha: CGFloat(ca)) } }
  var p = rest
  if t < M2.0 { p = lerpP(rest, t1, prog(t, M1.0, M1.1)) }
  else if t < M3.0 { p = lerpP(t1, t2, prog(t, M2.0, M2.1)) }
  else if t < M4.0 { p = lerpP(t2, reset, prog(t, M3.0, M3.1)) }
  else { p = lerpP(reset, rest, prog(t, M4.0, M4.1)) }
  var press = 0.0
  for P in [P1, P2, P3] where t >= P && t < P + 0.45 { press = (t - P) / 0.45 }
  cursor(c, p, press: press)
}

// ---- encode ----
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
  AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 10_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)
let cs = CGColorSpaceCreateDeviceRGB()
let n = Int(TOTAL * Double(FPS))
for f in 0..<n {
  while !input.isReadyForMoreMediaData { usleep(1000) }
  var pb: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
  CVPixelBufferLockBaseAddress(pb!, [])
  let c = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
  c.interpolationQuality = .high
  c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)
  drawFrame(c, Double(f) / Double(FPS))
  if f == 0, let pp = posterPath, let img = c.makeImage() { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: pp) as CFURL, UTType.png.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d) }
  CVPixelBufferUnlockBaseAddress(pb!, [])
  adaptor.append(pb!, withPresentationTime: CMTime(value: Int64(f), timescale: Int32(FPS)))
}
input.markAsFinished(); let sem = DispatchSemaphore(value: 0); writer.finishWriting { sem.signal() }; sem.wait()
print("frames", n, "seconds", TOTAL, "status", writer.status.rawValue, writer.error?.localizedDescription ?? "")
