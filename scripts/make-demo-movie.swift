#!/usr/bin/env swift
// Draws Fixtures/demo.mp4, the clip the demo plays: a ferry crossing at night, with quiet music. All of it is made here.
import AppKit
import AVFoundation

let output = URL(filePath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Fixtures/demo.mp4")
let (width, height, fps, seconds) = (1920, 1080, 24, 60)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// The same scattered numbers every run.
func scatter(_ index: Int, _ salt: Int) -> CGFloat {
    let x = sin(Double(index * 127 + salt * 311)) * 43758.5453
    return CGFloat(x - x.rounded(.down))
}

func hills(_ c: CGContext, base: CGFloat, rise: CGFloat, shift: CGFloat, _ hex: UInt32) {
    c.setFillColor(color(hex))
    c.move(to: CGPoint(x: 0, y: 0))
    for x in stride(from: 0, through: CGFloat(width), by: 12) {
        let p = (x + shift) / 420
        c.addLine(to: CGPoint(x: x, y: base + (sin(p) + sin(p * 2.3 + 1) * 0.5 + sin(p * 4.1 + 2) * 0.2) * rise))
    }
    c.addLine(to: CGPoint(x: CGFloat(width), y: 0))
    c.fillPath()
}

func wave(_ c: CGContext, base: CGFloat, size: CGFloat, speed: CGFloat, time: CGFloat, _ hex: UInt32) {
    c.setFillColor(color(hex))
    c.move(to: CGPoint(x: 0, y: 0))
    for x in stride(from: 0, through: CGFloat(width), by: 10) {
        c.addLine(to: CGPoint(x: x, y: base + sin(x / 130 + time * speed) * size + sin(x / 47 - time * speed * 0.6) * size * 0.35))
    }
    c.addLine(to: CGPoint(x: CGFloat(width), y: 0))
    c.fillPath()
}

func draw(_ c: CGContext, at time: CGFloat) {
    let (w, h) = (CGFloat(width), CGFloat(height)), horizon = h * 0.42
    let dawn = time / CGFloat(seconds)
    let sky = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [color(0x0E1917), color(0x24413A), color(0xC98350)] as CFArray, locations: [0, 0.62, 1])!
    c.drawLinearGradient(sky, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: horizon - 160 + dawn * 130), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    for star in 0..<110 {
        let blink = 0.35 + 0.3 * sin(time * (0.8 + scatter(star, 3)) + CGFloat(star))
        c.setFillColor(color(0xF6ECD2, blink * (1 - dawn * 0.7)))
        let r = 1 + scatter(star, 4) * 1.8
        c.fillEllipse(in: CGRect(x: scatter(star, 1) * w, y: horizon + 150 + scatter(star, 2) * (h - horizon - 150), width: r * 2, height: r * 2))
    }
    let moon = CGPoint(x: w * 0.70 + time * 1.2, y: h * 0.76 - time * 2.2)
    c.setFillColor(color(0xF4E7C3))
    c.fillEllipse(in: CGRect(x: moon.x - 82, y: moon.y - 82, width: 164, height: 164))
    hills(c, base: horizon + 46, rise: 38, shift: time * 5, 0x29453D)
    hills(c, base: horizon + 16, rise: 24, shift: 900 + time * 10, 0x1B302B)
    c.setFillColor(color(0x16302B))
    c.fill(CGRect(x: 0, y: 0, width: w, height: horizon))
    for strip in 0..<16 {
        let y = horizon - 14 - CGFloat(strip) * 26
        let length = 210 - CGFloat(strip) * 5 + sin(time * 1.7 + CGFloat(strip) * 1.9) * 46
        c.setFillColor(color(0xF4E7C3, 0.42 - CGFloat(strip) * 0.022))
        c.addPath(CGPath(roundedRect: CGRect(x: moon.x - length / 2 + sin(time * 1.1 + CGFloat(strip)) * 20, y: y, width: length, height: 7), cornerWidth: 3, cornerHeight: 3, transform: nil))
        c.fillPath()
    }
    wave(c, base: horizon - 96, size: 6, speed: 0.9, time: time, 0x122823)
    // The ferry rocks a little as it crosses.
    c.saveGState()
    c.translateBy(x: w * 0.12 + time * 15, y: horizon - 104 + sin(time * 1.3) * 5)
    c.rotate(by: sin(time * 0.9) * 0.008)
    c.setFillColor(color(0x0A1311))
    c.move(to: CGPoint(x: -20, y: 58)); c.addLine(to: CGPoint(x: 640, y: 58)); c.addLine(to: CGPoint(x: 580, y: -34)); c.addLine(to: CGPoint(x: 34, y: -34)); c.fillPath()
    for (deck, left, right) in [(0, 40, 570), (1, 110, 480), (2, 330, 450)] {
        let y = 58 + CGFloat(deck) * 60
        c.setFillColor(color(0x182723)); c.fill(CGRect(x: CGFloat(left), y: y, width: CGFloat(right - left), height: 60))
        for x in stride(from: left + 18, to: right - 26, by: 42) {
            let lit = scatter(x, deck + 9) < 0.82
            c.setFillColor(color(0xF6BE5B, lit ? 0.92 + 0.08 * sin(time * 3 + CGFloat(x)) : 0.14))
            c.fill(CGRect(x: CGFloat(x), y: y + 20, width: 24, height: 24))
        }
    }
    c.setFillColor(color(0xA8371F)); c.fill(CGRect(x: 190, y: 178, width: 52, height: 84))
    c.setFillColor(color(0x0A1311)); c.fill(CGRect(x: 190, y: 246, width: 52, height: 16))
    for puff in 0..<7 {
        let age = (time * 0.5 + CGFloat(puff)).truncatingRemainder(dividingBy: 7), r = 14 + age * 15
        c.setFillColor(color(0xCDBFA3, 0.20 * (1 - age / 7)))
        c.fillEllipse(in: CGRect(x: 216 - age * 62 - r, y: 270 + age * 30 - r, width: r * 2, height: r * 2))
    }
    c.restoreGState()
    wave(c, base: horizon - 168, size: 9, speed: 1.2, time: time, 0x0E201C)
    wave(c, base: horizon - 262, size: 13, speed: 1.5, time: time + 4, 0x0A1815)
    wave(c, base: horizon - 372, size: 17, speed: 1.9, time: time + 9, 0x060F0D)
    let fade = min(1, time / 1.5, (CGFloat(seconds) - time) / 1.5)
    if fade < 1 { c.setFillColor(color(0x000000, 1 - max(fade, 0))); c.fill(CGRect(x: 0, y: 0, width: w, height: h)) }
}

/// Slow chords and a few plucked notes, in stereo.
func music(_ rate: Double) -> [Float] {
    let chords: [[Double]] = [[110, 164.81, 220, 261.63], [87.31, 174.61, 220, 261.63], [130.81, 196, 246.94, 329.63], [98, 146.83, 196, 246.94]]
    let tune = [523.25, 659.25, 587.33, 440, 493.88, 523.25, 392, 440, 659.25, 587.33, 523.25, 493.88]
    let count = Int(rate) * seconds
    var sound = [Float](repeating: 0, count: count * 2)
    for index in 0..<count {
        let t = Double(index) / rate, bar = Int(t / 5) % 4, into = t.truncatingRemainder(dividingBy: 5)
        let swell = min(1, into / 1.4, (5 - into) / 1.4)
        var (left, right) = (0.0, 0.0)
        for (voice, f) in chords[bar].enumerated() {
            let tone = sin(2 * .pi * f * t) + 0.35 * sin(2 * .pi * f * 2.002 * t) + 0.12 * sin(2 * .pi * f * 3 * t)
            let pan = 0.35 + 0.1 * Double(voice)
            left += tone * swell * (1 - pan) * 0.075; right += tone * swell * pan * 0.075
        }
        for back in 0..<3 {
            let beat = Int(t / 1.25) - back
            guard beat >= 0 else { continue }
            let age = t - Double(beat) * 1.25, f = tune[beat % tune.count]
            let note = (sin(2 * .pi * f * age) + 0.3 * sin(4 * .pi * f * age)) * exp(-age * 1.9) * min(1, age * 160) * 0.07
            left += note * (beat % 2 == 0 ? 1 : 0.5); right += note * (beat % 2 == 0 ? 0.5 : 1)
        }
        let fade = min(1, t / 2, (Double(seconds) - t) / 2.5)
        sound[index * 2] = Float(left * fade); sound[index * 2 + 1] = Float(right * fade)
    }
    return sound
}

try? FileManager.default.removeItem(at: output)
let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
writer.shouldOptimizeForNetworkUse = true
let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: width, AVVideoHeightKey: height,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 1_400_000],
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
])
let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
    AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 128_000,
])
writer.add(video); writer.add(audio)
guard writer.startWriting() else { fatalError("\(writer.error!)") }
writer.startSession(atSourceTime: .zero)

let sound = music(48000)
var layout = AudioStreamBasicDescription(
    mSampleRate: 48000, mFormatID: kAudioFormatLinearPCM, mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
    mBytesPerPacket: 8, mFramesPerPacket: 1, mBytesPerFrame: 8, mChannelsPerFrame: 2, mBitsPerChannel: 32, mReserved: 0
)
var format: CMAudioFormatDescription?
CMAudioFormatDescriptionCreate(allocator: nil, asbd: &layout, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &format)

// Both tracks go in at once. The writer makes one wait for the other.
let both = DispatchGroup()
DispatchQueue.global().async(group: both) {
    for second in 0..<seconds {
        while !audio.isReadyForMoreMediaData { usleep(1000) }
        var block: CMBlockBuffer?
        let bytes = 48000 * 8
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil, customBlockSource: nil, offsetToData: 0, dataLength: bytes, flags: 0, blockBufferOut: &block)
        sound[(second * 96000)..<((second + 1) * 96000)].withUnsafeBytes {
            _ = CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block!, offsetIntoDestination: 0, dataLength: bytes)
        }
        var sample: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block!, formatDescription: format!, sampleCount: 48000, presentationTimeStamp: CMTime(value: CMTimeValue(second), timescale: 1), packetDescriptions: nil, sampleBufferOut: &sample)
        audio.append(sample!)
    }
    audio.markAsFinished()
}
for frame in 0..<(seconds * fps) {
    autoreleasepool {
        while !video.isReadyForMoreMediaData { usleep(1000) }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
        CVPixelBufferLockBaseAddress(buffer!, [])
        let c = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer!), width: width, height: height, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer!),
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )!
        draw(c, at: CGFloat(frame) / CGFloat(fps))
        CVPixelBufferUnlockBaseAddress(buffer!, [])
        adaptor.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
    }
}
video.markAsFinished()
both.wait()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
guard writer.status == .completed else { fatalError("\(writer.error!)") }
print("Wrote \(output.path())")
