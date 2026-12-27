import SwiftUI

/// 사람 그림. 관절을 섞어 부드럽게 앉았다 일어난다.
enum Figure {
    private typealias P = (Double, Double)
    private static let stand: [P] = [(92, 204), (96, 154), (90, 104), (94, 52), (101, 24), (104, 80), (112, 106)]
    private static let sit: [P] = [(92, 204), (126, 156), (66, 150), (100, 104), (116, 79), (131, 110), (162, 104)]

    private static func mix(_ a: P, _ b: P, _ u: Double) -> P { (a.0 + (b.0 - a.0) * u, a.1 + (b.1 - a.1) * u) }

    /// 가운데가 (0, 0)이고 한 변이 `size`인 칸에 그린다.
    static func draw(_ outer: Pen, _ theme: Theme, squat: Double, arms: Double, size: Double, raised: Bool,
                     level: Int = 1, swing: Double = 0, time: Double = 0) {
        let box = raised ? (x: -3.0, y: -26.0, w: 220.0, h: 246.0) : (x: 10, y: 0, w: 200, h: 220)
        let k = size / box.h
        outer.moved(-(box.x + box.w / 2) * k, -(box.y + box.h / 2) * k, scale: k) { pen in
            var j = zip(stand, sit).map { mix($0, $1, squat) }
            let farElbow = mix(j[5], (112, 24), arms), farHand = mix(j[6], (128, -8), arms)
            j[5] = mix(j[5], (74, 24), arms)
            j[6] = mix(j[6], (60, -8), arms)
            func limb(_ a: P, _ b: P, _ color: Color, _ width: Double, _ dx: Double = 0) {
                pen.line([(a.0 + dx, a.1), (b.0 + dx, b.1)], width, color)
            }
            let skin = Color(0xdba27f), shade = Color(0xa9775a)
            pen.oval(102, 213, 66, 5, .white.opacity(0.08))
            let isGold = level >= 16
            if level >= 6 {
                // 망토는 등 뒤로 펄럭인다.
                let w = 7 * sin(time * 4), neck = j[3], hip = j[2]
                pen.fill(Pen.shape((neck.0 + 4, neck.1 - 8)) {
                    $0.addQuadCurve(to: CGPoint(x: hip.0 - 44 + w, y: hip.1 + 34), control: CGPoint(x: neck.0 - 34, y: neck.1 + 20))
                    $0.addQuadCurve(to: CGPoint(x: hip.0 + 4, y: hip.1 + 20), control: CGPoint(x: hip.0 - 18, y: hip.1 + 24 + w))
                    $0.closeSubpath()
                }, Color(0xd42f45))
            }
            limb((90, 207), (116, 207), Color(0x8d8d95), 11, 12)
            limb(j[0], j[1], shade, 15, 12)
            limb(j[1], j[2], Color(0x232329), 23, 12)
            limb(j[3], farElbow, shade, 12, 8)
            limb(farElbow, farHand, shade, 10, 8)
            limb((88, 207), (114, 207), .white, 12)
            limb(j[0], j[1], skin, 16)
            limb(j[1], j[2], Color(0x3d3d47), 25)
            limb(j[2], j[3], isGold ? Color(0xf2b632) : theme.shirt, 33)
            if isGold { limb(mix(j[2], j[3], 0.12), mix(j[2], j[3], 0.2), Color(0x9a5f12), 30) }
            limb(j[3], j[4], skin, 12)
            pen.oval(j[4].0, j[4].1, 15, 15, skin)
            pen.moved(j[4].0, j[4].1) { pen in
                pen.fill(Pen.shape((-15, 1)) {
                    $0.addArc(center: .zero, radius: 15, startAngle: .degrees(176), endAngle: .degrees(-45), clockwise: false)
                    $0.addQuadCurve(to: CGPoint(x: -6, y: -4), control: CGPoint(x: 4, y: -5))
                    $0.addLine(to: CGPoint(x: -8, y: 7))
                    $0.addQuadCurve(to: CGPoint(x: -15, y: 1), control: CGPoint(x: -14, y: 8))
                }, Color(0x2a1c17))
            }
            headgear(pen, j[4], level, time)
            if level >= 2 { sword(pen, j[6], level, swing, time) }
            limb(j[3], j[5], isGold ? Color(0xd99a1e) : theme.sleeve, 14)
            limb(j[5], j[6], skin, 11)
        }
    }
}

/// 레벨에 따라 갖추는 장비. 자리는 `Level.rewards`와 맞춘다.
private extension Figure {
    static func headgear(_ pen: Pen, _ head: (Double, Double), _ level: Int, _ t: Double) {
        guard level >= 4 else { return }
        pen.moved(head.0, head.1) { pen in
            if level >= 12 {
                let metal = Color(level >= 16 ? 0xf2b632 : 0xb9c4d6)
                pen.fill(Pen.shape((-17, 3)) {
                    $0.addArc(center: .zero, radius: 17, startAngle: .degrees(170), endAngle: .degrees(-12), clockwise: false)
                    $0.addLine(to: CGPoint(x: 4, y: -5))
                    $0.addLine(to: CGPoint(x: -4, y: 9))
                    $0.closeSubpath()
                }, metal)
                if level < 25 { pen.stroke(Pen.shape((-14, -14)) { $0.addQuadCurve(to: CGPoint(x: -24, y: -6), control: CGPoint(x: -24, y: -26)) }, 7, Color(0xd42f45)) }
            } else {
                pen.line([(-14, -5), (14, -7)], 6, Color(0xd42f45), butt: true)
                pen.line([(-14, -5), (-26, 1 + 3 * sin(t * 5))], 4.5, Color(0xd42f45))
            }
            if level >= 25 {
                pen.fill(Pen.shape((-14, -13)) {
                    $0.addLines([(-14, -13), (-17, -30), (-7, -21), (0, -34), (7, -21), (16, -30), (13, -13)].map { CGPoint(x: $0.0, y: $0.1) })
                    $0.closeSubpath()
                }, Color(0xffd23f))
            }
        }
    }

    static func sword(_ pen: Pen, _ hand: (Double, Double), _ level: Int, _ swing: Double, _ t: Double) {
        pen.moved(hand.0, hand.1, turn: 0.5 + swing) { pen in
            let (blade, length): (Color, Double) = level >= 20 ? (Color(0xff7a2b), 76) : level >= 9 ? (Color(0xdfe8f5), 70) : (Color(0xb98a55), 58)
            if level >= 20 {
                for i in 0..<4 { pen.oval(3 * sin(t * 11 + Double(i)), -22 - Double(i) * 16, 11 - Double(i) * 1.6, 13, Color(0xffc04d, 0.4)) }
            }
            pen.fill(Pen.shape((-5, -8)) {
                $0.addLines([(-5, -8), (-5, -length + 9), (0, -length), (5, -length + 9), (5, -8)].map { CGPoint(x: $0.0, y: $0.1) })
                $0.closeSubpath()
            }, blade)
            pen.line([(0, -12), (0, -length + 12)], 1.6, .white.opacity(0.6))
            pen.line([(-12, -8), (12, -8)], 6, Color(level >= 9 ? 0xf2b632 : 0x7a5230))
            pen.line([(0, -6), (0, 9)], 6, Color(0x5a3a22))
        }
    }
}

/// 스쿼트 화면에서 천천히 앉았다 일어나는 사람.
struct SquattingPerson: View {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let theme: Theme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: isStill)) { timeline in
            Canvas { context, size in
                let part = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.6) / 2.6
                var pen = Pen(g: context)
                pen.g.translateBy(x: size.width / 2, y: size.height / 2)
                Figure.draw(pen, theme, squat: isStill ? 1 : (1 - cos(part * 2 * .pi)) / 2, arms: 0, size: size.height, raised: false)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 휴식 장면. 8초에 한 번 숨에 맞춰 오르내린다.
struct RestScene: View {
    let theme: Theme
    /// 휴식을 시작한 뒤 흐른 시간. 일시정지하면 멈춘다.
    let time: Double
    /// 남은 휴식의 비율.
    let left: Double
    let isStill: Bool

    var body: some View {
        Canvas { context, size in
            var pen = Pen(g: context)
            pen.g.scaleBy(x: size.width / 264, y: size.width / 264)
            let t = isStill ? 0 : time, b = -cos(t * .pi / 4)
            pen.clipped(Pen.ovalPath(132, 132, 120, 120)) { scene($0, t, b) }
            pen.stroke(Pen.ovalPath(132, 132, 127, 127), 5, .white.opacity(0.12))
            if left > 0 {
                pen.stroke(Pen.shape((132, 5)) {
                    $0.addArc(center: CGPoint(x: 132, y: 132), radius: 127, startAngle: .degrees(-90),
                              endAngle: .degrees(-90 + 360 * min(1, left)), clockwise: false)
                }, 5, .white)
            }
        }
        .accessibilityHidden(true)
    }

    private func scene(_ pen: Pen, _ t: Double, _ b: Double) {
        pen.fill(Path(CGRect(x: 0, y: 0, width: 264, height: 264)), Pen.fall(theme.restSky.map { ($0.0, Color($0.1)) }, 12, 190))
        for (i, star) in [(52.0, 60.0), (78, 34), (186, 36), (214, 48), (132, 26), (36, 92), (228, 96)].enumerated() {
            pen.oval(star.0, star.1, 1.3, 1.3, .white.opacity(0.35 + 0.45 * pow(sin(t * 1.4 + Double(i) * 1.9), 2)))
        }
        theme.restBack(pen, t, b)
        pen.moved((theme.id == "wood" ? 128 : 118) + 4 * sin(t * 0.5), 194 - b * 7, turn: 0.055 * sin(t * 0.95), scale: 1.12) { pen in
            theme.restUnder(pen, t)
            person(pen, t)
            theme.restOver(pen)
        }
        theme.restFront(pen, t, b)
    }

    private func person(_ pen: Pen, _ t: Double) {
        let kick = 5 * sin(t * 1.9), skin = Color(0xdba27f)
        pen.line([(2, -6), (27, -27), (50, -9 + kick * 0.5)], 10, Color(0xa9775a))
        pen.line([(2, -6), (22, -24)], 14, Color(0x2f2f38))
        pen.line([(-2, -7), (-31, -24)], 23, theme.shirt)
        pen.line([(2, -5), (20, -18)], 16, Color(0x3d3d47))
        pen.line([(20, -18), (34, -23), (56, -5 - kick * 0.6)], 10.5, skin)
        pen.line([(56, -6 - kick * 0.6), (61, -13 - kick * 0.6)], 8, .white)
        pen.line([(-34, -28), (-56, -32), (-49, -44)], 8.5, Color(0xc98f6d))
        pen.oval(-44, -41, 11.5, 11.5, skin)
        var hair = Path()
        hair.addArc(center: CGPoint(x: -44, y: -41), radius: 12, startAngle: .radians(2.5), endAngle: .radians(4.9), clockwise: false)
        pen.fill(hair, Color(0x2a1c17))
        pen.line([(-40, -45), (-34, -40)], 5.5, Color(0x15151a))
        pen.line([(-29, -24), (-15, -16), (-6, -31)], 8, Color(0xe2aa87))
        pen.fill(Pen.shape((-12, -45)) {
            $0.addLines([CGPoint(x: -12, y: -45), CGPoint(x: 0, y: -45), CGPoint(x: -2, y: -30), CGPoint(x: -10, y: -30)])
        }, .white)
        pen.box(-11, -41, 10, 9, Color(0xff8f8f))
        pen.line([(-5, -42), (-1, -53)], 1.8, .white)
    }
}

/// 완료 장면. 벌떡 일어나 네 번 뛰고 팔을 흔든다. 옆에서 색종이가 터진다.
struct Celebration: View {
    @Environment(\.accessibilityReduceMotion) private var isStill
    @State private var start = Date()
    let theme: Theme
    var level = 1
    /// 사람이 설 곳의 가운데(화면 좌표).
    let center: CGPoint
    /// 자리가 좁은 화면에서는 줄여 그린다.
    var scale = 1.0

    var body: some View {
        GeometryReader { area in
            let z = area.size.width / Pen.width, box = CGSize(width: 220 * z, height: 270 * z)
            TimelineView(.animation(minimumInterval: 1 / 60, paused: isStill)) { timeline in
                let t = isStill ? 9 : timeline.date.timeIntervalSince(start)
                // 사람은 제자리에만 그리고, 화면을 다 쓰는 꽃가루는 떨어지는 동안에만 그린다.
                Canvas { context, _ in
                    var pen = Pen(g: context)
                    pen.g.scaleBy(x: z, y: z)
                    pen.moved(110, 135) { person($0, t) }
                }
                .frame(width: box.width, height: box.height)
                .scaleEffect(scale)
                .position(center)
                if t > 0.65, t < 7.65, !isStill {
                    Canvas { context, _ in
                        var pen = Pen(g: context)
                        pen.g.scaleBy(x: z, y: z)
                        confetti(pen, t - 0.65)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func ease(_ t: Double, _ a: Double, _ b: Double) -> Double { 1 - pow(1 - unit((t - a) / (b - a)), 3) }

    private func person(_ pen: Pen, _ t: Double) {
        let grown = ease(t, 0.1, 1.2), up = ease(t, 0.25, 0.7), arms = ease(t, 0.5, 0.8)
        let j = t - 0.8, jumps = j > 0 && j < 3.2
        let u = jumps ? j.truncatingRemainder(dividingBy: 0.8) / 0.8 : 0
        let power = jumps ? 1 - (j / 0.8).rounded(.down) * 0.17 : 0
        let hop = sin(u * .pi) * 27 * power, press = jumps ? max(0, 1 - min(u, 1 - u) * 9) * power : 0
        let wave = j > 3.2 ? 0.5 + 0.5 * sin((j - 3.2) * 5) : 0
        for i in 0..<60 where Double(i) / 60 < grown {
            let from = Double(i) * 6 - 90
            pen.stroke(Path {
                $0.addArc(center: .zero, radius: 70, startAngle: .degrees(from), endAngle: .degrees(from + 6.6), clockwise: false)
            }, 7, theme.ringColor(Double(i) / 59), butt: i > 0)
        }
        // 발은 원 아래쪽 안에 둔다.
        var body = pen
        body.g.translateBy(x: 0, y: 58)
        body.g.rotate(by: .degrees(jumps ? sin(j * 3.9) * 5 * power : 0))
        body.g.scaleBy(x: 1 + press * 0.12, y: 1 - press * 0.13)
        body.g.translateBy(x: 0, y: -58 - hop)
        Figure.draw(body, theme, squat: max(0, 1 - up, press * 0.35), arms: arms - wave * 0.16, size: 126, raised: true, level: level, time: t)
    }

    private func confetti(_ pen: Pen, _ t: Double) {
        guard t > 0, t < 7 else { return }
        let colors = [.white, theme.accent, theme.star, theme.shirt, theme.ringColor(0.3), theme.ringColor(0.6), theme.ringColor(0.85)]
        for i in 0..<110 {
            func pick(_ k: Int) -> Double { let v = sin(Double(i * 13 + k) * 12.9898) * 43_758.5453; return v - v.rounded(.down) }
            let left = i % 2 == 1, vx = (left ? 1.0 : -1.0) * (90 + pick(1) * 300), vy = -280 - pick(2) * 380, slow = 0.75 + pick(3) * 0.25
            let size = 5 + pick(4) * 7, spin = pick(5) * 6 + (pick(6) - 0.5) * 14 * t
            // 공기에 막혀 옆 움직임은 줄고, 떨어지는 속도는 일정해진다.
            let x = (left ? -6 : 358) + vx * (1 - exp(-1.1 * t)) / 1.1 + 5 * sin(spin)
            let top = 150 * slow, turn = max(0, (top - vy) / 620)
            let y = 250 + (t < turn ? vy * t + 310 * t * t : vy * turn + 310 * turn * turn + top * (t - turn))
            guard y < 800 else { continue }
            var piece = pen
            piece.g.translateBy(x: x, y: y)
            piece.g.rotate(by: .radians(spin))
            piece.g.scaleBy(x: 1, y: cos(spin * 1.7))
            if i % 3 == 0 { piece.oval(0, 0, size * 0.38, size * 0.38, colors[i % 7]) } else {
                piece.box(-size / 2, -size / 3, size, size * 0.62, colors[i % 7])
            }
        }
    }
}
