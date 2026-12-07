// Custom Roles case: looped "AI assistant unlocks Automated actions" animation of the full Edit role shot
// (Figma 879:240172 = state A, 973:149448 = state B). No zoom: the cursor clicks the AI assistant toggle →
// Automated actions becomes enabled, Reset and Save become available → it clicks again → back to the start.
// The last frame equals the first, so the video loops seamlessly.
// Inputs (1x exports, 1600×1200): state-off.png (879:240172), state-on.png (973:149448).
// Build: swiftc -O tools/roles-ai-loop.swift -o x && ./x <dir with pngs> assets/roles-ai-loop.mp4 poster.png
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
let stateOff = load("state-off"), stateOn = load("state-on")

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

// ---- geometry (top-left, from Figma 879:240172) ----
let toggle = CGPoint(x: 1224, y: 658)   // cursor tip on the AI assistant toggle (toggle 1206,647 32×20)
let rest = CGPoint(x: 1392, y: 812)     // resting spot on the page background, right of the card

// ---- timeline (seconds) ----
let IN1 = (0.9, 1.7), PRESS1 = 1.75, ON = (1.85, 2.1), OUT1 = (2.5, 3.2)
let IN2 = (4.6, 5.3), PRESS2 = 5.35, OFF = (5.45, 5.7), OUT2 = (6.1, 6.8)
let TOTAL = 7.6

func drawFrame(_ c: CGContext, _ t: Double) {
  let on = prog(t, ON.0, ON.1) - prog(t, OFF.0, OFF.1)
  drawImg(c, stateOff)
  if on > 0 { drawImg(c, stateOn, alpha: CGFloat(on)) }
  var p = rest
  if t < OUT1.0 { p = lerpP(rest, toggle, prog(t, IN1.0, IN1.1)) }
  else if t < IN2.0 { p = lerpP(toggle, rest, prog(t, OUT1.0, OUT1.1)) }
  else if t < OUT2.0 { p = lerpP(rest, toggle, prog(t, IN2.0, IN2.1)) }
  else { p = lerpP(toggle, rest, prog(t, OUT2.0, OUT2.1)) }
  var press = 0.0
  if t >= PRESS1 && t < PRESS1 + 0.45 { press = (t - PRESS1) / 0.45 }
  if t >= PRESS2 && t < PRESS2 + 0.45 { press = (t - PRESS2) / 0.45 }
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
