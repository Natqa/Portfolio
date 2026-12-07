// Custom Roles case: "AI Chat unlocks Perform Actions" animation, from the Figma storyboard section 725:60864.
// The full Create role screen → the rest dims and the AI Capabilities card zooms in → the cursor clicks AI Chat →
// AI Assistant turns on, the nested Take Actions row becomes enabled and Save turns active → the cursor moves to Save.
// Side and top navigation are skeleton placeholders; the lifted element is the AI Capabilities card plus its footer.
// Inputs (1x exports): base-off.png / base-on.png (frame 1 and frame 4 without Dim/Card/Cursor, 1600×1200),
// card-off.png / card-on.png (the zoomed Card — tabs + card + footer — of frames 2 and 4 without its shadow, 1340×756).
// Build: swiftc -O tools/roles-ai-toggle.swift -o x && ./x <dir with pngs> assets/roles-ai-toggle.mp4 poster.png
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
let baseOff = load("base-off"), baseOn = load("base-on"), cardOff = load("card-off"), cardOn = load("card-on")

func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a) }
let INK = rgb(0x0f0f0f), WHITE = rgb(0xffffff)

func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4*t*t*t : 1 - pow(-2*t + 2, 3)/2 }
func prog(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a)/(b - a)) }
func lerp(_ a: CGFloat, _ b: CGFloat, _ k: Double) -> CGFloat { a + (b - a) * CGFloat(k) }
func lerpP(_ a: CGPoint, _ b: CGPoint, _ k: Double) -> CGPoint { CGPoint(x: lerp(a.x, b.x, k), y: lerp(a.y, b.y, k)) }

// ---- geometry (top-left, from the Figma frames) ----
let screen = CGRect(x: 115, y: 88, width: 1370, height: 1024)
let cardFrom = CGRect(x: 219, y: 461, width: 1072, height: 605)  // tabs + card + footer (16 px page-bg padding) where they sit in the screen
let cardTo = CGRect(x: 130, y: 222, width: 1340, height: 756.25) // zoomed ×1.25 (1340 wide), centred
let aiChatToggle = CGPoint(x: 1384, y: 467)                       // cursor tip on the AI Assistant toggle (frame 3)
let saveButton = CGPoint(x: 1374, y: 907)                         // Save, now active (frame 5)
let rest = CGPoint(x: 1250, y: 1080)

// ---- timeline (seconds) ----
let FOCUS = (1.0, 1.9), CUR_IN = (1.9, 2.2), MOVE = (2.3, 3.0), PRESS = 3.0, SWITCH = (3.12, 3.34), HOVER = (4.2, 5.0)
let TOTAL = 7.2

func drawImg(_ c: CGContext, _ im: CGImage, _ r: CGRect, alpha: CGFloat = 1) {
  c.saveGState(); c.setAlpha(alpha); c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1)
  c.draw(im, in: CGRect(x: 0, y: 0, width: r.width, height: r.height)); c.restoreGState()
}
func rounded(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }

func cursor(_ c: CGContext, _ p: CGPoint, press: Double) {
  if press > 0 && press < 1 {   // soft ripple on click, neutral ink like the SPOTLIGHT UI
    let r = 6 + 22 * CGFloat(ease(press))
    c.setFillColor(rgb(0x0f0f0f, 0.10 * CGFloat(1 - press))); c.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2*r, height: 2*r))
  }
  let s: CGFloat = (press > 0 && press < 0.35) ? 1.28 : 1.42
  let pts: [(CGFloat, CGFloat)] = [(0,0),(0,21),(5.2,16),(8.8,24),(12,22.6),(8.5,14.9),(15.2,14.9)]
  let path = CGMutablePath(); for (i, q) in pts.enumerated() { let pt = CGPoint(x: p.x + q.0*s, y: p.y + q.1*s); i == 0 ? path.move(to: pt) : path.addLine(to: pt) }; path.closeSubpath()
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 2), blur: 5, color: rgb(0x000000, 0.28)); c.addPath(path); c.setFillColor(INK); c.fillPath(); c.restoreGState()
  c.addPath(path); c.setStrokeColor(WHITE); c.setLineWidth(1.9); c.setLineJoin(.round); c.strokePath()
}

func drawFrame(_ c: CGContext, _ t: Double) {
  let on = prog(t, SWITCH.0, SWITCH.1)
  let focus = prog(t, FOCUS.0, FOCUS.1)
  // background: dots + the full screen (state follows the toggle)
  drawImg(c, baseOff, CGRect(x: 0, y: 0, width: W, height: H))
  if on > 0 { drawImg(c, baseOn, CGRect(x: 0, y: 0, width: W, height: H), alpha: CGFloat(on)) }
  // dim the screen
  if focus > 0 { c.addPath(rounded(screen, 16)); c.setFillColor(rgb(0x000000, 0.45 * CGFloat(focus))); c.fillPath() }
  // the card lifts out and zooms in
  let r = CGRect(x: lerp(cardFrom.minX, cardTo.minX, focus), y: lerp(cardFrom.minY, cardTo.minY, focus),
                 width: lerp(cardFrom.width, cardTo.width, focus), height: lerp(cardFrom.height, cardTo.height, focus))
  let rad = lerp(12, 16, focus)
  if focus > 0 {
    c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 22 * CGFloat(focus)), blur: 60 * CGFloat(focus), color: rgb(0x000000, 0.16 * CGFloat(focus)))
    c.addPath(rounded(r, rad)); c.setFillColor(rgb(0xF5F5F5)); c.fillPath(); c.restoreGState()
  }
  c.saveGState(); c.addPath(rounded(r, rad)); c.clip()
  drawImg(c, cardOff, r)
  if on > 0 { drawImg(c, cardOn, r, alpha: CGFloat(on)) }
  c.restoreGState()
  // cursor
  let a = prog(t, CUR_IN.0, CUR_IN.1)
  if a > 0 {
    var p = lerpP(rest, aiChatToggle, prog(t, MOVE.0, MOVE.1))
    if t > HOVER.0 { p = lerpP(aiChatToggle, saveButton, prog(t, HOVER.0, HOVER.1)) }
    let press = t >= PRESS ? min(1, (t - PRESS) / 0.45) : 0
    c.saveGState(); c.setAlpha(CGFloat(a)); cursor(c, p, press: press); c.restoreGState()
  }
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
  // poster = the first frame (full screen, AI Chat off), so the video starts where the poster ends
  if f == 0, let pp = posterPath, let img = c.makeImage() { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: pp) as CFURL, UTType.png.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d) }
  CVPixelBufferUnlockBaseAddress(pb!, [])
  adaptor.append(pb!, withPresentationTime: CMTime(value: Int64(f), timescale: Int32(FPS)))
}
input.markAsFinished(); let sem = DispatchSemaphore(value: 0); writer.finishWriting { sem.signal() }; sem.wait()
print("frames", n, "seconds", TOTAL, "status", writer.status.rawValue, writer.error?.localizedDescription ?? "")
