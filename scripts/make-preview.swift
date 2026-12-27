#!/usr/bin/env swift
// Cuts build/preview/raw.mp4 into the App Store preview and two videos for ads. Run scripts/record-preview.sh first.
import AppKit
import AVFoundation
import CoreImage

let root = URL(filePath: FileManager.default.currentDirectoryPath)
let raw = AVURLAsset(url: root.appending(path: "build/preview/raw.mp4"))
let outputs = root.appending(path: "build/AppStore/video")
try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: true)

var marks: [String: Double] = [:]
for line in try String(contentsOf: root.appending(path: "build/preview/marks.txt"), encoding: .utf8).split(separator: "\n") {
    let parts = line.split(separator: " ")
    marks[String(parts[0])] = Double(parts[1])
}

struct Scene { let from, length: Double; let caption: String }
let scenes = [
    ("home", "Your library, at home on Apple TV"), ("movie", "A real page for every movie"),
    ("show", "Seasons, episodes, and what's next"), ("play", "The player you already know"),
].map { name, caption in
    // Playback opens on a spinner, and Home ends mid-scroll.
    let (skip, trim) = (name == "play" ? 1.4 : 0, name == "home" ? 0.5 : 0)
    return Scene(from: marks[name]! - marks["start"]! + skip, length: min(marks[name + "-end"]! - marks[name]! - skip - trim, 7.4), caption: caption)
}
let (fps, fade) = (30, 0.4)
let storyLength = scenes.map(\.length).reduce(0, +) - fade * Double(scenes.count - 1)
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func canvas(_ size: CGSize, data: UnsafeMutableRawPointer? = nil, row: Int = 0) -> CGContext {
    CGContext(
        data: data, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: row, space: srgb,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    )!
}

func write(_ text: String, in c: CGContext, center: CGPoint, size: CGFloat, width: CGFloat, font: String = "Charter-Bold", _ hex: UInt32 = 0xFBF1E0) {
    let style = NSMutableParagraphStyle()
    style.alignment = .center
    let string = NSAttributedString(string: text, attributes: [
        .font: NSFont(name: font, size: size)!, .foregroundColor: NSColor(cgColor: color(hex))!, .paragraphStyle: style,
    ])
    let box = string.boundingRect(with: CGSize(width: width, height: 2000), options: .usesLineFragmentOrigin)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
    string.draw(with: CGRect(x: center.x - width / 2, y: center.y - box.height / 2, width: width, height: box.height), options: .usesLineFragmentOrigin)
    NSGraphicsContext.restoreGraphicsState()
}

let icon: CGImage = {
    let folder = root.appending(path: "App/Assets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon - App Store.imagestack")
    let c = canvas(CGSize(width: 1280, height: 768))
    for layer in ["Back", "Middle", "Front"] {
        let file = folder.appending(path: "\(layer).imagestacklayer/Content.imageset/1x.png")
        c.draw(NSBitmapImageRep(data: try! Data(contentsOf: file))!.cgImage!, in: CGRect(x: 0, y: 0, width: 1280, height: 768))
    }
    return c.makeImage()!
}()

/// The same dark room and gold light as the icon.
func backdrop(_ c: CGContext, _ size: CGSize) {
    c.setFillColor(color(0x0B0704)); c.fill(CGRect(origin: .zero, size: size))
    let gold = CGGradient(colorsSpace: srgb, colors: [color(0x8A5C26), color(0x3E2712), color(0x0B0704)] as CFArray, locations: [0, 0.45, 1])!
    let middle = CGPoint(x: size.width / 2, y: size.height * 0.5)
    c.drawRadialGradient(gold, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: max(size.width, size.height) * 0.62, options: .drawsAfterEndLocation)
}

let frames = AVAssetImageGenerator(asset: raw)
frames.maximumSize = CGSize(width: 1920, height: 1080)
frames.requestedTimeToleranceBefore = .zero
frames.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 30)

func frame(at seconds: Double) -> CGImage {
    var image: CGImage?
    let done = DispatchSemaphore(value: 0)
    frames.generateCGImageAsynchronously(for: CMTime(seconds: seconds, preferredTimescale: 6000)) { found, _, error in
        image = found
        if let error { print("No frame at \(seconds): \(error.localizedDescription)") }
        done.signal()
    }
    done.wait()
    return image!
}

/// Which scenes show at a moment, and how strongly.
func showing(_ time: Double) -> [(scene: Scene, into: Double, alpha: Double)] {
    var begin = 0.0
    var result: [(Scene, Double, Double)] = []
    for (index, scene) in scenes.enumerated() {
        let into = time - begin
        if into >= 0, into < scene.length { result.append((scene, into, index == 0 ? 1 : min(1, into / fade))) }
        begin += scene.length - fade
    }
    return result
}

func drawFootage(_ c: CGContext, _ time: Double, in box: CGRect) {
    for (scene, into, alpha) in showing(time) {
        c.setAlpha(alpha)
        c.draw(frame(at: scene.from + into), in: box)
    }
    c.setAlpha(1)
}

func caption(_ time: Double) -> (text: String, alpha: Double)? {
    guard let (scene, into, _) = showing(time).last else { return nil }
    return (scene.caption, min(1, max(0, into - 0.2) / 0.4, max(0, scene.length - fade - into) / 0.3))
}

func make(_ name: String, size: CGSize, length: Double, draw: (CGContext, Double) -> Void) throws {
    let url = outputs.appending(path: name)
    try? FileManager.default.removeItem(at: url)
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 11_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264High40, AVVideoExpectedSourceFrameRateKey: fps,
        ] as [String: Any],
        AVVideoColorPropertiesKey: [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
    ])
    let pixels = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: size.width, kCVPixelBufferHeightKey as String: size.height,
    ])
    let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 256_000,
    ])
    writer.add(video); writer.add(audio)
    guard writer.startWriting() else { throw writer.error! }
    writer.startSession(atSourceTime: .zero)

    // The demo's own music, faded out at the end.
    let song = AVURLAsset(url: root.appending(path: "Fixtures/demo.mp4"))
    let found = DispatchSemaphore(value: 0)
    var track: AVAssetTrack!
    song.loadTracks(withMediaType: .audio) { tracks, _ in track = tracks!.first!; found.signal() }
    found.wait()
    let reader = try AVAssetReader(asset: song)
    reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: length, preferredTimescale: 48000))
    let mix = AVMutableAudioMix()
    let level = AVMutableAudioMixInputParameters(track: track)
    level.setVolume(1, at: .zero)
    level.setVolumeRamp(fromStartVolume: 1, toEndVolume: 0, timeRange: CMTimeRange(start: CMTime(seconds: length - 1.8, preferredTimescale: 600), duration: CMTime(seconds: 1.8, preferredTimescale: 600)))
    mix.inputParameters = [level]
    let sound = AVAssetReaderAudioMixOutput(audioTracks: [track], audioSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false,
    ])
    sound.audioMix = mix
    reader.add(sound)
    reader.startReading()
    let both = DispatchGroup()
    DispatchQueue.global().async(group: both) {
        while let sample = sound.copyNextSampleBuffer() {
            while !audio.isReadyForMoreMediaData { usleep(1000) }
            audio.append(sample)
        }
        audio.markAsFinished()
    }
    for index in 0..<Int(length * Double(fps)) {
        autoreleasepool {
            while !video.isReadyForMoreMediaData { usleep(1000) }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pixels.pixelBufferPool!, &buffer)
            CVPixelBufferLockBaseAddress(buffer!, [])
            let c = canvas(size, data: CVPixelBufferGetBaseAddress(buffer!), row: CVPixelBufferGetBytesPerRow(buffer!))
            c.interpolationQuality = .high
            draw(c, Double(index) / Double(fps))
            CVPixelBufferUnlockBaseAddress(buffer!, [])
            pixels.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: CMTimeScale(fps)))
        }
    }
    video.markAsFinished()
    both.wait()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed else { throw writer.error! }
    print("\(name): \(Int(size.width))x\(Int(size.height)), \(String(format: "%.1f", length)) seconds")
}

// Full screen, because Apple only accepts footage of the app itself here.
let wide = CGSize(width: 1920, height: 1080)
let shade = CGGradient(colorsSpace: srgb, colors: [color(0x000000, 0.92), color(0x000000, 0.72), color(0x000000, 0)] as CFArray, locations: [0, 0.45, 1])!
try make("app-preview.mp4", size: wide, length: storyLength) { c, time in
    drawFootage(c, time, in: CGRect(origin: .zero, size: wide))
    if let (text, alpha) = caption(time), alpha > 0 {
        c.setAlpha(alpha)
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        // The player keeps its controls at the bottom.
        let atTop = text == scenes.last?.caption
        c.drawLinearGradient(shade, start: CGPoint(x: 0, y: atTop ? 1080 : 0), end: CGPoint(x: 0, y: atTop ? 780 : 300), options: [])
        write(text, in: c, center: CGPoint(x: 960, y: atTop ? 980 : 100), size: 66, width: 1700)
        c.endTransparencyLayer()
        c.setAlpha(1)
    }
}

/// Footage in a frame, with the name above and a closing card.
func ad(_ name: String, _ size: CGSize) throws {
    let card = 3.0, w = size.width, h = size.height
    let still = canvas(size)
    backdrop(still, size)
    let ground = still.makeImage()!
    let box = CGRect(x: w * 0.035, y: h * 0.5 - w * 0.93 * 9 / 32 - h * 0.01, width: w * 0.93, height: w * 0.93 * 9 / 16)
    try make(name, size: size, length: storyLength + card) { c, time in
        c.draw(ground, in: CGRect(origin: .zero, size: size))
        let closing = min(1, max(0, time - storyLength + 0.5) / 0.5)
        if closing < 1 {
            c.setAlpha(1 - closing)
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            c.saveGState()
            c.addPath(CGPath(roundedRect: box, cornerWidth: 22, cornerHeight: 22, transform: nil)); c.clip()
            drawFootage(c, min(time, storyLength - 0.05), in: box)
            c.restoreGState()
            c.addPath(CGPath(roundedRect: box, cornerWidth: 22, cornerHeight: 22, transform: nil))
            c.setStrokeColor(color(0xE2B366, 0.55)); c.setLineWidth(3); c.strokePath()
            write("NightFin", in: c, center: CGPoint(x: w / 2, y: min((box.maxY + h) / 2, box.maxY + 150)), size: h > w ? 108 : 76, width: w, 0xF2C879)
            if let (text, alpha) = caption(time), alpha > 0 {
                c.setAlpha(alpha)
                write(text, in: c, center: CGPoint(x: w / 2, y: max(box.minY / 2, box.minY - 170)), size: h > w ? 72 : 60, width: w * 0.86)
            }
            c.endTransparencyLayer()
        }
        if closing > 0 {
            c.setAlpha(closing)
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            let art = CGRect(x: w / 2 - 280, y: h / 2 + 20, width: 560, height: 336)
            c.saveGState()
            c.addPath(CGPath(roundedRect: art, cornerWidth: 44, cornerHeight: 44, transform: nil)); c.clip()
            c.draw(icon, in: art)
            c.restoreGState()
            write("NightFin", in: c, center: CGPoint(x: w / 2, y: h / 2 - 70), size: 104, width: w)
            write("A native app for Apple TV.\nWorks with Jellyfin.", in: c, center: CGPoint(x: w / 2, y: h / 2 - 210), size: 44, width: w * 0.9, font: "AvenirNext-Medium", 0xE9D9BD)
            // Apple asks for this at the end of a video that names one of its products.
            write(
                "Apple TV is a trademark of Apple Inc., registered in the U.S. and other countries and regions.", in: c,
                center: CGPoint(x: w / 2, y: 70), size: 20, width: w * 0.94, font: "AvenirNext-Medium", 0x9A835F
            )
            c.endTransparencyLayer()
        }
        c.setAlpha(1)
    }
}
try ad("ad-square.mp4", CGSize(width: 1080, height: 1080))
try ad("ad-vertical.mp4", CGSize(width: 1080, height: 1920))
