// Field name filter: "Contain" flow animation on the clean mockups (Figma: Portfolio → "Mobile — clean").
// A fingertip taps along the path (tapped element shows a pressed state, screens push/pop like iOS); the value is typed into the field; a step card on the right explains each step.
// Images: s1..s6 at 2x (786x1704), exported from the 2x temp copies of the screens.
// Build: swiftc -O tools/field-filter-flow.swift -o x && ./x <dir with pngs> assets/field-filter-flow.mp4 poster.png
//        text-free version: ./x <dir> assets/field-filter-flow-clean.mp4 poster-clean.png clean
import AVFoundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Foundation

let dir = CommandLine.arguments[1]
let out = URL(fileURLWithPath: CommandLine.arguments[2])
let posterPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
// 4th arg "clean": no heading and no step cards, the screen alone in the middle (4:3, fits the home tile)
let CLEAN = CommandLine.arguments.count > 4 && CommandLine.arguments[4] == "clean"
let W = 1600, H = CLEAN ? 1200 : 1000, FPS = 30

struct Step { let img: Int; let click: (Double, Double)?; let title: String; let body: String }
// click points are in the 393x852 design space of the screen
let steps: [Step] = [
  Step(img: 0, click: (372, 252), title: "Pick the field", body: "Field Name sits on the Filters list like any other filter."),
  Step(img: 1, click: (352, 156), title: "Choose how to match", body: "One dropdown holds every condition for text."),
  Step(img: 2, click: (200, 120), title: "Contain, match or blank", body: "Six options cover the common text searches."),
  Step(img: 3, click: (196, 476), title: "Type the value", body: "Show results and + turn on once there’s a value. + adds another one."),
  Step(img: 5, click: nil,       title: "Show results", body: "Back on the main screen, only the matching records are listed."),
]

func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a) }
let BG = rgb(0xe9ecf0), GREEN = rgb(0x177245), INK = rgb(0x101828), MUTED = rgb(0x475467), WHITE = rgb(0xffffff), BORDER = rgb(0xd0d5dd), NAVY = rgb(0x0f2a44)

func load(_ n: String) -> CGImage { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(dir)/\(n).png") as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }
let imgs = (1...6).map { load("s\($0)") }

func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4*t*t*t : 1 - pow(-2*t + 2, 3)/2 }
func prog(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a)/(b - a)) }

// ---- layout (top-left coordinates) ----
let SHt: CGFloat = CLEAN ? 1080 : 880, SWd: CGFloat = SHt * 786 / 1704, SX: CGFloat = (CLEAN ? 800 : 500) - SWd/2, SY: CGFloat = CLEAN ? 60 : 60
let screenRect = CGRect(x: SX, y: SY, width: SWd, height: SHt)
let KS = SWd / 393   // design px → video px
func sp(_ n: (Double, Double)) -> CGPoint { CGPoint(x: SX + CGFloat(n.0) * KS, y: SY + CGFloat(n.1) * KS) }
let K: CGFloat = 1.25
let RX: CGFloat = 820, RW: CGFloat = 640

// ---- text ----
func font(_ size: CGFloat, _ weight: CGFloat) -> CTFont {
  let traits = [kCTFontWeightTrait: weight] as CFDictionary
  let desc = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: "Inter", kCTFontTraitsAttribute: traits] as CFDictionary)
  let f = CTFontCreateWithFontDescriptor(desc, size, nil)
  return CTFontCopyFamilyName(f) as String == "Inter" ? f : CTFontCreateUIFontForLanguage(weight > 0.2 ? .emphasizedSystem : .system, size, nil)!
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
  c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)
  c.textMatrix = .identity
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
func centeredNumber(_ c: CGContext, _ p: CGPoint, _ n: Int, _ r: CGFloat) {
  circle(c, p, r, fill: GREEN)
  let f = font(r * 0.95, 0.3)
  let attr = NSAttributedString(string: "\(n)", attributes: [kCTFontAttributeName as NSAttributedString.Key: f, kCTForegroundColorAttributeName as NSAttributedString.Key: WHITE])
  let line = CTLineCreateWithAttributedString(attr); var a: CGFloat = 0, d: CGFloat = 0; let w = CGFloat(CTLineGetTypographicBounds(line, &a, &d, nil))
  c.saveGState(); c.textMatrix = CGAffineTransform(scaleX: 1, y: -1); c.textPosition = CGPoint(x: p.x - w/2, y: p.y + (a - d)/2); CTLineDraw(line, c); c.restoreGState()
}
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
let STEP = 3.0, TYPE_STEP = 4.6, LAST = 3.6, BACK = 0.7
// step start times (step 4 is longer: it types the value)
let starts: [Double] = { var s: [Double] = []; var t = 0.0; for i in 0..<steps.count { s.append(t); t += (i == 3 ? TYPE_STEP : STEP) }; return s }()
let TOTAL = starts.last! + LAST + BACK
func stepAt(_ t: Double) -> (Int, Double) { var i = 0; for (j, s) in starts.enumerated() where t >= s { i = j }; return (i, t - starts[i]) }
func dur(_ i: Int) -> Double { i == 3 ? TYPE_STEP : STEP }
let home = CGPoint(x: SX + SWd * 0.62, y: SY + SHt * 0.72)

// every tap: (time the finger starts (lands 0.7 s later), point). Step 4 first taps the text field, then the back arrow.
let taps: [(Double, (Double, Double))] = {
  var r: [(Double, (Double, Double))] = []
  for i in 0..<steps.count {
    if i == 3 { r.append((starts[i] + 0.6, (330, 228))) }
    if let cl = steps[i].click { r.append((starts[i] + dur(i) - 0.85, cl)) }
  }
  return r }()
func tapTimes() -> [(Double, (Double, Double))] { taps.map { ($0.0 + 0.7, $0.1) } }   // the moment each tap lands

func drawCard(_ c: CGContext, _ i: Int, alpha: CGFloat) {
  let top: CGFloat = 380, pad: CGFloat = 36
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 12), blur: 32, color: rgb(0x101828, 0.06)); rr(c, CGRect(x: RX, y: top, width: RW, height: 210), 32, fill: WHITE); c.restoreGState()
  _ = drawText(c, "STEP \(i + 1) OF \(steps.count)", x: RX + pad + 72, y: top + pad + 4, w: RW - pad*2 - 72, size: 14, weight: 0.3, color: GREEN, kern: 1.2, alpha: alpha)
  let th = drawText(c, steps[i].title, x: RX + pad + 72, y: top + pad + 30, w: RW - pad*2 - 72, size: 32, weight: 0.3, color: INK, lineH: 1.15, alpha: alpha)
  _ = drawText(c, steps[i].body, x: RX + pad + 72, y: top + pad + 44 + th, w: RW - pad*2 - 72, size: 20, weight: 0, color: MUTED, lineH: 1.4, alpha: alpha)
  c.saveGState(); c.setAlpha(alpha); centeredNumber(c, CGPoint(x: RX + pad + 24, y: top + pad + 26), i + 1, 24); c.restoreGState()
}

func drawFrame(_ c: CGContext, _ t: Double) {
  c.setFillColor(BG); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
  // heading
  if !CLEAN { _ = drawText(c, "AFTER  ·  FIELD NAME FILTER", x: RX, y: 196, w: RW, size: 16, weight: 0.3, color: GREEN, kern: 1.4)
  _ = drawText(c, "Filter by any text field", x: RX, y: 226, w: RW, size: 50, weight: 0.23, color: INK, lineH: 1.1) }
  // screen: thin light border, small radius, soft shadow
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 16), blur: 40, color: rgb(0x101828, 0.10)); rr(c, screenRect, 14, fill: WHITE); c.restoreGState()
  let (i, local) = stepAt(min(t, TOTAL - BACK - 0.0001))
  c.saveGState(); c.addPath(CGPath(roundedRect: screenRect, cornerWidth: 14, cornerHeight: 14, transform: nil)); c.clip()
  func drawImg(_ im: CGImage, _ a: CGFloat) { c.saveGState(); c.setAlpha(a); c.translateBy(x: screenRect.minX, y: screenRect.maxY); c.scaleBy(x: 1, y: -1); c.draw(im, in: CGRect(x: 0, y: 0, width: SWd, height: SHt)); c.restoreGState() }
  func drawClip(_ im: CGImage, _ r: CGRect, _ a: CGFloat = 1) { c.saveGState(); c.clip(to: r); drawImg(im, a); c.restoreGState() }
  // iOS navigation: push (new screen in from the right, old one drifts left and dims) and pop (the reverse)
  let TR = 0.5
  func navEase(_ x: Double) -> Double { let t = clamp(x); return 1 - pow(1 - t, 3.2) }
  func drawAt(_ im: CGImage, _ dx: CGFloat, dim: CGFloat = 0, shadow: Bool = false) {
    let r = screenRect.offsetBy(dx: dx, dy: 0)
    if shadow { c.saveGState(); c.setShadow(offset: CGSize(width: -6, height: 0), blur: 24, color: rgb(0x101828, 0.18)); c.setFillColor(WHITE); c.fill(r); c.restoreGState() }
    c.saveGState(); c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(im, in: CGRect(x: 0, y: 0, width: SWd, height: SHt)); c.restoreGState()
    if dim > 0 { c.setFillColor(rgb(0x101828, dim)); c.fill(r) }
  }
  // pressed state of the tapped element (design rects), like a real tap highlight
  func pressed(_ rect: (Double, Double, Double, Double), _ dx: CGFloat = 0, _ a: CGFloat = 1) {
    let r = CGRect(x: SX + CGFloat(rect.0) * KS + dx, y: SY + CGFloat(rect.1) * KS, width: CGFloat(rect.2) * KS, height: CGFloat(rect.3) * KS)
    c.saveGState(); c.addPath(CGPath(roundedRect: r, cornerWidth: rect.0 > 10 ? 8 * KS : 0, cornerHeight: rect.0 > 10 ? 8 * KS : 0, transform: nil)); c.clip()
    c.setFillColor(rgb(0x0f2a44, 0.08 * a)); c.fill(r); c.restoreGState()
  }
  let pressRects: [(Double, Double, Double, Double)] = [(0, 228, 393, 48), (20, 132, 353, 48), (0, 92, 393, 58), (20, 452, 353, 48)]
  func nav(_ from: CGImage, _ to: CGImage, _ p: Double, push: Bool, press: (Double, Double, Double, Double)) {
    let k = CGFloat(navEase(p / TR)), w = SWd
    if push { drawAt(from, -0.3 * w * k, dim: 0.08 * k); pressed(press, -0.3 * w * k); drawAt(to, w * (1 - k), shadow: true) }
    else { drawAt(to, -0.3 * w * (1 - k), dim: 0.08 * (1 - k)); drawAt(from, w * k, shadow: true); pressed(press, w * k) }
    // status bar stays put
    c.saveGState(); c.clip(to: CGRect(x: SX, y: SY, width: SWd, height: 46 * KS)); drawAt(to, 0); c.restoreGState()
  }
  // the tapped element shows its pressed state from the moment it is tapped until the screen moves
  let arriveNext = i < steps.count - 1 ? starts[i] + dur(i) - 0.15 : .infinity
  let pressingNow = t >= arriveNext && i < 4
  if i == 0 { drawImg(imgs[0], 1); if pressingNow { pressed(pressRects[0]) } }
  else if i == 1 || i == 2 {
    if local < TR { nav(imgs[steps[i-1].img], imgs[steps[i].img], local, push: true, press: pressRects[i-1]) }
    else { drawImg(imgs[steps[i].img], 1); if pressingNow { pressed(pressRects[i]) } }
  } else if i == 3 {
    // pop back to Field Name, tap the field (focus), type the value letter by letter (revealed from s5)
    let focusAt = 1.3
    if local < TR { nav(imgs[2], imgs[1], local, push: false, press: pressRects[2]) }
    else if local < focusAt { drawImg(imgs[1], 1) }
    else {
      // focus: the iOS keyboard slides up (0.32 s) and pushes the footer with Show results above it
      let k = CGFloat(navEase((local - focusAt) / 0.32))
      drawImg(imgs[1], 1)
      drawClip(imgs[3], CGRect(x: SX, y: SY, width: SWd, height: 435 * KS))
      c.setFillColor(WHITE); c.fill(CGRect(x: SX, y: SY + 435 * KS, width: SWd, height: 417 * KS))
      c.saveGState(); c.translateBy(x: 0, y: (1 - k) * 312 * KS); drawClip(imgs[3], CGRect(x: SX, y: SY + 435 * KS, width: SWd, height: 81 * KS)); c.restoreGState()
      c.saveGState(); c.translateBy(x: 0, y: (1 - k) * 336 * KS); drawClip(imgs[3], CGRect(x: SX, y: SY + 516 * KS, width: SWd, height: 336 * KS)); c.restoreGState()
      if local < focusAt + 0.15 { pressed((20, 204, 353, 48)) }
    }
    let word = 14.0, t0 = 1.6, per = 0.09
    let typed = min(word, max(0, floor((local - t0) / per)))
    // design space: field text box x 31…157, y 211…245 (the value "Vacuum Cleaner" in s5)
    let tx = SX + 31 * KS, ty = SY + 211 * KS, th = 34 * KS, textW = 126 * KS
    if typed > 0 {
      let edge = tx + CGFloat(typed / word) * textW
      c.setFillColor(WHITE); c.fill(CGRect(x: tx - 2, y: ty, width: 10, height: th))   // hide the empty caret
      drawClip(imgs[4], CGRect(x: tx, y: ty, width: edge - tx, height: th))
      // the first letter turns "+" on: swap the disabled button (s4, y 258…302) for the enabled one (s5, y 270…314)
      c.setFillColor(WHITE); c.fill(CGRect(x: SX + 150 * KS, y: SY + 256 * KS, width: 94 * KS, height: 48 * KS))
      drawClip(imgs[4], CGRect(x: SX + 150 * KS, y: SY + 268 * KS, width: 94 * KS, height: 48 * KS))
      drawClip(imgs[4], CGRect(x: SX, y: SY + 435 * KS, width: SWd, height: 81 * KS))   // Show results turns on too (above the keyboard)
      drawClip(imgs[4], CGRect(x: SX + 330 * KS, y: SY + 46 * KS, width: 63 * KS, height: 42 * KS))   // and the reset icon turns on (red)
      if typed < word || fmod(local, 1.0) < 0.55 { c.setFillColor(INK); c.fill(CGRect(x: edge + 1, y: ty + 7, width: 1.6, height: th - 14)) }
    }
    // the key under each letter lights up as it is typed (keyboard keys in design px; the keyboard starts at y 516)
    let keyRects: [Character: (Double, Double)] = ["q":(3,52),"w":(42,52),"e":(82,52),"r":(121,52),"t":(160,52),"y":(200,52),"u":(239,52),"i":(278,52),"o":(317,52),"p":(357,52),
      "a":(23,105),"s":(62,105),"d":(101,105),"f":(141,105),"g":(180,105),"h":(219,105),"j":(258,105),"k":(298,105),"l":(337,105),
      "z":(62,158),"x":(101,158),"c":(141,158),"v":(180,158),"b":(219,158),"n":(258,158),"m":(298,158)]
    let letters = Array("vacuum cleaner")
    let li = Int(floor((local - t0) / per))
    if li >= 0 && li < letters.count && (local - t0) - Double(li) * per < 0.08 {
      let ch = letters[li]
      let r: CGRect = ch == " " ? CGRect(x: 97, y: 211, width: 199, height: 42) : keyRects[ch].map { CGRect(x: $0.0, y: $0.1, width: 33, height: 42) } ?? .zero
      let kr = CGRect(x: SX + r.minX * KS, y: SY + (516 + r.minY) * KS, width: r.width * KS, height: r.height * KS)
      c.addPath(CGPath(roundedRect: kr, cornerWidth: 5 * KS, cornerHeight: 5 * KS, transform: nil)); c.setFillColor(rgb(0x101828, 0.22)); c.fillPath()
    }
    if local > t0 + word * per + 0.25 { drawImg(imgs[4], 1) }   // a hard cut, like the real UI
    if pressingNow { pressed(pressRects[3]) }
  } else {
    // Show results closes the Filters modal: it slides down and uncovers the main screen with the matching records
    if local < TR + 0.1 {
      let k = CGFloat(navEase(local / (TR + 0.1)))
      drawAt(imgs[5], 0, dim: 0.25 * (1 - k))
      // the modal moves down under a fixed status bar (the main screen's own status bar stays on top)
      c.saveGState(); c.clip(to: screenRect); c.translateBy(x: 0, y: SHt * k)
      c.clip(to: CGRect(x: SX, y: SY + 46 * KS, width: SWd, height: SHt - 46 * KS))   // the modal without its own status bar
      c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -6), blur: 24, color: rgb(0x101828, 0.18)); c.restoreGState()
      drawAt(imgs[4], 0); pressed(pressRects[3]); c.restoreGState()
    } else { drawImg(imgs[5], 1) }
  }
  let back = prog(t, TOTAL - BACK, TOTAL); if back > 0 { drawImg(imgs[0], CGFloat(back)) }
  c.restoreGState()
  rr(c, screenRect.insetBy(dx: -0.5, dy: -0.5), 14.5, stroke: BORDER, lw: 1)
  // step card (fades between steps)
  if !CLEAN {
    let fadeIn = i == 0 ? 1.0 : prog(local, 0.05, 0.4)
    drawCard(c, i, alpha: CGFloat(fadeIn * (1 - back)))
    if back > 0 { drawCard(c, 0, alpha: CGFloat(back)) }
  }
  for (tt, cl) in tapTimes() { touch(c, sp(cl), t - tt, 22 * KS) }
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
