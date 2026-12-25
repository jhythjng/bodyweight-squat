import SwiftUI

/// 게임에 나오는 상대. 발이 (0, 0)이고 키는 80쯤이다. 왼쪽의 용사를 바라본다.
extension Game.Monster {
    /// - Parameter hurt: 맞은 직후 1, 서서히 0.
    func draw(_ outer: Pen, _ world: String, _ t: Double, hurt: Double = 0, scale: Double = 1) {
        let flies = kind == .bird || kind == .ghost || kind == .storm
        let bob = flies ? -14 + 6 * sin(t * 2.2) : 0, breath = 0.03 * sin(t * 3) + hurt * 0.16
        outer.oval(0, 2, 38 * scale, 6 * scale, .black.opacity(0.28))
        var pen = outer
        pen.g.translateBy(x: 0, y: bob * scale)
        pen.g.scaleBy(x: scale * (1 + breath), y: scale * (1 - breath))
        if hurt > 0.05 { pen.g.addFilter(.brightness(hurt * 0.55)) }
        pen.g.drawLayer { layer in
            let pen = Pen(g: layer)
            body(pen, world, t, hurt)
            if isBoss { crown(pen, top) }
        }
    }

    private var top: Double {
        switch kind {
        case .stump: return -84
        case .octopus: return -82
        case .storm: return -78
        case .robot: return -86
        case .dragon: return -92
        default: return -72
        }
    }

    private func crown(_ pen: Pen, _ y: Double) {
        let x = kind == .dragon ? -24.0 : 0
        pen.fill(Self.shape([(x - 17, y + 6), (x - 20, y - 12), (x - 9, y - 3), (x, y - 17), (x + 9, y - 3), (x + 20, y - 12), (x + 17, y + 6)]), Color(0xffd23f))
        for (a, color) in [(-9.0, 0xff5b6e as UInt32), (0, 0x54d6ff), (9, 0xff5b6e)] { pen.oval(x + a, y + 1, 2.6, 2.6, Color(color)) }
    }

    private static func shape(_ points: [(Double, Double)]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }

    /// 눈과 입. 맞으면 눈을 질끈 감는다.
    private func face(_ pen: Pen, _ x: Double, _ y: Double, _ t: Double, _ hurt: Double, gap: Double = 12, size: Double = 6.5,
                      ink: Color = Color(0x1b1626), angry: Bool = false) {
        let blink = loop(t, 3.4) < 0.12
        for side in [-1.0, 1.0] {
            let ex = x + side * gap
            if hurt > 0.3 {
                pen.line([(ex - 5, y - 4 * side), (ex + 5, y)], 3, ink)
                pen.line([(ex - 5, y + 4 * side), (ex + 5, y)], 3, ink)
            } else if blink {
                pen.line([(ex - 5, y), (ex + 5, y)], 3, ink)
            } else {
                pen.oval(ex, y, size, size * 1.15, .white)
                pen.oval(ex - 2, y + 1, size * 0.55, size * 0.65, ink)
            }
            if angry || isBoss { pen.line([(ex - side * 7, y - size - 2), (ex + side * 6, y - size - 7)], 3.4, ink) }
        }
        if hurt > 0.3 { pen.oval(x - 2, y + 15, 5, 6, ink) } else {
            pen.stroke(Pen.shape((x - 9, y + 13)) { $0.addQuadCurve(to: CGPoint(x: x + 5, y: y + 13), control: CGPoint(x: x - 2, y: y + (isBoss ? 8 : 19))) }, 3, ink)
        }
    }

    private func body(_ pen: Pen, _ world: String, _ t: Double, _ hurt: Double) {
        switch kind {
        case .blob:
            let (main, light): (UInt32, UInt32) = world == "water" ? (0x3fb7e8, 0xa9e8ff) : world == "fire" ? (0xff6a2b, 0xffc04d) : (0x6fce4e, 0xc4f590)
            let w = 3 * sin(t * 4)
            pen.fill(Pen.shape((-40, 0)) {
                $0.addCurve(to: CGPoint(x: w, y: -66), control1: CGPoint(x: -50, y: -34), control2: CGPoint(x: -26, y: -58))
                $0.addCurve(to: CGPoint(x: 40, y: 0), control1: CGPoint(x: 26, y: -58), control2: CGPoint(x: 50, y: -34))
                $0.closeSubpath()
            }, Pen.fall([(0, Color(light)), (0.7, Color(main))], -66, 0))
            pen.oval(-16, -48, 8, 5, .white.opacity(0.6), turn: -0.6)
            if world == "fire" {
                for (x, h) in [(-10.0, 16.0), (2, 26), (13, 15)] {
                    let f = h + 5 * sin(t * 9 + x)
                    pen.fill(Pen.shape((x - 8, -54)) {
                        $0.addQuadCurve(to: CGPoint(x: x + 2, y: -56 - f), control: CGPoint(x: x - 8, y: -62))
                        $0.addQuadCurve(to: CGPoint(x: x + 8, y: -54), control: CGPoint(x: x + 9, y: -64))
                    }, Color(0xffd257))
                }
            } else if world == "wood" {
                pen.oval(8, -72, 11, 5, Color(0x3f9a3a), turn: -0.5)
                pen.line([(w, -62), (1, -70)], 3, Color(0x3f9a3a))
            }
            face(pen, -4, -28, t, hurt)
        case .mushroom:
            pen.box(-17, -36, 34, 36, Color(0xf8e8cf), radius: 14)
            pen.oval(-10, -1, 10, 5, Color(0xd9b98f))
            pen.oval(12, -1, 10, 5, Color(0xd9b98f))
            pen.fill(Pen.shape((-44, -32)) {
                $0.addCurve(to: CGPoint(x: 44, y: -32), control1: CGPoint(x: -42, y: -86), control2: CGPoint(x: 42, y: -86))
                $0.addQuadCurve(to: CGPoint(x: -44, y: -32), control: CGPoint(x: 0, y: -22))
            }, Color(0x9a5bd6))
            for (x, y, r) in [(-22.0, -48.0, 6.0), (4, -60, 8), (26, -44, 5)] { pen.oval(x, y, r, r * 0.8, Color(0xf3d7ff)) }
            face(pen, -2, -22, t, hurt, gap: 8, size: 4.6)
        case .stump:
            for x in [-30.0, 30] { pen.oval(x, -2, 16, 7, Color(0x5a3a22)) }
            pen.box(-34, -70, 68, 70, Color(0x8a5a34), radius: 12)
            for x in [-22.0, 14, 24] { pen.line([(x, -56), (x + 2, -8)], 2.5, Color(0x6d4427)) }
            pen.oval(0, -70, 34, 11, Color(0xd9a868))
            pen.stroke(Pen.ovalPath(0, -70, 20, 6), 2, Color(0xa87642))
            pen.stroke(Pen.ovalPath(0, -70, 9, 2.6), 2, Color(0xa87642))
            let swing = 5 * sin(t * 2.4)
            pen.line([(-32, -42), (-54, -52 + swing)], 9, Color(0x6d4427))
            pen.line([(32, -42), (54, -50 - swing)], 9, Color(0x6d4427))
            pen.oval(-58, -56 + swing, 9, 8, Color(0x5fb94e))
            pen.oval(58, -54 - swing, 9, 8, Color(0x5fb94e))
            face(pen, -4, -42, t, hurt)
        case .puffer:
            for i in 0..<14 {
                let a = Double(i) * .pi / 7, r = 37 + 3 * sin(t * 3)
                pen.line([(r * cos(a) * 0.8, -38 + r * sin(a) * 0.8), ((r + 9) * cos(a), -38 + (r + 9) * sin(a))], 5, Color(0xe08a2a))
            }
            pen.fill(Self.shape([(30, -38), (54, -54 + 6 * sin(t * 8)), (54, -22 - 6 * sin(t * 8))]), Color(0xe08a2a))
            pen.oval(0, -38, 37, 35, Color(0xffc65c))
            pen.oval(-4, -22, 24, 17, Color(0xfff1cf))
            face(pen, -8, -44, t, hurt)
        case .octopus:
            for i in 0..<6 {
                let x = Double(i) * 16 - 40, w = 7 * sin(t * 3 + Double(i))
                pen.stroke(Pen.shape((x * 0.7, -30)) {
                    $0.addQuadCurve(to: CGPoint(x: x * 1.3 + w, y: -2), control: CGPoint(x: x * 1.2 - w, y: -18))
                }, 13, Color(i % 2 == 0 ? 0xd8456f : 0xf0608a))
            }
            pen.fill(Path(roundedRect: CGRect(x: -36, y: -84, width: 72, height: 62), cornerRadius: 33), Color(0xf0608a))
            pen.oval(-16, -72, 9, 5, .white.opacity(0.45), turn: -0.5)
            face(pen, -4, -48, t, hurt)
        case .bird:
            let flap = sin(t * 9)
            for side in [-1.0, 1.0] {
                pen.fill(Self.shape([(side * 14, -46), (side * 58, -62 - 24 * flap), (side * 46, -38 - 8 * flap), (side * 18, -26)]), Color(0xe0a400))
            }
            pen.oval(0, -38, 27, 27, Color(0xffd83b))
            pen.fill(Self.shape([(-24, -40), (-42, -32), (-23, -27)]), Color(0xff7a2b))
            pen.fill(Self.shape([(-4, -62), (10, -86), (6, -70), (18, -72), (2, -52)]), Color(0xfff2a0))
            for x in [-8.0, 9] { pen.line([(x, -13), (x - 2, -3)], 4, Color(0xff7a2b)) }
            for (x, blinks) in [(-14.0, true), (4, true)] where blinks {
                pen.oval(x, -44, 6, 7, .white)
                pen.oval(x - 2, -43, 3, 4, Color(0x1b1626))
                pen.line([(x - 6, -54), (x + 5, -51)], 3, Color(0x1b1626))
            }
        case .storm:
            for (i, x) in [-20.0, 4, 26].enumerated() where loop(t + Double(i) * 0.4, 1.2) < 0.7 {
                pen.fill(Self.shape([(x, -26), (x - 11, -8), (x - 3, -8), (x - 9, 9), (x + 8, -13), (x, -13), (x + 7, -26)]), Color(0xffe14d))
            }
            pen.cloud(0, -40, 106, 1, Color(0x59628f))
            pen.cloud(-2, -45, 92, 1, Color(0x7d88b8))
            face(pen, -4, -44, t, hurt, ink: Color(0x1b1f3a))
        case .robot:
            let glow = Color(isBoss ? 0xff4f8b : 0x4ff0ff)
            for x in [-16.0, 16] { pen.box(x - 9, -14, 18, 14, Color(0x4b4470), radius: 4) }
            let swing = 6 * sin(t * 3)
            for side in [-1.0, 1.0] {
                pen.line([(side * 32, -40), (side * 48, -26 + side * swing)], 9, Color(0x6b6299))
                pen.oval(side * 50, -22 + side * swing, 9, 9, glow)
            }
            pen.box(-32, -52, 64, 42, Color(0x8d84c4), radius: 10)
            pen.box(-14, -36, 28, 14, Color(0x2a2150), radius: 4)
            for i in 0..<3 { pen.oval(Double(i) * 8 - 8, -29, 2.6, 2.6, loop(t * 2 + Double(i), 3) < 1 ? glow : glow.opacity(0.3)) }
            pen.box(-28, -80, 56, 30, Color(0xaaa2de), radius: 11)
            pen.box(-22, -74, 44, 17, Color(0x1c1440), radius: 8)
            if hurt > 0.3 {
                pen.line([(-14, -70), (-4, -61)], 3, glow); pen.line([(-4, -70), (-14, -61)], 3, glow)
                pen.line([(4, -70), (14, -61)], 3, glow); pen.line([(14, -70), (4, -61)], 3, glow)
            } else {
                let look = 3 * sin(t * 1.4)
                pen.box(-15 + look, -69, 9, loop(t, 3) < 0.1 ? 2 : 8, glow, radius: 2)
                pen.box(4 + look, -69, 9, loop(t, 3) < 0.1 ? 2 : 8, glow, radius: 2)
            }
            if !isBoss { pen.line([(0, -80), (0, -90)], 3, Color(0x6b6299)); pen.oval(0, -92, 4.5, 4.5, glow) }
        case .ghost:
            let main = world == "city" ? Color(0xff8fe0) : Color(0xdfe9ff)
            pen.fill(Pen.shape((-32, -2)) { path in
                path.addLine(to: CGPoint(x: -32, y: -42))
                path.addArc(center: CGPoint(x: 0, y: -42), radius: 32, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                path.addLine(to: CGPoint(x: 32, y: -2))
                for i in 0..<4 {
                    let x = 32 - Double(i) * 16
                    path.addQuadCurve(to: CGPoint(x: x - 16, y: -2), control: CGPoint(x: x - 8, y: -16 + 5 * sin(t * 5 + Double(i))))
                }
            }, main.opacity(0.92))
            pen.oval(-14, -62, 8, 4, .white.opacity(0.7), turn: -0.5)
            face(pen, -4, -42, t, hurt)
        case .golem:
            for x in [-18.0, 18] { pen.box(x - 12, -18, 24, 18, Color(0x3b2a30), radius: 5) }
            let swing = 4 * sin(t * 2)
            for side in [-1.0, 1.0] { pen.oval(side * 45, -26 + side * swing, 14, 17, Color(0x4c363c)) }
            pen.fill(Self.shape([(-36, -20), (-40, -52), (-20, -72), (18, -74), (40, -54), (36, -18), (0, -10)]), Color(0x5b4147))
            let glow = Color(0xff8a2b).opacity(0.75 + 0.25 * sin(t * 4))
            pen.line([(-30, -26), (-16, -18), (-6, -26)], 4, glow)
            pen.line([(14, -70), (20, -58), (32, -54)], 4, glow)
            pen.line([(10, -16), (22, -26)], 4, glow)
            face(pen, -4, -46, t, hurt, angry: true)
        case .dragon:
            let flap = 10 * sin(t * 3)
            for side in [-1.0, 1.0] {
                pen.fill(Self.shape([(side * 12 + 8, -52), (side * 62 + 8, -86 - flap), (side * 54 + 8, -54), (side * 40 + 8, -58), (side * 30 + 8, -36)]), Color(0x9c1f2e))
            }
            pen.stroke(Pen.shape((26, -14)) { $0.addQuadCurve(to: CGPoint(x: 60, y: -20 + flap), control: CGPoint(x: 54, y: 4)) }, 11, Color(0xd23a3a))
            for x in [-10.0, 20] { pen.oval(x, -5, 13, 7, Color(0xa82836)) }
            pen.oval(6, -30, 29, 29, Color(0xd23a3a))
            pen.oval(0, -24, 17, 20, Color(0xffc56b))
            pen.box(-54, -78, 56, 34, Color(0xe04a44), radius: 16)
            for x in [-34.0, -10] { pen.fill(Self.shape([(x - 5, -76), (x + 6, -94), (x + 7, -76)]), Color(0xffe3b0)) }
            for y in [-54.0, -40] { pen.fill(Self.shape([(24, y - 4), (40, y - 10), (30, y + 8)]), Color(0xffc56b)) }
            pen.oval(-47, -62, 2.2, 2.2, Color(0x5a1018))
            if hurt < 0.3, loop(t, 2.6) < 0.7 {
                let k = loop(t, 2.6) / 0.7
                for i in 0..<4 { pen.oval(-60 - Double(i) * 9 * k - 4, -54 + 4 * sin(t * 14 + Double(i)), 8 - Double(i), 6, Color(i % 2 == 0 ? 0xffb02e : 0xff6a2b).opacity(1 - k * 0.7)) }
            }
            face(pen, -26, -66, t, hurt, gap: 9, size: 5)
        }
    }
}

/// 상대 하나를 가만히 보여 준다.
struct MonsterPicture: View {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let monster: Game.Monster
    let world: String

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { timeline in
            Canvas { context, size in
                var pen = Pen(g: context)
                pen.g.translateBy(x: size.width / 2, y: size.height * 0.94)
                let t = isStill ? 1 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
                monster.draw(pen, world, t, scale: size.height / 118)
            }
        }
        .accessibilityHidden(true)
    }
}
