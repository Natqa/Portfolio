// Field name filter: the "Contain" path shot as an animation. The six screens appear one by one; from each tap
// spot a navy arrow draws itself (rounded routes, same geometry as the Figma shot 539:22566) to the next screen.
// Base image: the shot exported at 2x WITHOUT its arrows layer (2432x2556).
// Build: swiftc -O tools/field-filter-path.swift -o x && ./x shot-noarrows.png assets/field-filter-path.mp4 poster.png
import AVFoundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Foundation

let base: CGImage = { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }()
let bgPixel = base.cropping(to: CGRect(x: 1220, y: 1300, width: 2, height: 2))!   // empty background between the rows
let out = URL(fileURLWithPath: CommandLine.arguments[2])
let posterPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
let W = 1600, H = 1682, FPS = 30
let V = CGFloat(W) / 1216   // Figma shot px → video px

func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a) }
let BG = rgb(0xe9ecf0), NAVY = rgb(0x0f2a44), WHITE = rgb(0xffffff)
func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4*t*t*t : 1 - pow(-2*t + 2, 3)/2 }
func prog(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a)/(b - a)) }

// ---- the shot's geometry (Figma px, see the shot builder) ----
let SW: CGFloat = 240, S: CGFloat = 240.0/393, SH: CGFloat = 520, TOP: CGFloat = 64, GAPY: CGFloat = 110
let cols: [CGFloat] = [124, 488, 852], rows: [CGFloat] = [TOP, TOP + SH + GAPY]
func pos(_ i: Int) -> CGPoint { CGPoint(x: cols[i % 3], y: rows[i / 3]) }
let taps: [(CGFloat, CGFloat)] = [(372,252),(352,156),(352,120),(330,228),(196,476)]   // last: Show results (above the keyboard)
let land: [CGFloat] = [156, 120, 228, 228, 476]
func tapPt(_ i: Int) -> CGPoint { CGPoint(x: pos(i).x + taps[i].0 * S, y: pos(i).y + taps[i].1 * S) }

func route(_ i: Int) -> [CGPoint] {
  let s = tapPt(i), n = CGPoint(x: pos(i+1).x - 10, y: pos(i+1).y + land[i] * S)
  if i == 2 { let rx = pos(i).x + SW + 44, my = rows[0] + SH + GAPY/2, lx = pos(i+1).x - 48
    return [s, CGPoint(x: rx, y: s.y), CGPoint(x: rx, y: my), CGPoint(x: lx, y: my), CGPoint(x: lx, y: n.y), n] }
  let mx = pos(i).x + SW + 62
  return [s, CGPoint(x: mx, y: s.y), CGPoint(x: mx, y: n.y), n]
}
// rounded corners (r 14), flattened into a dense polyline so it can be drawn partially
func flatten(_ raw: [CGPoint]) -> [CGPoint] {
  var pts: [CGPoint] = [raw[0]]
  for p in raw.dropFirst() where hypot(p.x - pts.last!.x, p.y - pts.last!.y) > 0.5 { pts.append(p) }
  var o: [CGPoint] = [pts[0]]
  for j in 1..<pts.count - 1 {
    let a = pts[j-1], b = pts[j], c = pts[j+1]
    let d1 = hypot(b.x-a.x, b.y-a.y), d2 = hypot(c.x-b.x, c.y-b.y)
    if abs((b.x-a.x)*(c.y-b.y) - (b.y-a.y)*(c.x-b.x)) < 0.01 { continue }
    let r = min(14, d1/2, d2/2)
    let p1 = CGPoint(x: b.x - (b.x-a.x)/d1*r, y: b.y - (b.y-a.y)/d1*r), p2 = CGPoint(x: b.x + (c.x-b.x)/d2*r, y: b.y + (c.y-b.y)/d2*r)
    o.append(p1)
    for k in 1...10 { let t = CGFloat(k)/10; let x = (1-t)*(1-t)*p1.x + 2*(1-t)*t*b.x + t*t*p2.x, y = (1-t)*(1-t)*p1.y + 2*(1-t)*t*b.y + t*t*p2.y; o.append(CGPoint(x: x, y: y)) }
  }
  o.append(pts.last!)
  return o.map { CGPoint(x: $0.x * V, y: $0.y * V) }
}
let paths = (0..<5).map { flatten(route($0)) }
let lengths: [[CGFloat]] = paths.map { p in var acc: [CGFloat] = [0]; for j in 1..<p.count { acc.append(acc.last! + hypot(p[j].x-p[j-1].x, p[j].y-p[j-1].y)) }; return acc }

// what each tap presses (design px of its screen): row, dropdown, option row, text field, Show results
let pressed: [CGRect] = [CGRect(x: 0, y: 228, width: 393, height: 48), CGRect(x: 20, y: 132, width: 353, height: 48),
                         CGRect(x: 0, y: 92, width: 393, height: 58), CGRect(x: 20, y: 204, width: 353, height: 48), CGRect(x: 20, y: 452, width: 353, height: 48)]
let pressedR: [CGFloat] = [0, 8, 0, 8, 8]

// ---- touch (no cursor on mobile): a fingertip circle like iOS "Show touches" ----
// dt = time since the tap; r = fingertip radius in video px
func touch(_ c: CGContext, _ p: CGPoint, _ dt: Double, _ r: CGFloat) {
  if dt < -0.2 || dt > 0.6 { return }
  var a: CGFloat = 1, s: CGFloat = 1
  if dt < 0 { let k = CGFloat(ease((dt + 0.2) / 0.2)); a = k; s = 1.3 - 0.3 * k }
  else if dt < 0.22 { s = 1 - 0.1 * CGFloat(sin(dt / 0.22 * .pi)) }
  else { let k = CGFloat((dt - 0.22) / 0.38); a = 1 - k; s = 1 + 0.12 * k }
  if dt >= 0 && dt < 0.55 {   // a soft wave from the finger
    let e = CGFloat(ease(dt / 0.55)), rr = r * (1 + 0.9 * e)
    c.setStrokeColor(CGColor(red: 0.06, green: 0.16, blue: 0.27, alpha: 0.28 * (1 - e))); c.setLineWidth(2)
    c.strokeEllipse(in: CGRect(x: p.x - rr, y: p.y - rr, width: 2*rr, height: 2*rr))
  }
  let R = r * s, rect = CGRect(x: p.x - R, y: p.y - R, width: 2*R, height: 2*R)
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 2), blur: 8, color: CGColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.18 * a))
  c.setFillColor(CGColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.2 * a)); c.fillEllipse(in: rect); c.restoreGState()
  c.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95 * a)); c.setLineWidth(2.2); c.strokeEllipse(in: rect.insetBy(dx: 1.1, dy: 1.1))
}

// ---- timeline ----
let FIRST = 1.2, STEP = 1.9, HOLD = 2.8, OUT = 0.7
let TOTAL = FIRST + STEP * 5 + 0.6 + HOLD + OUT
func tStep(_ i: Int) -> Double { FIRST + Double(i) * STEP }   // tap on screen i
// screen i (0…5) appears when the arrow from i-1 reaches it
func screenIn(_ i: Int, _ t: Double) -> Double { i == 0 ? prog(t, 0, 0.45) : prog(t, tStep(i-1) + 1.05, tStep(i-1) + 1.5) }

func drawFrame(_ c: CGContext, _ t: Double) {
  // the background is a pixel of the base image itself, so it matches the screens' crops exactly (same colour profile)
  c.draw(bgPixel, in: CGRect(x: 0, y: 0, width: W, height: H))
  let fadeOut = prog(t, TOTAL - OUT, TOTAL)
  // screens: a crop of the base around each mockup (with room for its shadow), fading in and rising 14px
  for i in 0..<6 {
    var a = screenIn(i, t); if i > 0 { a *= (1 - fadeOut) }
    if a <= 0 { continue }
    let r = CGRect(x: (pos(i).x - 30) * V, y: (pos(i).y - 30) * V, width: (SW + 60) * V, height: (SH + 70) * V)
    let dy = CGFloat(1 - a) * 14
    c.saveGState(); c.setAlpha(CGFloat(a)); c.clip(to: r.offsetBy(dx: 0, dy: dy))
    c.translateBy(x: 0, y: CGFloat(H) + dy); c.scaleBy(x: 1, y: -1)
    c.draw(base, in: CGRect(x: 0, y: 0, width: CGFloat(W), height: CGFloat(H)))
    c.restoreGState()
  }
  // pressed state: the tapped element darkens briefly, like a real tap
  for i in 0..<5 {
    let t0 = tStep(i), k = clamp((t - t0 + 0.05) / 0.5)
    if k <= 0 || k >= 1 { continue }
    let a = CGFloat(k < 0.3 ? k / 0.3 : (1 - k) / 0.7) * 0.10
    let r = pressed[i]; let o = pos(i)
    let rect = CGRect(x: (o.x + r.minX * S) * V, y: (o.y + r.minY * S) * V, width: r.width * S * V, height: r.height * S * V)
    let rad = pressedR[i] * S * V
    c.addPath(CGPath(roundedRect: rect, cornerWidth: rad, cornerHeight: rad, transform: nil)); c.setFillColor(rgb(0x0f2a44, a)); c.fillPath()
  }
  // arrows
  for i in 0..<5 {
    let t0 = tStep(i)
    let dotA = prog(t, t0 - 0.05, t0 + 0.2) * (1 - fadeOut)
    if dotA <= 0 { continue }
    let p = paths[i], L = lengths[i], k = prog(t, t0 + 0.3, t0 + 1.1)
    let target = L.last! * CGFloat(k)
    c.saveGState(); c.setAlpha(CGFloat(1 - fadeOut))
    if k > 0 {
      let path = CGMutablePath(); path.move(to: p[0])
      for j in 1..<p.count {
        if L[j] <= target { path.addLine(to: p[j]) } else { let f = (target - L[j-1]) / max(0.001, L[j] - L[j-1]); path.addLine(to: CGPoint(x: p[j-1].x + (p[j].x-p[j-1].x)*f, y: p[j-1].y + (p[j].y-p[j-1].y)*f)); break }
      }
      c.addPath(path); c.setStrokeColor(NAVY); c.setLineWidth(2.5 * V); c.setLineCap(.round); c.setLineJoin(.round); c.strokePath()
    }
    if k >= 1 {   // arrowhead
      let e = p.last!; let hp = CGMutablePath()
      hp.move(to: CGPoint(x: e.x - 9*V, y: e.y - 7*V)); hp.addLine(to: e); hp.addLine(to: CGPoint(x: e.x - 9*V, y: e.y + 7*V))
      c.addPath(hp); c.setStrokeColor(NAVY); c.setLineWidth(2.5 * V); c.strokePath()
    }
    c.restoreGState()
    // tap dot: the dot with a soft halo (as in the static shot)
    let d = p[0]
    c.saveGState(); c.setAlpha(CGFloat(dotA))
    let h = 11 * V; c.setFillColor(rgb(0x0f2a44, 0.14)); c.fillEllipse(in: CGRect(x: d.x - h, y: d.y - h, width: 2*h, height: 2*h))
    let r = 5.5 * V; c.setFillColor(NAVY); c.fillEllipse(in: CGRect(x: d.x - r, y: d.y - r, width: 2*r, height: 2*r))
    c.setStrokeColor(WHITE); c.setLineWidth(2 * V); c.strokeEllipse(in: CGRect(x: d.x - r, y: d.y - r, width: 2*r, height: 2*r))
    c.restoreGState()
  }
  // a fingertip lands on each tap spot (mobile: no cursor)
  for i in 0..<5 { c.saveGState(); c.setAlpha(CGFloat(1 - fadeOut)); touch(c, paths[i][0], t - tStep(i), 22 * S * V); c.restoreGState() }
}

// ---- encode ----
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
  AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)
let cs = CGColorSpaceCreateDeviceRGB()
let n = Int(TOTAL * Double(FPS))
let posterFrame = Int((TOTAL - OUT - 0.5) * Double(FPS))   // the complete path
for f in 0..<n {
  while !input.isReadyForMoreMediaData { usleep(1000) }
  var pb: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
  CVPixelBufferLockBaseAddress(pb!, [])
  let c = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
  c.interpolationQuality = .high
  c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)
  drawFrame(c, Double(f) / Double(FPS))
  if f == posterFrame, let pp = posterPath, let img = c.makeImage() { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: pp) as CFURL, UTType.png.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d) }
  CVPixelBufferUnlockBaseAddress(pb!, [])
  adaptor.append(pb!, withPresentationTime: CMTime(value: Int64(f), timescale: Int32(FPS)))
}
input.markAsFinished(); let sem = DispatchSemaphore(value: 0); writer.finishWriting { sem.signal() }; sem.wait()
print("frames", n, "seconds", TOTAL, "status", writer.status.rawValue, writer.error?.localizedDescription ?? "")
