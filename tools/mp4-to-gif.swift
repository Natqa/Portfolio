import AVFoundation
import ImageIO
import UniformTypeIdentifiers
let src = URL(fileURLWithPath: CommandLine.arguments[1]), dst = URL(fileURLWithPath: CommandLine.arguments[2])
let w = Int(CommandLine.arguments[3])!, fps = Double(CommandLine.arguments[4])!
let asset = AVURLAsset(url: src); let dur = CMTimeGetSeconds(asset.duration)
let gen = AVAssetImageGenerator(asset: asset); gen.requestedTimeToleranceBefore = .zero; gen.requestedTimeToleranceAfter = .zero
gen.maximumSize = CGSize(width: w, height: w)
let n = Int(dur * fps)
let d = CGImageDestinationCreateWithURL(dst as CFURL, UTType.gif.identifier as CFString, n, nil)!
CGImageDestinationSetProperties(d, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0/fps, kCGImagePropertyGIFUnclampedDelayTime: 1.0/fps]] as CFDictionary
for i in 0..<n { let img = try! gen.copyCGImage(at: CMTime(seconds: Double(i)/fps, preferredTimescale: 600), actualTime: nil); CGImageDestinationAddImage(d, img, frameProps) }
print(CGImageDestinationFinalize(d), n)
