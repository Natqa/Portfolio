// Field Name filter — corrected path (Figma 631:46991 / shot 661:52080), animated tap by tap, no texts.
// Fingertip taps like iOS "Show touches" (no cursor, it is mobile), pressed states, native transitions:
// push into Field Name, bottom sheet up/down, keyboard up, typing + Return adds chips, suggestion tap, keyboard down, Apply pops back.
// Images (786x1704, 2x of the 393x852 screens): s1..s6, s3base (s3 without the sheet), s4a (s4 with no chips, empty input, 0/10).
// Build: swiftc -O tools/field-name-path-anim.swift -o /tmp/fnp && /tmp/fnp <dir with pngs> assets/field-name-path.mp4 assets/field-name-path-poster.jpg
import AVFoundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Foundation

let dir = CommandLine.arguments[1]
let out = URL(fileURLWithPath: CommandLine.arguments[2])
let posterPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
let W = 1600, H = 1200, FPS = 30

func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a) }
let BG = rgb(0xf8f8f8), DOT = rgb(0xd3d8df), WHITE = rgb(0xffffff), BORDER = rgb(0xd0d5dd), INK = rgb(0x101828), MUTED = rgb(0x475467)

func load(_ n: String) -> CGImage { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(dir)/\(n).png") as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }
let S1 = load("s1"), S2 = load("s2"), S3 = load("s3"), S4 = load("s4"), S5 = load("s5"), S6 = load("s6"), S3B = load("s3base"), S4A = load("s4a")

func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4*t*t*t : 1 - pow(-2*t + 2, 3)/2 }
func navEase(_ x: Double) -> Double { let t = clamp(x); return 1 - pow(1 - t, 3.2) }
func prog(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a)/(b - a)) }

// ---- layout: one screen in the middle of a 4:3 frame ----
let SHt: CGFloat = 1080, SWd: CGFloat = SHt * 393 / 852, SX: CGFloat = 800 - SWd/2, SY: CGFloat = 60
let screenRect = CGRect(x: SX, y: SY, width: SWd, height: SHt)
let KS = SWd / 393
func D(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: SX + CGFloat(x) * KS, y: SY + CGFloat(y) * KS, width: CGFloat(w) * KS, height: CGFloat(h) * KS) }
func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: SX + CGFloat(x) * KS, y: SY + CGFloat(y) * KS) }

func rr(_ c: CGContext, _ r: CGRect, _ rad: CGFloat, fill: CGColor? = nil, stroke: CGColor? = nil, lw: CGFloat = 1) {
  let p = CGPath(roundedRect: r, cornerWidth: min(rad, r.width/2), cornerHeight: min(rad, r.height/2), transform: nil)
  if let f = fill { c.addPath(p); c.setFillColor(f); c.fillPath() }
  if let s = stroke { c.addPath(p); c.setStrokeColor(s); c.setLineWidth(lw); c.strokePath() }
}
func font(_ size: CGFloat, _ weight: CGFloat) -> CTFont {
  let traits = [kCTFontWeightTrait: weight] as CFDictionary
  let desc = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: "Inter", kCTFontTraitsAttribute: traits] as CFDictionary)
  let f = CTFontCreateWithFontDescriptor(desc, size, nil)
  return CTFontCopyFamilyName(f) as String == "Inter" ? f : CTFontCreateUIFontForLanguage(.system, size, nil)!
}
// single line text; x = left (or right edge when right == true), y = top of a line box of height lh (all video px). Returns the width.
@discardableResult
func line(_ c: CGContext, _ s: String, x: CGFloat, y: CGFloat, lh: CGFloat, size: CGFloat, color: CGColor, right: Bool = false, measureOnly: Bool = false) -> CGFloat {
  let attr = NSAttributedString(string: s, attributes: [kCTFontAttributeName as NSAttributedString.Key: font(size, 0), kCTForegroundColorAttributeName as NSAttributedString.Key: color])
  let ln = CTLineCreateWithAttributedString(attr); var a: CGFloat = 0, d: CGFloat = 0
  let w = CGFloat(CTLineGetTypographicBounds(ln, &a, &d, nil))
  if measureOnly || s.isEmpty { return s.isEmpty ? 0 : w }
  let x0 = right ? x - w : x
  c.saveGState(); c.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
  c.textPosition = CGPoint(x: x0, y: y + lh/2 + (a - d)/2); CTLineDraw(ln, c); c.restoreGState()
  return w
}

// ---- drawing images (context is flipped to top-left) ----
func drawImg(_ c: CGContext, _ im: CGImage, dx: CGFloat = 0, dy: CGFloat = 0, alpha: CGFloat = 1) {
  let r = screenRect.offsetBy(dx: dx, dy: dy)
  c.saveGState(); c.setAlpha(alpha); c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(im, in: CGRect(x: 0, y: 0, width: SWd, height: SHt)); c.restoreGState()
}
// a design-space region of an image, optionally moved by dy (video px)
func crop(_ c: CGContext, _ im: CGImage, _ r: CGRect, dx: CGFloat = 0, dy: CGFloat = 0, alpha: CGFloat = 1) {
  c.saveGState(); c.clip(to: r.offsetBy(dx: dx, dy: dy)); drawImg(c, im, dx: dx, dy: dy, alpha: alpha); c.restoreGState()
}
func pressed(_ c: CGContext, _ r: CGRect, radius: CGFloat = 0, alpha: CGFloat = 1) {
  rr(c, r, radius * KS, fill: rgb(0x0f2a44, 0.09 * alpha))
}
// fingertip like iOS "Show touches"; dt = time since the tap lands
func touch(_ c: CGContext, _ p: CGPoint, _ dt: Double, _ r: CGFloat) {
  if dt < -0.25 || dt > 0.6 { return }
  var a: CGFloat = 1, s: CGFloat = 1
  if dt < 0 { let k = CGFloat(ease((dt + 0.25) / 0.25)); a = k; s = 1.3 - 0.3 * k }
  else if dt < 0.22 { s = 1 - 0.1 * CGFloat(sin(dt / 0.22 * .pi)) }
  else { let k = CGFloat((dt - 0.22) / 0.38); a = 1 - k; s = 1 + 0.12 * k }
  if dt >= 0 && dt < 0.55 {
    let e = CGFloat(ease(dt / 0.55)), rr = r * (1 + 0.9 * e)
    c.setStrokeColor(CGColor(red: 0.06, green: 0.16, blue: 0.27, alpha: 0.28 * (1 - e))); c.setLineWidth(2)
    c.strokeEllipse(in: CGRect(x: p.x - rr, y: p.y - rr, width: 2*rr, height: 2*rr))
  }
  let R = r * s, rect = CGRect(x: p.x - R, y: p.y - R, width: 2*R, height: 2*R)
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 2), blur: 8, color: CGColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.18 * a))
  c.setFillColor(CGColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.2 * a)); c.fillEllipse(in: rect); c.restoreGState()
  c.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95 * a)); c.setLineWidth(2.2); c.strokeEllipse(in: rect.insetBy(dx: 1.1, dy: 1.1))
}

// ---- timeline (seconds; a tap time is when the finger lands) ----
let tRow = 1.3, push1 = (1.55, 2.05)
let tSelect = 3.0, sheetUp = (3.2, 3.6)
let tGrab = 4.5, sheetDown = (4.7, 5.35), RELEASE = 5.05, DRAG: CGFloat = 190   // finger on the grabber drags the sheet down 190 pt, lets go, the sheet slides away
let tInput = 5.9, kbUp = (6.05, 6.37)
let PER = 0.075
let word1 = Array("Vacuum cleaner"), w1 = 6.7
let tRet1 = w1 + Double(word1.count) * PER + 0.3
let word2 = Array("Dyson"), w2 = tRet1 + 0.45
let tRet2 = w2 + Double(word2.count) * PER + 0.3
let word3 = Array("Robo"), w3 = tRet2 + 0.45
let tSugg = w3 + Double(word3.count) * PER + 0.6, kbDown = (tSugg + 0.7, tSugg + 1.1)
let pops = [kbDown.1 + 0.35, kbDown.1 + 0.65, kbDown.1 + 0.95]   // Hoover, Stick vacuum, Cordless vacuum
let tApply = pops[2] + 1.3, pop = (tApply + 0.2, tApply + 0.7)
let END = pop.1 + 2.6, TOTAL = END   // ends on the Filters list, no loop back

let taps: [(Double, (Double, Double))] = [
  (tRow, (300, 252)), (tSelect, (300, 160)), (tInput, (196, 284)),
  (tRet1, (346, 748)), (tRet2, (346, 748)), (tSugg, (65, 538)), (tApply, (196, 788)),
]

// keyboard keys (design px, relative to the keyboard top at y 516)
let keyRects: [Character: (Double, Double)] = ["q":(3,52),"w":(42,52),"e":(82,52),"r":(121,52),"t":(160,52),"y":(200,52),"u":(239,52),"i":(278,52),"o":(317,52),"p":(357,52),
  "a":(23,105),"s":(62,105),"d":(101,105),"f":(141,105),"g":(180,105),"h":(219,105),"j":(258,105),"k":(298,105),"l":(337,105),
  "z":(62,158),"x":(101,158),"c":(141,158),"v":(180,158),"b":(219,158),"n":(258,158),"m":(298,158)]

// blank patch of the suggestion bar (pixels of s4a) — stretched over the bar while no suggestions apply
let barPatch = S4A.cropping(to: CGRect(x: 200, y: 1034, width: 40, height: 10))!

// typing state at time t: (typed text, letter index being pressed or nil, word)
func typing(_ t: Double) -> (String, Character?) {
  for (word, start, end) in [(word1, w1, tRet1), (word2, w2, tRet2), (word3, w3, tSugg)] where t >= start && t < end {
    let n = min(word.count, Int(floor((t - start) / PER)) + 1)
    let into = (t - start) - Double(n - 1) * PER
    let key: Character? = (n <= word.count && into < 0.07 && t - start < Double(word.count) * PER) ? Character(String(word[n - 1]).lowercased()) : nil
    return (String(word[0..<n]), key)
  }
  return ("", nil)
}

// the keyboard scene (Field Name with focus): s4a + chips + typed text + counter
func kbScene(_ c: CGContext, _ t: Double) {
  let k = CGFloat(navEase((t - kbUp.0) / (kbUp.1 - kbUp.0)))
  if k < 1 {
    drawImg(c, S2)
    crop(c, S4A, D(0, 0, 393, 435), alpha: k)
    c.setFillColor(WHITE); c.fill(D(0, 435 + (1 - Double(k)) * 312, 393, 417))
    crop(c, S4A, D(0, 435, 393, 81), dy: (1 - k) * 312 * KS)
    crop(c, S4A, D(0, 516, 393, 336), dy: (1 - k) * 336 * KS)
    pressed(c, D(20, 260, 353, 48), radius: 8, alpha: 1 - k)
  } else { drawImg(c, S4A) }
  let count = t >= tSugg + 0.1 ? 3 : t >= tRet2 + 0.05 ? 2 : t >= tRet1 + 0.05 ? 1 : 0
  if count == 0 {   // nothing added yet: Apply stays disabled and reset stays grey (as on s2)
    crop(c, S2, D(0, 750, 393, 102), dy: (-312 + (1 - Double(k)) * 312) * KS)
    crop(c, S2, D(330, 46, 63, 42))
  }
  // suggestions only while typing "Robo"
  if t < w3 || t >= tSugg + 0.1 { c.saveGState(); c.clip(to: D(0, 516, 393, 44)); c.interpolationQuality = .none
    let r = D(0, 516, 393, 44); c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(barPatch, in: CGRect(x: 0, y: 0, width: r.width, height: r.height)); c.restoreGState() }
  // chips pop in after Return
  func chip(_ r: CGRect, _ at: Double) {
    if t < at { return }
    let a = CGFloat(prog(t, at, at + 0.18)), s = 0.9 + 0.1 * a
    c.saveGState(); c.translateBy(x: r.midX, y: r.midY); c.scaleBy(x: s, y: s); c.translateBy(x: -r.midX, y: -r.midY)
    crop(c, S4, r.insetBy(dx: -1, dy: -1), alpha: a); c.restoreGState()
  }
  chip(D(20, 344, 160, 36), tRet1 + 0.05); chip(D(188, 344, 95, 36), tRet2 + 0.05)   // chips sit under the helper text
  if t >= tSugg + 0.1 {   // the picked suggestion becomes the 3rd chip (cut from s5, next row)
    let r = D(20, 388, 149, 36), a = CGFloat(prog(t, tSugg + 0.1, tSugg + 0.28)), s = 0.9 + 0.1 * a
    c.saveGState(); c.translateBy(x: r.midX, y: r.midY); c.scaleBy(x: s, y: s); c.translateBy(x: -r.midX, y: -r.midY)
    crop(c, S5, D(20, 388, 149, 36).insetBy(dx: -1, dy: -1), alpha: a); c.restoreGState()
  }
  // counter
  if count > 0 { c.setFillColor(WHITE); c.fill(D(300, 232, 76, 20)); line(c, "\(count) / 10", x: SX + 373 * KS, y: SY + 232 * KS, lh: 20 * KS, size: 14 * KS, color: MUTED, right: true) }
  // typed text + caret
  let (txt, key) = typing(t)
  let tx = SX + 33 * KS, ty = SY + 274 * KS
  let tw = line(c, txt, x: tx, y: ty, lh: 20 * KS, size: 16 * KS, color: INK)
  if k >= 1 && (!txt.isEmpty || fmod(t, 1.0) < 0.55) { c.setFillColor(rgb(0x536a82)); c.fill(CGRect(x: tx + tw + 1, y: ty - 1 * KS, width: 2, height: 22 * KS)) }
  if let ch = key, let kr = keyRects[ch] {
    rr(c, D(kr.0, 516 + kr.1, 33, 42), 5 * KS, fill: rgb(0x101828, 0.22))
  }
  // Return ("done") pressed
  for tr in [tRet1, tRet2] where t >= tr && t < tr + 0.15 { rr(c, D(302, 727, 88, 42), 5 * KS, fill: rgb(0x101828, 0.25)) }
  if t >= tSugg && t < tSugg + 0.15 { pressed(c, D(0, 516, 130, 44)) }
}

// s5 with only the first 3 chips, the other 3 pop in one by one
func s5State(_ c: CGContext, _ t: Double) {
  drawImg(c, S5)
  let rest = [D(177, 388, 101, 36), D(20, 432, 142, 36), D(170, 432, 168, 36)]
  var count = 3
  for (i, r) in rest.enumerated() {
    c.setFillColor(WHITE); c.fill(r.insetBy(dx: -2, dy: -2))
    if t >= pops[i] {
      count += 1
      let a = CGFloat(prog(t, pops[i], pops[i] + 0.18)), s = 0.9 + 0.1 * a
      c.saveGState(); c.translateBy(x: r.midX, y: r.midY); c.scaleBy(x: s, y: s); c.translateBy(x: -r.midX, y: -r.midY)
      crop(c, S5, r.insetBy(dx: -1, dy: -1), alpha: a); c.restoreGState()
    }
  }
  if count < 6 { c.setFillColor(WHITE); c.fill(D(300, 232, 76, 20)); line(c, "\(count) / 10", x: SX + 373 * KS, y: SY + 232 * KS, lh: 20 * KS, size: 14 * KS, color: MUTED, right: true) }
}

// the dim behind the sheet: s2 + the exact overlay colour (a patch of s3base) + the open select, so nothing crossfades
// overlay strength measured from s3base: a white pixel under the #101828 overlay
let dimAlpha: CGFloat = {
  var px = [UInt8](repeating: 0, count: 4)
  let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(S3B.cropping(to: CGRect(x: 400, y: 1300, width: 1, height: 1))!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
  return (255 - CGFloat(px[0])) / (255 - 16)
}()
func dimmed(_ c: CGContext, _ k: CGFloat) {
  drawImg(c, S2)
  c.setFillColor(rgb(0x101828, dimAlpha * k)); c.fill(screenRect)
  if k >= 0.999 { crop(c, S3B, D(18, 130, 357, 56)) }   // the select shows "open" (caret up) only while the sheet is fully up
}

// how far the sheet is pulled down (design pt): follows the finger, then slides away after release
func sheetOffset(_ t: Double) -> CGFloat {
  if t < sheetDown.0 { return 0 }
  if t < RELEASE { return DRAG * CGFloat(sin(clamp((t - sheetDown.0) / (RELEASE - sheetDown.0)) * .pi / 2)) }
  return DRAG + (510 - DRAG) * CGFloat(navEase((t - RELEASE) / (sheetDown.1 - RELEASE)))
}

func nav(_ c: CGContext, from: CGImage, to: CGImage, _ p: Double, push: Bool, press: CGRect?) {
  let k = CGFloat(navEase(p)), w = SWd
  func at(_ im: CGImage, _ dx: CGFloat, dim: CGFloat, shadow: Bool) {
    let r = screenRect.offsetBy(dx: dx, dy: 0)
    if shadow { c.saveGState(); c.setShadow(offset: CGSize(width: -6, height: 0), blur: 24, color: rgb(0x101828, 0.18)); c.setFillColor(WHITE); c.fill(r); c.restoreGState() }
    drawImg(c, im, dx: dx); if dim > 0 { c.setFillColor(rgb(0x101828, dim)); c.fill(r) }
  }
  if push { at(from, -0.3 * w * k, dim: 0.08 * k, shadow: false); if let pr = press { pressed(c, pr.offsetBy(dx: -0.3 * w * k, dy: 0)) }; at(to, w * (1 - k), dim: 0, shadow: true) }
  else { at(to, -0.3 * w * (1 - k), dim: 0.08 * (1 - k), shadow: false); at(from, w * k, dim: 0, shadow: true); if let pr = press { pressed(c, pr.offsetBy(dx: w * k, dy: 0), radius: 8) } }
  crop(c, to, D(0, 0, 393, 46))   // the status bar stays put
}

// same look as Shot I: warm background with a dot grid (28 px), cards with radius 28 at 330 px width
let RAD: CGFloat = 28 * SWd / 330
let bgImage: CGImage = {
  let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
  ctx.setFillColor(BG); ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
  ctx.setFillColor(DOT)
  var x: CGFloat = 14; while x < CGFloat(W) { var y: CGFloat = 14; while y < CGFloat(H) { ctx.fillEllipse(in: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)); y += 28 }; x += 28 }
  return ctx.makeImage()!
}()

func drawFrame(_ c: CGContext, _ t: Double) {
  c.draw(bgImage, in: CGRect(x: 0, y: 0, width: W, height: H))
  // light shadow like the shot cards (#101828 7% y10 b28 + 4% y2 b6, scaled to this screen size)
  let sk = SWd / 330
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 10 * sk), blur: 28 * sk, color: rgb(0x101828, 0.07)); rr(c, screenRect, RAD, fill: WHITE); c.restoreGState()
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 2 * sk), blur: 6 * sk, color: rgb(0x101828, 0.04)); rr(c, screenRect, RAD, fill: WHITE); c.restoreGState()
  c.saveGState(); c.addPath(CGPath(roundedRect: screenRect, cornerWidth: RAD, cornerHeight: RAD, transform: nil)); c.clip()
  let sheet = D(0, 342, 393, 510)
  if t < push1.0 { drawImg(c, S1); if t >= tRow { pressed(c, D(0, 228, 393, 48)) } }
  else if t < push1.1 { nav(c, from: S1, to: S2, (t - push1.0) / (push1.1 - push1.0), push: true, press: D(0, 228, 393, 48)) }
  else if t < sheetUp.0 { drawImg(c, S2); if t >= tSelect { pressed(c, D(20, 132, 353, 52), radius: 8) } }
  else if t < sheetUp.1 {
    let k = CGFloat(navEase((t - sheetUp.0) / (sheetUp.1 - sheetUp.0)))
    dimmed(c, k); crop(c, S3, sheet, dy: (1 - k) * sheet.height)
  }
  else if t < sheetDown.0 { dimmed(c, 1); crop(c, S3, sheet) }
  else if t < sheetDown.1 {
    let off = sheetOffset(t) * KS, k = off / sheet.height
    dimmed(c, 1 - k)
    crop(c, S3, sheet, dy: off)
  }
  else if t < kbUp.0 { drawImg(c, S2); if t >= tInput { pressed(c, D(20, 260, 353, 48), radius: 8) } }
  else if t < kbDown.0 { kbScene(c, t) }
  else if t < kbDown.1 {
    // the suggestion is added, the keyboard goes down and the list of values settles (s5)
    // keyboard down: the footer drops to the bottom, the list settles into the s5 layout
    let k = CGFloat(navEase((t - kbDown.0) / (kbDown.1 - kbDown.0)))
    c.saveGState(); c.clip(to: D(0, 0, 393, 435)); kbScene(c, kbDown.0); c.restoreGState()
    c.setFillColor(WHITE); c.fill(D(0, 435, 393, 417))
    c.saveGState(); c.setAlpha(k); c.beginTransparencyLayer(auxiliaryInfo: nil); c.clip(to: D(0, 88, 393, 659)); s5State(c, t); c.endTransparencyLayer(); c.restoreGState()
    crop(c, S4A, D(0, 435, 393, 81), dy: k * 312 * KS)
    crop(c, S4A, D(0, 516, 393, 336), dy: k * 336 * KS)
  }
  else if t < pop.0 { s5State(c, t); if t >= tApply { pressed(c, D(20, 764, 353, 48), radius: 8) } }
  else if t < pop.1 { nav(c, from: S5, to: S6, (t - pop.0) / (pop.1 - pop.0), push: false, press: D(20, 764, 353, 48)) }
  else {
    drawImg(c, S6)
    // the new summary row glows once so the eye lands on it
    let g = t - (pop.1 + 0.3)
    if g > 0 && g < 1.2 { c.setFillColor(rgb(0x536a82, 0.10 * CGFloat(sin(g / 1.2 * .pi)))); c.fill(D(0, 228, 393, 48)) }
  }
  c.restoreGState()
  for (tt, p) in taps { touch(c, P(p.0, p.1), t - tt, 22 * KS) }
  // drag: the finger lands on the sheet's grabber, pulls it down and lets go
  if t > tGrab - 0.25 && t < RELEASE + 0.3 {
    let a: CGFloat = t < tGrab ? CGFloat(ease((t - (tGrab - 0.25)) / 0.25)) : t > RELEASE ? 1 - CGFloat((t - RELEASE) / 0.3) : 1
    let y = 356 + Double(min(sheetOffset(t), DRAG))
    let p = P(196, y), R = 22 * KS * (t < tGrab ? 1.3 - 0.3 * a : 1)
    c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 2), blur: 8, color: CGColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.18 * a))
    c.setFillColor(CGColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 0.2 * a)); c.fillEllipse(in: CGRect(x: p.x - R, y: p.y - R, width: 2*R, height: 2*R)); c.restoreGState()
    c.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95 * a)); c.setLineWidth(2.2); c.strokeEllipse(in: CGRect(x: p.x - R, y: p.y - R, width: 2*R, height: 2*R).insetBy(dx: 1.1, dy: 1.1))
  }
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
// optional: dump stills at given seconds for checking (env FRAMES="1.4,3.4,...", into FRAMEDIR)
let checks = (ProcessInfo.processInfo.environment["FRAMES"] ?? "").split(separator: ",").compactMap { Double($0) }.map { Int($0 * Double(FPS)) }
let frameDir = ProcessInfo.processInfo.environment["FRAMEDIR"] ?? "/tmp"
func savePNG(_ img: CGImage, _ path: String, jpg: Bool = false) { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, (jpg ? UTType.jpeg : UTType.png).identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d) }
for f in 0..<n {
  while !input.isReadyForMoreMediaData { usleep(1000) }
  var pb: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
  CVPixelBufferLockBaseAddress(pb!, [])
  let c = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
  c.interpolationQuality = .high
  c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)
  drawFrame(c, Double(f) / Double(FPS))
  if f == Int(0.5 * Double(FPS)), let pp = posterPath, let img = c.makeImage() { savePNG(img, pp, jpg: pp.hasSuffix(".jpg")) }
  if checks.contains(f), let img = c.makeImage() { savePNG(img, "\(frameDir)/f\(String(format: "%05.2f", Double(f) / Double(FPS))).png") }
  CVPixelBufferUnlockBaseAddress(pb!, [])
  adaptor.append(pb!, withPresentationTime: CMTime(value: Int64(f), timescale: Int32(FPS)))
}
input.markAsFinished(); let sem = DispatchSemaphore(value: 0); writer.finishWriting { sem.signal() }; sem.wait()
print("frames", n, "seconds", TOTAL, "status", writer.status.rawValue, writer.error?.localizedDescription ?? "")
