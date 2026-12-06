// CRN case study: "After" flow animation on the real (clean) mockups at their native size:
// a cursor clicks along the prototype arrows. No captions. Images: s1 contract, s2 current, s3 next number, s5 valid, s6 date picker,
// s7 complete, s8 success (1856x1175, exported from the Sources page with the marker notes hidden).
// Build: swiftc -O tools/crn-after-flow.swift -o x && ./x <dir with pngs> assets/crn-after-flow.mp4 poster.png
import AVFoundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Foundation

let dir = CommandLine.arguments[1]
let out = URL(fileURLWithPath: CommandLine.arguments[2])
let posterPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
let W = 1856, H = 1176, FPS = 30   // the mockups' native size: no scaling, sharp

struct Step { let img: String; let mark: (Double, Double, Double, Double); let click: (Double, Double)?; let title: String; let body: String }
let steps: [Step] = [
  Step(img: "s1", mark: (0.9174, 0.5588, 0.0559, 0.0259), click: (0.9483, 0.5324), title: "Reminder before it expires", body: "A badge shows how many days are left, so the update isn’t missed."),
  Step(img: "s2", mark: (0.4231, 0.3546, 0.2343, 0.0512), click: (0.6314, 0.6295), title: "Current number, read-only", body: "Agents see what they’re replacing and can’t overwrite it by mistake."),
  Step(img: "s3", mark: (0.4268, 0.4682, 0.2343, 0.0512), click: (0.4268, 0.3631), title: "Start date pre-filled", body: "The next period starts where the previous one ends — no gaps."),
  Step(img: "s5", mark: (0.5278, 0.3631, 0.0117, 0.0185), click: (0.4268, 0.5733), title: "Validated as you type", body: "A tick confirms a valid number straight away."),
  Step(img: "s6", mark: (0.3660, 0.8250, 0.0293, 0.0462), click: (0.3660, 0.8250), title: "Only valid dates", body: "Invalid dates are blocked and the earliest valid one is preselected."),
  Step(img: "s7", mark: (0.6281, 0.7389, 0.1245, 0.0512), click: (0.6281, 0.7389), title: "Confirm when complete", body: "The button turns active only once every field is filled in."),
  Step(img: "s8", mark: (0.8365, 0.1364, 0.2748, 0.0740), click: nil, title: "A clear “done”", body: "A message confirms the update and the expiry badge is gone."),
]

func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a) }
let BG = rgb(0xe9ecf0), GREEN = rgb(0x177245), INK = rgb(0x14202b), MUTED = rgb(0x56616e), WHITE = rgb(0xffffff), BLUE = rgb(0x2f6bd8)

func load(_ n: String) -> CGImage { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(dir)/\(n).png") as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }
let imgs = steps.map { load($0.img) }

func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4*t*t*t : 1 - pow(-2*t + 2, 3)/2 }
func prog(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a)/(b - a)) }

// ---- layout (top-left coordinates) ----
let SX: CGFloat = 0, SWd: CGFloat = 1856, SHt: CGFloat = 1176, SY: CGFloat = 0
let K: CGFloat = 1.9   // size factor vs. the earlier 960px layout (cursor, ripple, marker)
let screenRect = CGRect(x: SX, y: SY, width: SWd, height: SHt)
let RX: CGFloat = 1088, RW: CGFloat = 456
func sp(_ n: (Double, Double)) -> CGPoint { CGPoint(x: SX + CGFloat(n.0) * SWd, y: SY + CGFloat(n.1) * SHt) }

// ---- text (drawn in un-flipped space) ----
func font(_ size: CGFloat, _ weight: CGFloat) -> CTFont {
  let traits = [kCTFontWeightTrait: weight] as CFDictionary
  let desc = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: "SF Pro Display", kCTFontTraitsAttribute: traits] as CFDictionary)
  let f = CTFontCreateWithFontDescriptor(desc, size, nil)
  return CTFontCopyFamilyName(f) as String == "SF Pro Display" ? f : CTFontCreateUIFontForLanguage(weight > 0.2 ? .emphasizedSystem : .system, size, nil)!
}
func drawText(_ c: CGContext, _ s: String, x: CGFloat, y: CGFloat, w: CGFloat, size: CGFloat, weight: CGFloat, color: CGColor, kern: CGFloat = 0, lineH: CGFloat = 1.25, alpha: CGFloat = 1) -> CGFloat {
  var lh = size * lineH
  let para = withUnsafeBytes(of: &lh) { ptr -> CTParagraphStyle in
    var settings = [CTParagraphStyleSetting(spec: .minimumLineHeight, valueSize: MemoryLayout<CGFloat>.size, value: ptr.baseAddress!),
                    CTParagraphStyleSetting(spec: .maximumLineHeight, valueSize: MemoryLayout<CGFloat>.size, value: ptr.baseAddress!)]
    return CTParagraphStyleCreate(&settings, 2) }
  let attr = NSAttributedString(string: s, attributes: [kCTFontAttributeName as NSAttributedString.Key: font(size, weight), kCTForegroundColorAttributeName as NSAttributedString.Key: color, kCTKernAttributeName as NSAttributedString.Key: kern, kCTParagraphStyleAttributeName as NSAttributedString.Key: para])
  let fs = CTFramesetterCreateWithAttributedString(attr)
  let size2 = CTFramesetterSuggestFrameSizeWithConstraints(fs, CFRange(location: 0, length: 0), nil, CGSize(width: w, height: 1000), nil)
  let h = ceil(size2.height) + 2
  c.saveGState(); c.setAlpha(alpha)
  c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)   // back to Core Graphics coordinates
  c.textMatrix = .identity   // the text matrix is not part of the saved graphics state
  let path = CGPath(rect: CGRect(x: x, y: CGFloat(H) - y - h, width: w, height: h), transform: nil)
  CTFrameDraw(CTFramesetterCreateFrame(fs, CFRange(location: 0, length: 0), path, nil), c)
  c.restoreGState(); return h
}

// ---- shapes ----
func rr(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, fill: CGColor? = nil, stroke: CGColor? = nil, lw: CGFloat = 1) {
  let p = CGPath(roundedRect: r, cornerWidth: min(rad, r.width/2), cornerHeight: min(rad, r.height/2), transform: nil)
  if let f = fill { c.addPath(p); c.setFillColor(f); c.fillPath() }
  if let s = stroke { c.addPath(p); c.setStrokeColor(s); c.setLineWidth(lw); c.strokePath() }
}
func circle(_ c: CGContext, _ p: CGPoint, _ r: CGFloat, fill: CGColor? = nil, stroke: CGColor? = nil, lw: CGFloat = 2) {
  let rect = CGRect(x: p.x - r, y: p.y - r, width: 2*r, height: 2*r)
  if let f = fill { c.setFillColor(f); c.fillEllipse(in: rect) }; if let s = stroke { c.setStrokeColor(s); c.setLineWidth(lw); c.strokeEllipse(in: rect) }
}
func numberBadge(_ c: CGContext, _ p: CGPoint, _ n: Int, _ r: CGFloat) {
  circle(c, p, r + 3, fill: WHITE); circle(c, p, r, fill: GREEN)
  let s = "\(n)"; let fsz = r * 1.05
  _ = drawText(c, s, x: p.x - r, y: p.y - fsz * 0.62, w: 2*r, size: fsz, weight: 0.3, color: WHITE, lineH: 1.2)
}
func centeredNumber(_ c: CGContext, _ p: CGPoint, _ n: Int, _ r: CGFloat) {
  circle(c, p, r + 3, fill: WHITE); circle(c, p, r, fill: GREEN)
  let f = font(r * 1.05, 0.3)
  let attr = NSAttributedString(string: "\(n)", attributes: [kCTFontAttributeName as NSAttributedString.Key: f, kCTForegroundColorAttributeName as NSAttributedString.Key: WHITE])
  let line = CTLineCreateWithAttributedString(attr); var a: CGFloat = 0, d: CGFloat = 0; let w = CGFloat(CTLineGetTypographicBounds(line, &a, &d, nil))
  c.saveGState(); c.textMatrix = CGAffineTransform(scaleX: 1, y: -1); c.textPosition = CGPoint(x: p.x - w/2, y: p.y + (a - d)/2); CTLineDraw(line, c); c.restoreGState()
}
func cursor(_ c: CGContext, _ p: CGPoint, press: Double) {
  if press > 0 { let r = (8 + 26 * CGFloat(ease(press))) * K; circle(c, p, r, fill: rgb(0x2f6bd8, 0.16 * CGFloat(1 - press)), stroke: rgb(0x2f6bd8, 0.75 * CGFloat(1 - press)), lw: 2.5 * K) }
  let s: CGFloat = ((press > 0 && press < 0.35) ? 1.1 : 1.25) * K
  let pts: [(CGFloat, CGFloat)] = [(0,0),(0,21),(5.2,16),(8.8,24),(12,22.6),(8.5,14.9),(15.2,14.9)]
  let path = CGMutablePath(); for (i, q) in pts.enumerated() { let pt = CGPoint(x: p.x + q.0*s, y: p.y + q.1*s); i == 0 ? path.move(to: pt) : path.addLine(to: pt) }; path.closeSubpath()
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 2), blur: 5, color: rgb(0x000000, 0.3)); c.addPath(path); c.setFillColor(INK); c.fillPath(); c.restoreGState()
  c.addPath(path); c.setStrokeColor(WHITE); c.setLineWidth(1.8 * K); c.setLineJoin(.round); c.strokePath()
}

// ---- timeline ----
let STEP = 2.9, LAST = 3.4, BACK = 0.7
let TOTAL = STEP * Double(steps.count - 1) + LAST + BACK
func stepAt(_ t: Double) -> (Int, Double) { let i = min(steps.count - 1, Int(t / STEP)); return (i, t - Double(i) * STEP) }
let home = CGPoint(x: SX + SWd * 0.72, y: SY + SHt * 0.86)

func cursorState(_ t: Double) -> (CGPoint, Double) {
  var pos = home
  for i in 0..<steps.count {
    guard let cl = steps[i].click else { continue }
    let t0 = Double(i) * STEP + 1.55, t1 = t0 + 0.7
    let target = sp(cl)
    if t < t0 { return (pos, 0) }
    if t <= t1 { let k = CGFloat(ease((t - t0)/0.7)); return (CGPoint(x: pos.x + (target.x - pos.x)*k, y: pos.y + (target.y - pos.y)*k), 0) }
    pos = target
    if t < t1 + 0.45 { return (pos, (t - t1)/0.45) }
  }
  return (pos, 0)
}

func drawCard(_ c: CGContext, _ i: Int, alpha: CGFloat, top: CGFloat) {
  let pad: CGFloat = 34
  _ = drawText(c, "STEP \(i + 1) OF \(steps.count)", x: RX + pad + 74, y: top + pad + 2, w: RW - pad*2 - 74, size: 14, weight: 0.3, color: GREEN, kern: 1.2, alpha: alpha)
  let th = drawText(c, steps[i].title, x: RX + pad + 74, y: top + pad + 30, w: RW - pad*2 - 74, size: 28, weight: 0.3, color: INK, lineH: 1.15, alpha: alpha)
  _ = drawText(c, steps[i].body, x: RX + pad + 74, y: top + pad + 40 + th, w: RW - pad*2 - 74, size: 19, weight: 0, color: MUTED, lineH: 1.4, alpha: alpha)
  c.saveGState(); c.setAlpha(alpha); centeredNumber(c, CGPoint(x: RX + pad + 26, y: top + pad + 26), i + 1, 26); c.restoreGState()
}

func drawFrame(_ c: CGContext, _ t: Double) {
  c.setFillColor(WHITE); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
  let (i, local) = stepAt(min(t, TOTAL - BACK - 0.0001))
  func drawImg(_ im: CGImage, _ a: CGFloat) { c.saveGState(); c.setAlpha(a); c.translateBy(x: screenRect.minX, y: screenRect.maxY); c.scaleBy(x: 1, y: -1); c.draw(im, in: CGRect(x: 0, y: 0, width: SWd, height: SHt)); c.restoreGState() }
  // an image moved by (dx, dy) and clipped to `clip` (screen pixels, top-left)
  func drawAt(_ im: CGImage, _ dx: CGFloat, _ dy: CGFloat, _ clip: CGRect, _ a: CGFloat = 1) { c.saveGState(); c.clip(to: clip); c.setAlpha(a); c.translateBy(x: screenRect.minX + dx, y: screenRect.maxY + dy); c.scaleBy(x: 1, y: -1); c.draw(im, in: CGRect(x: 0, y: 0, width: SWd, height: SHt)); c.restoreGState() }
  // "Add another" → the modal body scrolls down from the current number to the new "Next number" block (s2 body, then s3 body)
  func scrollFrame(_ k: Double, _ a: CGFloat = 1) {
    let d = CGFloat(462 * k), body = CGRect(x: 523, y: 250, width: 789, height: 550)
    c.saveGState(); c.setAlpha(a)
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    drawImg(imgs[2], 1)
    c.setFillColor(WHITE); c.fill(body)
    drawAt(imgs[1], 0, -d, body.intersection(CGRect(x: 0, y: 250 - d, width: CGFloat(W), height: 462)))
    drawAt(imgs[2], 0, 462 - d, body.intersection(CGRect(x: 0, y: 712 - d, width: CGFloat(W), height: 1000)))
    c.fill(CGRect(x: 1313, y: 286, width: 12, height: 502))
    rr(c, CGRect(x: 1315, y: 290, width: 8, height: 493), 4, fill: rgb(0xf1f1f1))
    rr(c, CGRect(x: 1315, y: 290 + 176 * CGFloat(k), width: 8, height: 298), 4, fill: rgb(0xd2d2d2))
    c.endTransparencyLayer(); c.restoreGState()
  }
  // a blinking text caret in the reference-number field
  func caret(_ x: CGFloat, _ on: Bool) { if on { c.setFillColor(INK); c.fill(CGRect(x: x, y: 412, width: 2.5, height: 28)) } }
  let field = CGRect(x: 578, y: 399, width: 428, height: 56), textX: CGFloat = 595, charW: CGFloat = 13.1, nChars = 10
  if i == 2 {
    let k = prog(local, 0.6, 1.4)   // the scrollbar is already there (from the click) before the content moves
    scrollFrame(k)   // the new block is appended at once (no crossfade), like a real dialog
    if local > 2.3 { caret(textX, fmod(local - 2.3, 1.0) < 0.55) }
  } else if i == 3 {
    // typing the number: s5 with the field emptied, then the digits revealed one by one, then the tick
    drawImg(imgs[3], 1)
    c.setFillColor(WHITE); c.fill(field)
    let typed = min(nChars, max(0, Int((local - 0.15) / 0.1)))
    let edge = typed == nChars ? 728 : textX + CGFloat(typed) * charW
    if typed > 0 { drawAt(imgs[3], 0, 0, CGRect(x: 588, y: 400, width: edge - 588, height: 54)) }
    drawAt(imgs[3], 0, 0, CGRect(x: 960, y: 400, width: 40, height: 54), CGFloat(prog(local, 1.2, 1.45)))
    if local < 2.25 { caret(edge + 2, typed < nChars || fmod(local - 1.15, 1.0) < 0.55) }
  } else if i == 1 && local >= 2.45 {
    scrollFrame(0)   // right after the "Add another" click: new block appended, scrollbar appears
  } else if i > 0 && local < 0.4 { drawImg(imgs[i-1], 1); drawImg(imgs[i], CGFloat(ease(local / 0.4))) } else { drawImg(imgs[i], 1) }
  let back = prog(t, TOTAL - BACK, TOTAL); if back > 0 { drawImg(imgs[0], CGFloat(back)) }
  let (cp, press) = cursorState(t); c.saveGState(); c.setAlpha(CGFloat(1 - back)); cursor(c, cp, press: press); c.restoreGState()
}

// ---- encode ----
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
  AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 14_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel]])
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
  if f == Int(1.4 * Double(FPS)), let pp = posterPath, let img = c.makeImage() { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: pp) as CFURL, UTType.png.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d) }
  CVPixelBufferUnlockBaseAddress(pb!, [])
  adaptor.append(pb!, withPresentationTime: CMTime(value: Int64(f), timescale: Int32(FPS)))
}
input.markAsFinished(); let sem = DispatchSemaphore(value: 0); writer.finishWriting { sem.signal() }; sem.wait()
print("frames", n, "seconds", TOTAL, "status", writer.status.rawValue, writer.error?.localizedDescription ?? "")
