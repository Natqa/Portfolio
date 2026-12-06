// Home tile cover for the CRN case study (4:3): the contract view in the back, the completed update dialog
// cut out and floating in front. Inputs: s1.png (contract view) and s7.png (complete form), 1856x1175, clean.
// Build: swiftc -O tools/crn-cover.swift -o x && ./x <dir with pngs> out.png [layers]
// With "layers" it also writes out-base.png (no dialog) and out-dialog.png (the dialog alone, transparent corners)
// so the home tile can float the dialog with CSS.
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Foundation

let dir = CommandLine.arguments[1], out = CommandLine.arguments[2]
let layers = CommandLine.arguments.count > 3 && CommandLine.arguments[3] == "layers"
let W = 1600, H = 1200
func load(_ n: String) -> CGImage { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: "\(dir)/\(n).png") as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }
func rgb(_ h: UInt32, _ a: CGFloat = 1) -> CGColor { CGColor(red: CGFloat((h>>16)&255)/255, green: CGFloat((h>>8)&255)/255, blue: CGFloat(h&255)/255, alpha: a) }
let contract = load("s1"), form = load("s7")
// the dialog inside s7 (pixels): measured in Figma
let dialog = form.cropping(to: CGRect(x: 520, y: 137, width: 816, height: 816))!

let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
c.interpolationQuality = .high
// work in top-left coordinates
c.translateBy(x: 0, y: CGFloat(H)); c.scaleBy(x: 1, y: -1)
// soft blue-grey background, a little lighter top-left
let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(0xe3e9f0), rgb(0xc3cfdb)] as CFArray, locations: [0, 1])!
c.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: CGFloat(W), y: CGFloat(H)), options: [])
c.setFillColor(rgb(0xffffff, 0.35)); c.fillEllipse(in: CGRect(x: -300, y: -380, width: 1100, height: 900))

func place(_ img: CGImage, _ r: CGRect, radius: CGFloat, shadow: CGFloat, alpha: CGFloat = 0.22) {
  let path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: shadow * 0.45), blur: shadow, color: rgb(0x14202b, alpha))
  c.addPath(path); c.setFillColor(rgb(0xffffff)); c.fillPath(); c.restoreGState()
  c.saveGState(); c.addPath(path); c.clip()
  c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(img, in: CGRect(x: 0, y: 0, width: r.width, height: r.height))
  c.restoreGState()
}
// contract view: large, anchored top-left, running off the right and bottom edges
let cw: CGFloat = 1380
place(contract, CGRect(x: 110, y: 150, width: cw, height: cw * 1175 / 1856), radius: 22, shadow: 60, alpha: 0.18)
func save(_ img: CGImage, _ path: String) { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d) }
if layers { save(c.makeImage()!, out.replacingOccurrences(of: ".png", with: "-base.png")) }
// the completed dialog floating in front, bottom-right
let dw: CGFloat = 700
place(dialog, CGRect(x: 800, y: 470, width: dw, height: dw), radius: 22, shadow: 80, alpha: 0.30)
save(c.makeImage()!, out)
if layers {
  // dialog alone at 2x its tile size, rounded corners transparent (the shadow is added in CSS)
  let s = 1400
  let dc = CGContext(data: nil, width: s, height: s, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
  dc.interpolationQuality = .high
  dc.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: s, height: s), cornerWidth: 44, cornerHeight: 44, transform: nil)); dc.clip()
  dc.draw(dialog, in: CGRect(x: 0, y: 0, width: s, height: s))
  save(dc.makeImage()!, out.replacingOccurrences(of: ".png", with: "-dialog.png"))
}
print("ok")
