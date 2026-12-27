import SwiftUI

/// Stand-in artwork drawn from an item's title. The same title always gets the same picture.
struct DrawnArtwork: View {
    let item: MediaItem
    let shape: Artwork.Shape

    var body: some View {
        // Behind its page, an episode shows its show.
        let scene = DrawnScene(title: shape == .wide ? item.title : item.shelfTitle)
        ZStack(alignment: .bottomLeading) {
            Canvas(rendersAsynchronously: false) { context, size in scene.draw(in: context, size: size) }
            // A movie's page already shows its name.
            if shape != .backdrop {
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: UnitPoint(x: 0.5, y: 0.55), endPoint: .bottom)
                Text(shape == .wide ? item.title : item.shelfTitle)
                    .font(.system(size: shape == .poster ? 27 : 34, weight: .bold, design: .serif))
                    .foregroundStyle(Color(hex: 0xFBF1E0))
                    .multilineTextAlignment(.leading)
                    .padding(20)
                    .padding(.bottom, item.progress == nil ? 0 : 20)
            }
        }
        .frame(width: shape.size.width, height: shape.size.height)
        .clipped()
    }
}

/// One landscape: sky, a sun or moon, hills, and something in front of them.
struct DrawnScene {
    enum Subject: CaseIterable {
        case lighthouse, ferry, road, lanterns, city, pines, orchard, plane, house, map, stage, river
    }

    struct Palette {
        let sky, horizon, sun, far, near, light: Color
    }

    let subject: Subject
    let palette: Palette
    let seed: Int

    init(title: String) {
        // String.hashValue changes every launch, which would make screenshots unstable.
        seed = title.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) % 9973 }
        let known = Self.known[title]
        subject = known?.0 ?? Subject.allCases[seed % Subject.allCases.count]
        palette = Self.palettes[(known?.1 ?? seed / 13) % Self.palettes.count]
    }

    /// Pictures picked by hand for the demo library.
    private static let known: [String: (Subject, Int)] = [
        "The Salt Road": (.road, 0), "Night Ferry": (.ferry, 1), "Paper Lanterns": (.lanterns, 2), "Harbor Lights": (.lighthouse, 3),
        "Low Winter Sun": (.pines, 4), "The Long Orchard": (.orchard, 5), "Copper Sky": (.plane, 0), "A Quiet Tuesday": (.house, 6),
        "North of Here": (.pines, 3), "The Understudy": (.stage, 2), "Glass River": (.river, 6), "Last Call at Maro's": (.city, 1),
        "The Cartographers": (.map, 5), "Small Hours": (.city, 3), "Saltwater County": (.lighthouse, 0),
        "New Ink": (.map, 0), "Contour Lines": (.river, 5), "The Disputed Island": (.lighthouse, 4), "Projection": (.stage, 6), "Fold Here": (.road, 3),
        "The Night Bus": (.road, 1), "Signal Fires": (.pines, 0), "Room Service": (.house, 1),
        "Undertow": (.ferry, 3), "The Second Match": (.lanterns, 0), "Do Not Disturb": (.stage, 2),
    ]

    private static let palettes = [
        Palette(sky: 0xB4512B, horizon: 0xF0B263, sun: 0xFBE3B0, far: 0x8C3B24, near: 0x2A120D, light: 0xFFD98A),
        Palette(sky: 0x14211F, horizon: 0x3E5A4C, sun: 0xF1E6C4, far: 0x213730, near: 0x0A1211, light: 0xF6BE5B),
        Palette(sky: 0x5B1B1B, horizon: 0xB23A2B, sun: 0xF2B84B, far: 0x451313, near: 0x1C0808, light: 0xFFC965),
        Palette(sky: 0x1F3B3A, horizon: 0xD98B5F, sun: 0xF7D9A0, far: 0x2C4B47, near: 0x0C1918, light: 0xFFD98A),
        Palette(sky: 0xCFC4B0, horizon: 0xEFE3CB, sun: 0xE4572E, far: 0x8E8F82, near: 0x23292A, light: 0xFFE2A8),
        Palette(sky: 0xC8A24B, horizon: 0xF0DDA0, sun: 0xFFF5D8, far: 0x6E7A3C, near: 0x20290F, light: 0xF9D77E),
        Palette(sky: 0x7E9384, horizon: 0xE7D9B4, sun: 0xF4EBD0, far: 0x4D6A5F, near: 0x14231F, light: 0xF5C56B),
    ]

    func draw(in context: GraphicsContext, size: CGSize) {
        let (w, h) = (size.width, size.height)
        // Everything scales with the shorter side, so posters and wide pictures match.
        let u = min(w, h) / 100
        var random = SeededRandom(seed: UInt64(seed))
        let horizon = h * (w > h ? 0.62 : 0.58)
        let sunX = w * (w > h ? 0.70 : 0.62) + CGFloat(random.next(in: -6...6)) * u

        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(Gradient(colors: [palette.sky, palette.horizon]), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon * 1.05))
        )
        if subject == .stage { return drawStage(context, size, u) }
        if subject == .map { return drawMap(context, size, u, &random) }

        let isLow = subject == .road || subject == .pines || subject == .ferry
        circle(context, CGPoint(x: sunX, y: isLow ? horizon - 14 * u : h * 0.27), (isLow ? 21 : 15) * u, palette.sun)

        let isSea = subject == .ferry || subject == .lighthouse
        if isSea {
            context.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)), with: .color(palette.far))
            // The light on the water, broken into strips.
            for step in 0..<9 {
                let y = horizon + (3 + CGFloat(step) * 4.2) * u
                let length = 30 - CGFloat(step) * 2.2 + CGFloat(random.next(in: -5...5))
                let left = sunX + (CGFloat(random.next(in: -4...4)) - length / 2) * u
                let strip = CGRect(x: left, y: y, width: length * u, height: 1.1 * u)
                context.fill(Path(roundedRect: strip, cornerRadius: u), with: .color(palette.sun.opacity(0.55 - Double(step) * 0.05)))
            }
        } else {
            hills(context, size, base: horizon - 6 * u, height: 17 * u, color: palette.far.mix(with: palette.horizon, by: 0.45), &random)
            hills(context, size, base: horizon + 4 * u, height: 12 * u, color: palette.far, &random)
        }

        switch subject {
        case .lighthouse: drawLighthouse(context, size, u, horizon, &random)
        case .ferry: drawFerry(context, size, u, horizon, &random)
        case .road: drawRoad(context, size, u, horizon, sunX)
        case .lanterns: drawLanterns(context, size, u, horizon, &random)
        case .city: drawCity(context, size, u, horizon, &random)
        case .pines: drawPines(context, size, u, horizon, &random)
        case .orchard: drawOrchard(context, size, u, horizon)
        case .plane: drawPlane(context, size, u, horizon, &random)
        case .house: drawHouse(context, size, u, horizon, &random)
        case .river: drawRiver(context, size, u, horizon, &random)
        case .map, .stage: break
        }
    }

    // MARK: Pieces

    private func circle(_ context: GraphicsContext, _ center: CGPoint, _ radius: CGFloat, _ color: Color) {
        context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
    }

    private func polygon(_ context: GraphicsContext, _ points: [CGPoint], _ color: Color) {
        context.fill(Path { $0.addLines(points); $0.closeSubpath() }, with: .color(color))
    }

    private func hills(
        _ context: GraphicsContext, _ size: CGSize, base: CGFloat, height: CGFloat, color: Color, _ random: inout SeededRandom
    ) {
        let waves = (0..<3).map { step in (CGFloat(random.next(in: 0...6.28)), CGFloat(random.next(in: 0.7...1.3)) * CGFloat(step + 1)) }
        let path = Path { path in
            path.move(to: CGPoint(x: 0, y: size.height))
            for step in 0...80 {
                let x = CGFloat(step) / 80
                var rise: CGFloat = 0
                for (index, wave) in waves.enumerated() {
                    rise += sin(x * 5 * wave.1 + wave.0) / (CGFloat(index) + 1.5)
                }
                path.addLine(to: CGPoint(x: x * size.width, y: base - rise * height * 0.6))
            }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
        }
        context.fill(path, with: .color(color))
    }

    private func drawLighthouse(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        let x = size.width * (size.width > size.height ? 0.80 : 0.72), foot = horizon + 12 * u, top = foot - 52 * u
        let lamp = CGPoint(x: x, y: top - 3 * u)
        polygon(context, [lamp, CGPoint(x: -10 * u, y: lamp.y - 22 * u), CGPoint(x: -10 * u, y: lamp.y + 12 * u)], palette.light.opacity(0.35))
        polygon(context, [
            CGPoint(x: x - 34 * u, y: size.height), CGPoint(x: x - 20 * u, y: foot + 8 * u), CGPoint(x: x - 9 * u, y: foot),
            CGPoint(x: x + 12 * u, y: foot - 2 * u), CGPoint(x: size.width + u, y: foot + 9 * u), CGPoint(x: size.width + u, y: size.height),
        ], palette.near)
        for band in 0..<5 {
            let (a, b) = (CGFloat(band) / 5, CGFloat(band + 1) / 5)
            let (wa, wb) = ((4.2 + a * 2.8) * u, (4.2 + b * 2.8) * u)
            polygon(context, [
                CGPoint(x: x - wa, y: top + (foot - top) * a), CGPoint(x: x + wa, y: top + (foot - top) * a),
                CGPoint(x: x + wb, y: top + (foot - top) * b), CGPoint(x: x - wb, y: top + (foot - top) * b),
            ], band.isMultiple(of: 2) ? Color(hex: 0xF3E6CC) : Color(hex: 0xA8371F))
        }
        context.fill(Path(CGRect(x: x - 6 * u, y: top - 1.2 * u, width: 12 * u, height: 2 * u)), with: .color(palette.near))
        context.fill(Path(CGRect(x: x - 3 * u, y: top - 7 * u, width: 6 * u, height: 6 * u)), with: .color(palette.light))
        polygon(context, [CGPoint(x: x - 4.5 * u, y: top - 7 * u), CGPoint(x: x + 4.5 * u, y: top - 7 * u), CGPoint(x: x, y: top - 12 * u)], palette.near)
    }

    private func drawFerry(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        let x = size.width * 0.56, y = horizon + 9 * u
        for (level, half) in [(0, 25.0), (1, 18.0), (2, 8.0)] {
            let deck = CGRect(x: x - half * u, y: y - CGFloat(level + 1) * 7 * u, width: half * 2 * u, height: 7.2 * u)
            context.fill(Path(deck), with: .color(palette.near.mix(with: palette.far, by: 0.25)))
            for window in 0..<Int(half / 2.4) {
                let light = CGRect(x: deck.minX + (2 + CGFloat(window) * 4.6) * u, y: deck.minY + 2.2 * u, width: 2.4 * u, height: 2.6 * u)
                context.fill(Path(light), with: .color(palette.light.opacity(random.next(in: 0...1) < 0.8 ? 1 : 0.2)))
            }
        }
        context.fill(Path(CGRect(x: x + 2 * u, y: y - 30 * u, width: 5 * u, height: 10 * u)), with: .color(Color(hex: 0xA8371F)))
        polygon(context, [
            CGPoint(x: x - 34 * u, y: y - u), CGPoint(x: x + 35 * u, y: y - u), CGPoint(x: x + 28 * u, y: y + 9 * u), CGPoint(x: x - 29 * u, y: y + 9 * u),
        ], palette.near)
        hills(context, size, base: size.height - 24 * u, height: 3 * u, color: palette.near.opacity(0.75), &random)
        hills(context, size, base: size.height - 12 * u, height: 3 * u, color: palette.near, &random)
    }

    private func drawRoad(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ x: CGFloat) {
        let top = horizon + 3 * u
        context.fill(Path(CGRect(x: 0, y: top, width: size.width, height: size.height)), with: .color(palette.near.mix(with: palette.far, by: 0.35)))
        polygon(context, [
            CGPoint(x: x - 1.2 * u, y: top), CGPoint(x: x + 1.2 * u, y: top),
            CGPoint(x: x + 46 * u, y: size.height), CGPoint(x: x - 74 * u, y: size.height),
        ], palette.near)
        for dash in 0..<6 {
            let (a, b) = (pow(CGFloat(dash) / 6, 1.7), pow((CGFloat(dash) + 0.5) / 6, 1.7))
            let line = { (t: CGFloat, side: CGFloat) in
                CGPoint(x: x - 14 * u * t + side * (0.2 + 2 * t) * u, y: top + (size.height - top) * t)
            }
            polygon(context, [line(a, -1), line(a, 1), line(b, 1), line(b, -1)], palette.light)
        }
        for step in 0..<6 {
            let t = pow(CGFloat(step + 1) / 6, 2), px = x + (6 + 62 * t) * u, base = top + (size.height - top) * t * 0.7, tall = (5 + 46 * t) * u
            context.fill(Path(CGRect(x: px, y: base - tall, width: (0.4 + 1.3 * t) * u, height: tall)), with: .color(palette.near))
            context.fill(Path(CGRect(x: px - 4 * t * u, y: base - tall * 0.9, width: 9 * t * u, height: (0.3 + t) * u)), with: .color(palette.near))
        }
    }

    private func drawLanterns(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        hills(context, size, base: horizon + 20 * u, height: 9 * u, color: palette.near, &random)
        let count = Int(size.width / u / 13)
        for index in 0..<count {
            let depth = random.next(in: 0.35...1), r = 7.5 * u * depth
            let center = CGPoint(
                x: (CGFloat(index) + 0.5 + random.next(in: -0.3...0.3)) * size.width / CGFloat(count), y: size.height * random.next(in: 0.07...0.60)
            )
            let body = CGRect(x: center.x - r, y: center.y - r * 1.2, width: r * 2, height: r * 2.4)
            context.fill(Path(roundedRect: body, cornerRadius: r * 0.8), with: .color(palette.light.mix(with: Color(hex: 0xD9482B), by: 1 - depth)))
            context.fill(Path(CGRect(x: center.x - r * 0.55, y: body.maxY - r * 0.2, width: r * 1.1, height: r * 0.3)), with: .color(palette.near))
            context.fill(Path(CGRect(x: center.x - r * 0.55, y: body.minY - r * 0.1, width: r * 1.1, height: r * 0.3)), with: .color(palette.near))
            for rib in 1..<4 {
                let y = body.minY + body.height * CGFloat(rib) / 4
                context.fill(Path(CGRect(x: body.minX + r * 0.1, y: y, width: r * 1.8, height: r * 0.06)), with: .color(palette.near.opacity(0.35)))
            }
        }
    }

    private func drawCity(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        for (layer, color) in [palette.far, palette.near].enumerated() {
            var x = -4 * u
            while x < size.width {
                let width = CGFloat(random.next(in: 12...22)) * u, tall = CGFloat(random.next(in: layer == 0 ? 25...55 : 8...34)) * u
                let top = horizon + CGFloat(layer) * 14 * u - tall
                context.fill(Path(CGRect(x: x, y: top, width: width + 0.5, height: size.height - top)), with: .color(color))
                var wy = top + 4 * u
                while wy < horizon + CGFloat(layer) * 20 * u {
                    var wx = x + 2.5 * u
                    while wx < x + width - 3 * u {
                        if random.next(in: 0...1) < (layer == 0 ? 0.25 : 0.4) {
                            context.fill(Path(CGRect(x: wx, y: wy, width: 1.9 * u, height: 2.7 * u)), with: .color(palette.light.opacity(layer == 0 ? 0.55 : 1)))
                        }
                        wx += 4 * u
                    }
                    wy += 5.5 * u
                }
                x += width
            }
        }
    }

    private func drawPines(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        for (layer, color) in [palette.far.mix(with: palette.near, by: 0.45), palette.near].enumerated() {
            let base = horizon + CGFloat(10 + layer * 20) * u
            hills(context, size, base: base, height: 5 * u, color: color, &random)
            var x = -5 * u
            while x < size.width + 5 * u {
                let tall = CGFloat(random.next(in: 18...38)) * u * (layer == 0 ? 0.7 : 1.15), foot = base + 6 * u
                for tier in 0..<4 {
                    let t = CGFloat(tier) / 4, half = tall * (0.10 + 0.14 * t)
                    polygon(context, [
                        CGPoint(x: x, y: foot - tall + tall * t * 0.75), CGPoint(x: x + half, y: foot - tall * (0.62 - t * 0.75)),
                        CGPoint(x: x - half, y: foot - tall * (0.62 - t * 0.75)),
                    ], color)
                }
                x += CGFloat(random.next(in: 6...15)) * u
            }
        }
    }

    private func drawOrchard(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat) {
        context.fill(Path(CGRect(x: 0, y: horizon + 6 * u, width: size.width, height: size.height)), with: .color(palette.far.mix(with: palette.near, by: 0.35)))
        for row in 0..<5 {
            let t = pow(CGFloat(row + 1) / 5, 1.8), y = horizon + 8 * u + (size.height - horizon - 4 * u) * t, r = (2.5 + 15 * t) * u
            let color = palette.far.mix(with: palette.near, by: 0.35 + Double(t) * 0.65), gap = r * 3.1
            var x = size.width * 0.62 - gap * ceil(size.width / gap)
            while x < size.width + gap {
                context.fill(Path(CGRect(x: x - r * 0.1, y: y - r * 1.2, width: r * 0.2, height: r * 1.3)), with: .color(palette.near))
                for (dx, dy, scale) in [(-0.5, -1.4, 0.7), (0.5, -1.4, 0.7), (0, -1.9, 0.85)] {
                    circle(context, CGPoint(x: x + dx * r, y: y + dy * r), r * scale, color)
                }
                for (dx, dy) in [(-0.7, -1.5), (0.1, -2.1), (0.6, -1.3), (-0.1, -1.3)] {
                    circle(context, CGPoint(x: x + dx * r, y: y + dy * r), r * 0.11, Color(hex: 0xD9482B))
                }
                x += gap
            }
        }
    }

    private func drawPlane(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        hills(context, size, base: horizon + 22 * u, height: 14 * u, color: palette.near, &random)
        let nose = CGPoint(x: size.width * 0.66, y: size.height * 0.30)
        var plane = context
        plane.translateBy(x: nose.x, y: nose.y)
        plane.rotate(by: .degrees(-14))
        plane.fill(Path(CGRect(x: -140 * u, y: -0.5 * u, width: 112 * u, height: 1 * u)), with: .color(palette.sun.opacity(0.7)))
        plane.fill(Path(roundedRect: CGRect(x: -30 * u, y: -2.4 * u, width: 36 * u, height: 4.8 * u), cornerRadius: 2.4 * u), with: .color(palette.near))
        polygon(plane, [CGPoint(x: -8 * u, y: 0), CGPoint(x: -16 * u, y: 0), CGPoint(x: -25 * u, y: 17 * u), CGPoint(x: -20 * u, y: 17 * u)], palette.near)
        polygon(plane, [CGPoint(x: -9 * u, y: -1 * u), CGPoint(x: -15 * u, y: -1 * u), CGPoint(x: -21 * u, y: -11 * u), CGPoint(x: -18 * u, y: -11 * u)], palette.near)
        polygon(plane, [CGPoint(x: -23 * u, y: 0), CGPoint(x: -29 * u, y: 0), CGPoint(x: -34 * u, y: -9 * u), CGPoint(x: -30 * u, y: -9 * u)], palette.near)
    }

    private func drawHouse(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        let x = size.width * 0.66, y = horizon + 14 * u
        polygon(context, [CGPoint(x: x - 20 * u, y: y - 22 * u), CGPoint(x: x, y: y - 40 * u), CGPoint(x: x + 20 * u, y: y - 22 * u)], palette.near)
        context.fill(Path(CGRect(x: x - 16 * u, y: y - 23 * u, width: 32 * u, height: 32 * u)), with: .color(palette.near))
        context.fill(Path(CGRect(x: x + 8 * u, y: y - 41 * u, width: 5 * u, height: 14 * u)), with: .color(palette.near))
        for (dx, dy) in [(-10.0, -18.0), (4.0, -18.0), (4.0, -5.0)] {
            context.fill(Path(CGRect(x: x + dx * u, y: y + dy * u, width: 7 * u, height: 8 * u)), with: .color(palette.light))
            context.fill(Path(CGRect(x: x + (dx + 3.2) * u, y: y + dy * u, width: 0.6 * u, height: 8 * u)), with: .color(palette.near))
        }
        hills(context, size, base: y + 6 * u, height: 4 * u, color: palette.near, &random)
    }

    private func drawRiver(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ horizon: CGFloat, _ random: inout SeededRandom) {
        hills(context, size, base: horizon + 12 * u, height: 7 * u, color: palette.near.mix(with: palette.far, by: 0.3), &random)
        let top = horizon + 12 * u
        var left: [CGPoint] = [], right: [CGPoint] = []
        for step in 0...40 {
            let t = CGFloat(step) / 40, center = size.width * 0.62 + sin(t * 8) * (5 + 18 * t) * u - 16 * u * t, half = (0.8 + 24 * t * t) * u
            left.append(CGPoint(x: center - half, y: top + (size.height - top) * t))
            right.append(CGPoint(x: center + half, y: top + (size.height - top) * t))
        }
        polygon(context, left + right.reversed(), palette.horizon)
        // Dark ground under the title.
        polygon(context, [
            CGPoint(x: 0, y: size.height - 34 * u), CGPoint(x: size.width * 0.45, y: size.height - 14 * u),
            CGPoint(x: size.width * 0.8, y: size.height), CGPoint(x: 0, y: size.height),
        ], palette.near)
    }

    /// A paper map with contour lines and a route.
    private func drawMap(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat, _ random: inout SeededRandom) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.horizon))
        let phases = (0..<4).map { _ in CGFloat(random.next(in: 0...6.28)) }
        let center = CGPoint(x: size.width * 0.64, y: size.height * 0.38)
        for ring in (1...13).reversed() {
            let path = Path { path in
                for step in 0...90 {
                    let angle = CGFloat(step) / 90 * 2 * .pi
                    var wobble: CGFloat = 1
                    wobble += 0.16 * sin(2 * angle + phases[0])
                    wobble += 0.10 * sin(3 * angle + phases[1])
                    wobble += 0.05 * sin(5 * angle + phases[2])
                    let r = CGFloat(ring) * 7.5 * u * wobble
                    let point = CGPoint(x: center.x + cos(angle) * r * 1.15, y: center.y + sin(angle) * r)
                    if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            if ring == 7 { context.fill(path, with: .color(palette.sky)) }
            if ring == 3 { context.fill(path, with: .color(palette.far)) }
            context.stroke(path, with: .color(palette.near.opacity(0.55)), lineWidth: (ring.isMultiple(of: 5) ? 0.9 : 0.4) * u)
        }
        let route = Path { path in
            path.move(to: CGPoint(x: -4 * u, y: size.height * 0.62))
            path.addCurve(to: center, control1: CGPoint(x: size.width * 0.3, y: size.height * 0.2), control2: CGPoint(x: size.width * 0.4, y: size.height * 0.75))
        }
        context.stroke(route, with: .color(Color(hex: 0xC23B22)), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round, dash: [4 * u, 4 * u]))
        circle(context, center, 3.4 * u, Color(hex: 0xC23B22))
        polygon(context, [
            CGPoint(x: 0, y: size.height - 40 * u), CGPoint(x: size.width, y: size.height - 22 * u), CGPoint(x: size.width, y: size.height),
            CGPoint(x: 0, y: size.height),
        ], palette.near)
    }

    /// Curtains, a spotlight, and an empty chair.
    private func drawStage(_ context: GraphicsContext, _ size: CGSize, _ u: CGFloat) {
        let (w, h) = (size.width, size.height), x = w * 0.6, floor = h * 0.70
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.near))
        polygon(context, [CGPoint(x: x - 5 * u, y: -u), CGPoint(x: x + 5 * u, y: -u), CGPoint(x: x + 32 * u, y: floor), CGPoint(x: x - 32 * u, y: floor)], palette.light.opacity(0.30))
        context.fill(Path(ellipseIn: CGRect(x: x - 32 * u, y: floor - 7 * u, width: 64 * u, height: 14 * u)), with: .color(palette.light))
        for (dx, dy, width, height) in [(-7.0, -30.0, 2.0, 31.0), (-7.0, -14.0, 15.0, 2.4), (6.0, -14.0, 2.0, 15.0), (-7.0, -30.0, 6.0, 2.0), (-7.0, -23.0, 6.0, 1.6)] {
            context.fill(Path(CGRect(x: x + dx * u, y: floor + dy * u, width: width * u, height: height * u)), with: .color(palette.near))
        }
        let fold = 7 * u
        for side in 0..<2 {
            let count = Int(w * (w > h ? 0.24 : 0.17) / fold) + 1
            for index in 0..<count {
                let left = side == 0 ? CGFloat(index) * fold : w - CGFloat(index + 1) * fold
                context.fill(
                    Path(CGRect(x: left, y: 0, width: fold + 0.5, height: h)),
                    with: .linearGradient(
                        Gradient(colors: [palette.horizon, palette.sky]), startPoint: CGPoint(x: left, y: 0), endPoint: CGPoint(x: left + fold, y: 0)
                    )
                )
            }
        }
        context.fill(
            Path(CGRect(x: 0, y: h - 45 * u, width: w, height: 45 * u)),
            with: .linearGradient(Gradient(colors: [palette.near.opacity(0), palette.near]), startPoint: CGPoint(x: 0, y: h - 45 * u), endPoint: CGPoint(x: 0, y: h - 12 * u))
        )
    }
}

/// Gives the same numbers every time for the same seed.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }

    mutating func next(in range: ClosedRange<Double>) -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return range.lowerBound + Double(state % 10_000) / 10_000 * (range.upperBound - range.lowerBound)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

private extension DrawnScene.Palette {
    init(sky: UInt32, horizon: UInt32, sun: UInt32, far: UInt32, near: UInt32, light: UInt32) {
        self.init(
            sky: Color(hex: sky), horizon: Color(hex: horizon), sun: Color(hex: sun),
            far: Color(hex: far), near: Color(hex: near), light: Color(hex: light)
        )
    }
}
