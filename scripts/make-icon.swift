#!/usr/bin/env swift
// Draws the app icon and Top Shelf pictures into App/Assets.xcassets. Run it after changing the design.
import AppKit

let root = URL(filePath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "App/Assets.xcassets")
let brand = root.appending(path: "App Icon & Top Shelf Image.brandassets")

let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
    CGGradient(colorsSpace: rgb, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))!
}

func fill(_ c: CGContext, _ path: CGPath, _ g: CGGradient, from: CGPoint, to: CGPoint) {
    c.saveGState()
    c.addPath(path)
    c.clip()
    c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    c.restoreGState()
}

func edge(_ path: CGPath, _ width: CGFloat) -> CGPath {
    path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 4)
}

let whole: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

/// A dark room with gold light coming from behind the disc.
func background(_ c: CGContext, _ size: CGSize) {
    let (w, h) = (size.width, size.height)
    c.setFillColor(color(0x0B0704))
    c.fill(CGRect(origin: .zero, size: size))
    let light = CGPoint(x: w / 2 + h * 0.10, y: h * 0.62)
    c.drawRadialGradient(
        gradient([(0, color(0xE2A84C)), (0.32, color(0xA8722E)), (0.62, color(0x4A2F15)), (1, color(0x0B0704))]),
        startCenter: light, startRadius: 0, endCenter: light, endRadius: h * 1.05, options: whole
    )
    // Falls away toward the bottom and the left.
    c.drawLinearGradient(
        gradient([(0, color(0x050302, 0.85)), (0.55, color(0x050302, 0))]), start: .zero, end: CGPoint(x: w * 0.55, y: h * 0.75), options: whole
    )
}

/// A dark disc in front of the light, lit along its upper edge.
func disc(_ c: CGContext, _ size: CGSize) {
    let h = size.height, r = h * 0.38
    let center = CGPoint(x: size.width / 2, y: h / 2)
    let circle = CGPath(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2), transform: nil)
    let (top, bottom) = (CGPoint(x: center.x + r * 0.6, y: center.y + r), CGPoint(x: center.x - r * 0.6, y: center.y - r))
    fill(c, circle, gradient([(0, color(0x4A3520)), (0.5, color(0x2A1D11)), (1, color(0x140D07))]), from: top, to: bottom)
    fill(
        c, edge(circle, h * 0.012), gradient([(0, color(0xFFE3A6)), (0.35, color(0xD59A45, 0.75)), (0.75, color(0x8A5A24, 0.1)), (1, color(0xC98F3E, 0.35))]),
        from: top, to: bottom
    )
}

/// A glass play button whose lower edge sweeps in like a fin.
func fin(_ c: CGContext, _ size: CGSize) {
    let h = size.height * 0.45
    let move = CGAffineTransform(translationX: size.width / 2 - h * 0.41, y: size.height / 2 - h / 2).scaledBy(x: h, y: h)
    let shape = CGMutablePath()
    shape.move(to: CGPoint(x: 0.03, y: 0.95))
    shape.addQuadCurve(to: CGPoint(x: 0.98, y: 0.44), control: CGPoint(x: 0.66, y: 0.86))
    shape.addQuadCurve(to: CGPoint(x: 0.10, y: 0.03), control: CGPoint(x: 0.42, y: 0.42))
    shape.addQuadCurve(to: CGPoint(x: 0.03, y: 0.95), control: CGPoint(x: 0.20, y: 0.50))
    shape.closeSubpath()
    // Rounds the corners. Done large, because path math is coarse at small sizes.
    var large = CGAffineTransform(scaleX: 1000, y: 1000)
    let big = shape.copy(using: &large)!
    var back = move.scaledBy(x: 0.001, y: 0.001)
    let path = big.union(edge(big, 110)).copy(using: &back)!
    let box = path.boundingBox
    let (top, bottom) = (CGPoint(x: box.minX + h * 0.2, y: box.maxY), CGPoint(x: box.midX, y: box.minY))

    // Only the shadow, drawn from outside so the glass stays clear.
    c.saveGState()
    c.addRect(CGRect(origin: .zero, size: size))
    c.addPath(path)
    c.clip(using: .evenOdd)
    c.setShadow(offset: CGSize(width: 0, height: -h * 0.06 * c.ctm.a), blur: h * 0.20 * c.ctm.a, color: color(0x000000, 0.8))
    c.addPath(path)
    c.setFillColor(color(0x000000))
    c.fillPath()
    c.restoreGState()

    // The body is see-through in the middle.
    fill(
        c, path, gradient([(0, color(0xFFF1D2, 0.88)), (0.38, color(0xF2BE66, 0.66)), (0.70, color(0xC9842B, 0.52)), (1, color(0xFFC766, 0.82))]),
        from: top, to: bottom
    )
    // Light gathers just inside the edge, as it does in thick glass.
    c.saveGState()
    c.addPath(path)
    c.clip()
    for step in 1...40 {
        c.addPath(path)
        c.setStrokeColor(color(0xFFDFA3, 0.028))
        c.setLineWidth(h * 0.26 * CGFloat(step) / 40)
        c.strokePath()
    }
    c.restoreGState()
    // A crisp rim, strongest at the top left and bottom right.
    fill(
        c, edge(path, h * 0.018), gradient([(0, color(0xFFFFFF, 1)), (0.42, color(0xFFE7B5, 0.25)), (0.6, color(0xFFE7B5, 0.25)), (1, color(0xFFFFFF, 0.9))]),
        from: CGPoint(x: box.minX, y: box.maxY), to: CGPoint(x: box.maxX, y: box.minY)
    )
}

typealias Draw = (CGContext, CGSize) -> Void

func picture(_ size: CGSize, scale: CGFloat, opaque: Bool, _ layers: [Draw]) -> Data {
    let info = opaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast
    let c = CGContext(
        data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
        space: rgb, bitmapInfo: info.rawValue
    )!
    c.scaleBy(x: scale, y: scale)
    layers.forEach { $0(c, size) }
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

func write(_ json: [String: Any], to folder: URL) throws {
    var json = json
    json["info"] = ["author": "xcode", "version": 1]
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]).write(to: folder.appending(path: "Contents.json"))
}

func imageSet(_ folder: URL, _ size: CGSize, scales: [Int], opaque: Bool, _ layers: [Draw]) throws {
    try write(["images": scales.map { ["idiom": "tv", "scale": "\($0)x", "filename": "\($0)x.png"] }], to: folder)
    for scale in scales {
        try picture(size, scale: CGFloat(scale), opaque: opaque, layers).write(to: folder.appending(path: "\(scale)x.png"))
    }
}

func icon(_ name: String, _ size: CGSize, scales: [Int]) throws {
    let stack = brand.appending(path: "\(name).imagestack")
    let layers: [(String, Draw, Bool)] = [("Front", fin, false), ("Middle", disc, false), ("Back", background, true)]
    try write(["layers": layers.map { ["filename": "\($0.0).imagestacklayer"] }], to: stack)
    for (layer, draw, opaque) in layers {
        let folder = stack.appending(path: "\(layer).imagestacklayer")
        try write([:], to: folder)
        try imageSet(folder.appending(path: "Content.imageset"), size, scales: scales, opaque: opaque, [draw])
    }
}

try? FileManager.default.removeItem(at: brand)
try write([:], to: root)
try icon("App Icon - App Store", CGSize(width: 1280, height: 768), scales: [1])
try icon("App Icon", CGSize(width: 400, height: 240), scales: [1, 2])
let all: [Draw] = [background, disc, fin]
try imageSet(brand.appending(path: "Top Shelf Image Wide.imageset"), CGSize(width: 2320, height: 720), scales: [1, 2], opaque: true, all)
try imageSet(brand.appending(path: "Top Shelf Image.imageset"), CGSize(width: 1920, height: 720), scales: [1, 2], opaque: true, all)
try write(["assets": [
    ["filename": "App Icon - App Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"],
    ["filename": "App Icon.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"],
    ["filename": "Top Shelf Image Wide.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"],
    ["filename": "Top Shelf Image.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"],
]], to: brand)
if CommandLine.arguments.count > 1 {
    try picture(CGSize(width: 1280, height: 768), scale: 1, opaque: true, all).write(to: URL(filePath: CommandLine.arguments[1]))
}
