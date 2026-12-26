import SwiftUI

/// 테마마다 다른 풍경. `q`는 진행 정도(0~1), `t`는 흐른 시간, `climb`은 올라온 칸 수.
extension Theme {
    func back(_ pen: Pen, _ q: Double, _ t: Double, _ climb: Double, splash: Double = 0) {
        let m = unit(q) * Double(sky.count - 1), i = min(sky.count - 2, Int(m)), d = m - Double(i)
        let colors = (0..<3).map { Self.mix(sky[i][$0], sky[i + 1][$0], d) }
        pen.fill(Path(CGRect(x: 0, y: 0, width: 352, height: 800)), Pen.fall([(0, colors[0]), (0.45, colors[1]), (0.85, colors[2])], 0, 780))
        switch id {
        case "water": waterBack(pen, q, t, splash)
        case "wood": woodBack(pen, q, t, climb)
        case "city": cityBack(pen, q, t, climb)
        case "fire": fireBack(pen, t)
        default: skyBack(pen, q, t, climb)
        }
    }

    // MARK: 하늘

    private func cloudColor(_ q: Double) -> Color { Color(q < 0.45 ? 0xffffff : q < 0.78 ? 0xffd9d2 : 0xc9c4f5) }

    private func skyBack(_ pen: Pen, _ q: Double, _ t: Double, _ climb: Double) {
        pen.stars(unit((q - 0.55) / 0.25), t, climb)
        pen.once(band(q, 0.42, 0.86, 0.12), shift: -20) { pen in
            let y = 250 + (q - 0.42) * 420
            pen.oval(300, y, 62, 62, Color(0xffe0b0, 0.22))
            pen.oval(300, y, 40, 40, Color(0xffd08a))
        }
        pen.once(unit((q - 0.7) / 0.12)) { pen in
            pen.moon(38, 214 + 4 * sin(t * 0.7), 21)
            let y = 232 - 4 * sin(t * 0.6)
            pen.oval(314, y, 14, 14, Color(0xff9f7a))
            pen.moved(314, y, turn: -0.35) { pen in
                pen.stroke(Pen.ovalPath(0, 0, 24, 6.5).trimmedPath(from: 0, to: 0.54), 3, Color(0xffe2b8))
            }
        }
        pen.once(band(q, 0.08, 0.46, 0.08)) { pen in
            let y = 228 + 7 * sin(t * 0.8), x = 312 + 3 * sin(t * 0.5)
            pen.oval(x, y, 18, 20, Color(0xff6b4a))
            pen.oval(x, y, 10, 20, Color(0xffd84d))
            pen.oval(x, y, 3.6, 20, Color(0xff6b4a))
            pen.line([(x - 9, y + 17), (x - 4, y + 29)], 1.2, .white)
            pen.line([(x + 9, y + 17), (x + 4, y + 29)], 1.2, .white)
            pen.box(x - 5, y + 28, 10, 7, Color(0x8a5a3c))
        }
        pen.once(unit((0.3 - q) / 0.1) * 0.85) { pen in
            for (bx, y, o) in [(28.0, 206.0, 0.0), (52, 220, 1), (24, 232, 2)] {
                let w = 4 + 3 * sin(t * 7 + o), x = bx + 8 * sin(t * 0.5 + o)
                pen.stroke(Pen.shape((x - 8, y - w)) {
                    $0.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - 3, y: y - 3))
                    $0.addQuadCurve(to: CGPoint(x: x + 8, y: y - w), control: CGPoint(x: x + 3, y: y - 3))
                }, 2, .white)
            }
        }
        for i in 0..<7 {
            let n = Double(i)
            pen.cloud(loop(n * 149 + t * Double(3 + i % 3 * 2), 460) - 54, loop(n * 131 + climb * 21, 900) - 60,
                      70 + Double(i % 3) * 34, 0.3 * unit((1.02 - q) / 0.3), cloudColor(q))
        }
    }

    // MARK: 물

    private func waterBack(_ pen: Pen, _ q: Double, _ t: Double, _ splash: Double) {
        pen.stars(0.7 * unit((0.6 - q) / 0.3), t, 0)
        pen.once(unit((0.8 - q) / 0.1)) { $0.moon(310, 212, 19) }
        let level = 780 * (1 - (0.1 + 0.89 * q))
        func surface(_ x: Double, _ o: Double) -> Double {
            let slow = o > 0
            var y = level - (slow ? 10 : 0) + (slow ? 7 : 5.5) * sin(x * (slow ? 0.021 : 0.026) + (slow ? -t * 1.2 : t * 1.7) + o * 2)
            y += 3 * sin(x * 0.05 - t * 1.1 + o)
            return y - splash * exp(-pow((x - 176) / 52, 2)) * cos((1 - splash / 22) * 9)
        }
        func body(_ o: Double) -> Path {
            Pen.shape((0, 800)) { path in
                for x in stride(from: 0.0, through: 355, by: 5) { path.addLine(to: CGPoint(x: x, y: surface(x, o))) }
                path.addLine(to: CGPoint(x: 356, y: 800))
            }
        }
        pen.fill(body(1), Color(0x4fc3d2, 0.33))
        let water = body(0)
        pen.fill(water, Pen.fall([(0, Color(0x23a5ba)), (0.4, Color(0x10699a)), (1, Color(0x082c62))], level, max(level + 300, 780)))
        pen.clipped(water) { pen in
            for i in 0..<5 {
                let n = Double(i), x = 20 + n * 78 + 10 * sin(t * 0.3 + n)
                pen.fill(Pen.shape((x, level - 10)) {
                    $0.addLines([CGPoint(x: x, y: level - 10), CGPoint(x: x + 26, y: level - 10),
                                 CGPoint(x: x - 26, y: level + 430), CGPoint(x: x - 92, y: level + 430)])
                }, Color(0xe8ffff, 0.05 + 0.035 * sin(t * 0.8 + n * 2)))
            }
            for (j, weed) in [(8.0, 250.0, 0x1d8f6e as UInt32), (24, 190, 0x2bb07f), (330, 210, 0x2bb07f), (345, 270, 0x1d8f6e)].enumerated() {
                let color = Color(weed.2)
                let points = (0...9).map { k -> (Double, Double) in
                    let n = Double(k)
                    return (weed.0 + n * 1.5 * sin(t * 1.1 + n * 0.6 + Double(j)), 790 - weed.1 * n / 9)
                }
                pen.line(points, 7, color)
                for k in 2..<9 {
                    let left = k % 2 == 0
                    pen.oval(points[k].0 + (left ? -7 : 7), points[k].1, 8, 3.4, color, turn: left ? 0.5 : -0.5)
                }
            }
            let school: [(Double, Double, Double, Bool, UInt32, UInt32)] = [
                (214, 22, 0.95, true, 0xffb347, 0xff7a45), (486, 17, 0.8, false, 0xff8fb0, 0xe2527e),
                (238, 13, 0.7, false, 0x8ff0d8, 0x2fb8a0), (600, 26, 1, true, 0xffe27a, 0xf2a93b), (455, 30, 0.55, true, 0xc9b8ff, 0x8a74e6),
            ]
            for (i, f) in school.enumerated() {
                let u = loop(t * f.1 + Double(i) * 151, 470) - 60
                let x = f.3 ? u : 352 - u
                pen.passing(x) { $0.fish(x, f.0 + 5 * sin(t + Double(i)), f.2, right: f.3, Color(f.4), Color(f.5), t) }
            }
            pen.fade(unit((q - 0.62) / 0.14)) { pen in
                let f = 0.5 * sin(t * 1.6), x = 422 - loop(t * 9, 520)
                pen.passing(x) { $0.moved(x, 262 + 6 * sin(t * 0.8)) { pen in
                    pen.oval(-12, 9, 4, 11, Color(0x6fc48c), turn: 0.7 + f)
                    pen.oval(12, 9, 3.4, 9, Color(0x6fc48c), turn: -0.6 - f)
                    pen.oval(-24, -1, 6.5, 5, Color(0x7fd29a))
                    pen.oval(0, 0, 20, 12, Color(0x3f9d6a))
                    pen.oval(0, -2, 13, 7, Color(0x58b884))
                    pen.oval(-26, -2.5, 1.1, 1.1, Color(0x112233))
                } }
            }
            for i in 0..<16 {
                let n = Double(i), y = 800 - loop(t * Double(26 + i % 5 * 9) + n * 97, 820)
                let x = loop(n * 67, 352) + 5 * sin(t * 2 + n), r = 1.6 + Double(i % 4) * 1.5
                pen.stroke(Pen.ovalPath(x, y, r, r), 1.2, .white.opacity(0.4))
                pen.oval(x - r * 0.3, y - r * 0.3, r * 0.24, r * 0.24, .white.opacity(0.56))
            }
        }
        pen.stroke(Pen.shape((0, surface(0, 0))) { path in
            for x in stride(from: 5.0, through: 355, by: 5) { path.addLine(to: CGPoint(x: x, y: surface(x, 0))) }
        }, 2.2, Color(0xe4ffff, 0.72))
    }

    /// 사람을 감싸는 물방울. `hop`은 뛰는 동안 0에서 1로 간다.
    func bubble(_ pen: Pen, _ x: Double, _ foot: Double, _ t: Double, hop: Double) {
        guard floats else { return }
        let r = 55.0, s = hop < 1 ? 1 + 0.07 * sin(hop * .pi) : 1 + 0.016 * sin(t * 2.2), y = foot - 43
        let path = Pen.ovalPath(x, y, r / s, r * s)
        pen.fill(path, .radialGradient(Gradient(stops: [
            .init(color: .white.opacity(0.19), location: 0), .init(color: Color(0xbff4ff, 0.12), location: 0.72),
            .init(color: Color(0xd8fbff, 0.48), location: 1),
        ]), center: CGPoint(x: x, y: y), startRadius: 4, endRadius: r))
        pen.stroke(path, 1.8, Color(0xe9feff, 0.69))
        pen.oval(x - 28, y - 29, 11, 5, .white.opacity(0.69), turn: -0.75)
        pen.oval(x - 38, y - 13, 3, 3, .white.opacity(0.56))
    }

    // MARK: 숲

    private func woodBack(_ pen: Pen, _ q: Double, _ t: Double, _ climb: Double) {
        pen.stars(unit((q - 0.68) / 0.2) * 0.9, t, climb)
        pen.once(unit((q - 0.72) / 0.12)) { $0.moon(38, 216, 20) }
        let leaves: [Color] = (q < 0.42 ? [0x2f8a58, 0x1f6e48] : q < 0.76 ? [0xc98a35, 0x9a6a2c] : [0x17463c, 0x103630]).map { Color($0) }
        let trunk = Color(q < 0.42 ? 0x17402f : q < 0.76 ? 0x4a2c1c : 0x0a201e)
        for (x, w) in [(70.0, 16.0), (146, 10), (238, 12), (284, 18)] { pen.box(x - w / 2, 0, w, 800, trunk.opacity(0.32)) }
        pen.fade(band(q, -0.2, 0.72, 0.16) * 0.09) { pen in
            for i in 0..<4 {
                let x = 70 + Double(i) * 90 + 8 * sin(t * 0.3 + Double(i))
                pen.fill(Pen.shape((x, 0)) {
                    $0.addLines([CGPoint(x: x, y: 0), CGPoint(x: x + 34, y: 0), CGPoint(x: x - 120, y: 620), CGPoint(x: x - 196, y: 620)])
                }, Color(0xfff6c8))
            }
        }
        for (j, tree) in [(-8.0, 40.0), (360, 44)].enumerated() {
            let (x, w) = tree, d = j == 0 ? 1.0 : -1.0
            pen.box(x - w / 2, -10, w, 820, trunk, radius: 8)
            for i in 0..<9 {
                let n = Double(i), y = loop(n * 104 + climb * 46 + Double(j) * 50, 940) - 70
                pen.line([(x + d * w * 0.3, y), (x + d * (w * 0.5 + 26), y - 14)], 5, trunk)
                for (k, leaf) in [(20.0, -20.0, 15.0), (36, -12, 12), (30, -26, 13), (12, -8, 10)].enumerated() {
                    pen.oval(x + d * (w * 0.5 + leaf.0), y + leaf.1 + 1.5 * sin(t * 1.2 + n + Double(k)), leaf.2, leaf.2 * 0.8, leaves[k % 2])
                }
            }
        }
        pen.once(band(q, -0.2, 0.44, 0.1)) { pen in
            for (bx, by, color, o) in [(300.0, 232.0, 0xffd84d as UInt32, 0.0), (52, 330, 0xff9ac0, 2)] {
                let x = bx + 14 * sin(t * 0.6 + o), y = by + 9 * sin(t * 0.9 + o), w = 2 + 5 * abs(sin(t * 8 + o))
                pen.oval(x - w, y - 2, w, 6, Color(color), turn: 0.3)
                pen.oval(x + w, y - 2, w, 6, Color(color), turn: -0.3)
                pen.line([(x, y - 5), (x, y + 5)], 1.8, Color(0x33241c))
            }
        }
        pen.fade(band(q, 0.36, 0.82, 0.1)) { pen in
            let colors: [Color] = [Color(0xffb84a), Color(0xf07c35), Color(0xffd97a)]
            for i in 0..<11 {
                let n = Double(i)
                pen.oval(loop(n * 71 + 22 * sin(t * 0.8 + n), 352), loop(n * 89 + t * Double(16 + i % 4 * 6) + climb * 24, 800),
                         5.5, 2.7, colors[i % 3], turn: t * 1.2 + n)
            }
        }
        pen.once(unit((q - 0.7) / 0.1)) { pen in
            let x = 306.0, y = 236.0
            pen.line([(352, y + 17), (286, y + 14)], 6, trunk)
            pen.oval(x, y, 11, 14, Color(0x8a6748))
            pen.oval(x, y + 4, 7, 8.5, Color(0xc9a67c))
            for o in [-4.5, 4.5] {
                pen.oval(x + o, y - 6, 4.6, 4.6, Color(0xfff2c8))
                if loop(t, 5) > 0.16 { pen.oval(x + o, y - 6, 2.3, 2.3, Color(0x22160e)) }
            }
            pen.fill(Pen.shape((x - 1.8, y - 3)) {
                $0.addLines([CGPoint(x: x - 1.8, y: y - 3), CGPoint(x: x + 1.8, y: y - 3), CGPoint(x: x, y: y + 1)])
            }, Color(0xffa53d))
        }
        pen.fireflies(18, unit((q - 0.6) / 0.16), t, climb)
    }

    // MARK: 네온 도시

    private func cityBack(_ pen: Pen, _ q: Double, _ t: Double, _ climb: Double) {
        pen.stars(unit((q - 0.3) / 0.4), t, climb)
        pen.fade(unit((q - 0.62) / 0.16) * 0.5) { pen in
            for (hex, y, o) in [(0x3dffc8 as UInt32, 150.0, 0.0), (0x8a6bff, 196, 2), (0x35c8ff, 240, 4)] {
                func edge(_ x: Double) -> Double { y - 46 + 16 * sin(x * 0.016 + t * 0.4 + o) }
                pen.fill(Pen.shape((0, edge(0))) { path in
                    for x in stride(from: 8.0, through: 352, by: 8) { path.addLine(to: CGPoint(x: x, y: edge(x))) }
                    for x in stride(from: 352.0, through: 0, by: -8) { path.addLine(to: CGPoint(x: x, y: edge(x) + 82)) }
                }, Pen.fall([(0, Color(hex, 0)), (0.62, Color(hex, 0.53)), (1, Color(hex, 0))], y - 46, y + 46))
            }
        }
        pen.once(unit((0.62 - q) / 0.14), shift: -20) { pen in
            let y = 236 + q * 190, r = 44.0
            pen.oval(300, y, 66, 66, Color(0xff8ab8, 0.2))
            var stripes = Path()
            for i in 0..<7 {
                stripes.addRect(CGRect(x: 250, y: y - r + (i < 3 ? Double(i) * 18 : 54 + Double(i - 3) * 9), width: 100, height: i < 3 ? 18 : 6))
            }
            pen.clipped(stripes) { $0.fill(Pen.ovalPath(300, y, r, r), Pen.fall([(0, Color(0xffe07a)), (1, Color(0xff4f9e))], y - r, y + r)) }
        }
        pen.buildings(300 + q * 190, 5, Color(q < 0.5 ? 0x5a2a86 : 0x251c66), [Color(0xffb8e6), Color(0xffd98a)], 0.8, count: 14)
        for (i, c) in [(186.0, 34.0, true, 0xff6fd0 as UInt32), (470, 26, false, 0x4ff0ff), (226, 22, false, 0xffe07a)].enumerated() {
            let u = loop(t * c.1 + Double(i) * 170, 480) - 60
            let x = c.2 ? u : 352 - u
            pen.passing(x) { $0.car(x, c.0 + 3 * sin(t + Double(i)), Color(c.3), right: c.2) }
        }
        pen.buildings(392 + q * 330, 17, Color(q < 0.5 ? 0x2a1458 : 0x130c3c), [Color(0x4ff0ff), Color(0xff7ad6), Color(0xffe07a)], 1.15)
    }

    // MARK: 땅과 발판

    func ground(_ pen: Pen, _ y: Double) {
        switch id {
        case "sky":
            pen.hills(y, Color(0x3f9d5c), Color(0x57b86a))
            for (x, k) in [(84.0, 0.8), (270, 0.95)] {
                pen.box(x - 3 * k, y - 22 * k, 6 * k, 24 * k, Color(0x7a5238))
                pen.oval(x, y - 34 * k, 17 * k, 19 * k, Color(0x2f8a50))
            }
            for (i, x) in [96.0, 132, 238, 268].enumerated() {
                pen.oval(x, y + 14 + Double(i % 2) * 9, 3, 3, Color(i % 2 == 1 ? 0xffe08a : 0xffb3c7))
            }
        case "wood":
            pen.hills(y, Color(0x2a7a48), Color(0x3f9a58))
            for (x, k) in [(84.0, 1.0), (268, 0.8)] {
                pen.box(x - 5 * k, y - 16 * k, 10 * k, 20 * k, Color(0xf6e9d2), radius: 4 * k)
                pen.clipped(Path(CGRect(x: x - 20 * k, y: y - 32 * k, width: 40 * k, height: 18 * k))) {
                    $0.oval(x, y - 14 * k, 18 * k, 15 * k, Color(0xef5a45))
                }
                for (a, b, r) in [(-9.0, -19.0, 3.0), (1, -24, 3.4), (10, -18, 2.5)] { pen.oval(x + a * k, y + b * k, r * k, r * k, .white) }
            }
            for (i, x) in [110.0, 140, 226, 246].enumerated() {
                pen.line([(x, y + 8), (x + (i % 2 == 1 ? 3 : -3), y - 4)], 2.5, Color(0x8fdc7a))
            }
        case "city":
            pen.box(0, y + 4, 352, 800, Color(0x170b3a))
            pen.neon(176, y + 3, 380, 7, Color(0xff5fd0), Color(0x24124f))
            for (x, w, h) in [(80.0, 26.0, 30.0), (272, 34, 22)] {
                pen.box(x - w / 2, y - h + 4, w, h, Color(0x2b1a5c))
                for i in 0..<3 { pen.box(x - w / 2 + 5, y - h + 10 + Double(i) * 6, w - 10, 2, Color(0x4ff0ff)) }
            }
        default: break
        }
    }

    func step(_ pen: Pen, _ x: Double, _ y: Double, _ w: Double, _ amount: Double, _ q: Double, _ n: Int) {
        switch id {
        case "sky":
            pen.cloud(x, y + 11, w, amount * 0.32, Color(0x0a1a44))
            pen.cloud(x, y + 7, w, amount, cloudColor(q))
        case "wood":
            let c: [UInt32] = q < 0.45 ? [0x8fdc5e, 0x4aa84a, 0xd9f7a4] : q < 0.78 ? [0xf2b84a, 0xc98028, 0xffe6a4] : [0x5fd4a0, 0x2a8f74, 0xc4ffe0]
            func p(_ a: Double, _ b: Double) -> CGPoint { CGPoint(x: a * w, y: b) }
            func leaf(_ o: Double) -> Path {
                Pen.shape((-w * 0.52, 0)) {
                    $0.addCurve(to: p(0.56, -3 + o), control1: p(-0.3, -13), control2: p(0.2, -12))
                    $0.addCurve(to: p(-0.52, 0), control1: p(0.28, 17 + o), control2: p(-0.24, 19 + o))
                }
            }
            pen.fade(amount) { pen in
                pen.moved(x, y + 7, flip: x > 200 || n % 2 != 0) { pen in
                    pen.stroke(Pen.shape((-w * 0.5, 0)) { $0.addCurve(to: p(-1.9, -30), control1: p(-0.95, -6), control2: p(-1.2, -14)) }, 4, Color(c[1]))
                    pen.fill(leaf(4), Color(0x04140c, 0.33))
                    pen.fill(leaf(0), Color(c[1]))
                    pen.fill(Pen.shape((-w * 0.52, 0)) {
                        $0.addCurve(to: p(0.56, -3), control1: p(-0.3, -13), control2: p(0.2, -12))
                        $0.addQuadCurve(to: p(-0.52, 0), control: p(0, 7))
                    }, Color(c[0]))
                    pen.stroke(Pen.shape((-w * 0.46, 0)) { $0.addQuadCurve(to: p(0.5, -3), control: p(0, 6)) }, 1.6, Color(c[2]))
                }
            }
        case "city":
            let hex = ([0x35e0ff, 0xff5fd0, 0xa58bff] as [UInt32])[((n % 3) + 3) % 3]
            pen.fade(amount) { pen in
                pen.fill(Pen.shape((x - w * 0.36, y + 10)) {
                    $0.addLines([CGPoint(x: x - w * 0.36, y: y + 10), CGPoint(x: x + w * 0.36, y: y + 10),
                                 CGPoint(x: x + w * 0.18, y: y + 52), CGPoint(x: x - w * 0.18, y: y + 52)])
                }, Pen.fall([(0, Color(hex, 0.31)), (1, Color(hex, 0))], y + 10, y + 52))
                pen.neon(x, y - 1, w, 11, Color(hex), Color(0x1a0f42))
            }
        default: break
        }
    }

    // MARK: 휴식 장면. 264×264 원 안에 그린다. `b`는 숨에 맞춰 -1과 1을 오간다.

    func restBack(_ pen: Pen, _ t: Double, _ b: Double) {
        switch id {
        case "sky":
            pen.moon(214, 74, 13)
            for i in 0..<4 {
                let n = Double(i)
                pen.cloud(loop(n * 97 + t * (3 + n), 350) - 40, 158 + n * 17, 60 + n * 12, 0.32, Color(0xffe3dc))
            }
        case "water":
            pen.oval(184, 166, 46, 46, Color(0xffd9b8, 0.25))
            pen.oval(184, 166, 34, 34, Color(0xffd9b8))
            for (x, y, k) in [(loop(t * 4, 340) - 40, 124.0, 1.0), (loop(t * 2.6 + 190, 340) - 40, 142, 0.7)] {
                pen.oval(x, y, 34 * k, 6 * k, .white.opacity(0.22))
                pen.oval(x + 12 * k, y - 5 * k, 17 * k, 8 * k, .white.opacity(0.22))
            }
            pen.wave(168 - b * 2, 1.6, 0.05, 0.7, t, Color(0x8a6a92), Color(0x2c4678))
            for i in 0..<5 {
                let n = Double(i), w = 30 - n * 4 + 7 * sin(t * 1.5 + n * 1.3), o = 3 * sin(t + n), y = 175 + n * 8
                pen.line([(184 - w / 2 + o, y), (184 + w / 2 + o, y)], 2.4, Color(0xffd9b8, 0.5 - n * 0.07))
            }
            let jump = loop(t, 9) - 5
            if jump > 0, jump < 1.2 {
                let u = jump / 1.2
                pen.moved(34 + 44 * u, 192 - sin(u * .pi) * 42, turn: -1.1 + 2.2 * u) {
                    $0.fish(0, 0, 0.72, right: true, Color(0xffc27a), Color(0xff9a57), t)
                }
            }
            pen.moved(222 + 5 * sin(t * 0.4), 182 - b * 3 + 2 * sin(t * 1.7 + 1), turn: 0.1 * sin(t * 1.7)) { pen in
                pen.oval(0, 0, 11, 7, Color(0xffd84d))
                pen.oval(-7, -9, 6, 6, Color(0xffd84d))
                pen.fill(Pen.shape((-12, -9)) {
                    $0.addLines([CGPoint(x: -12, y: -9), CGPoint(x: -18, y: -7), CGPoint(x: -12, y: -5.5)])
                }, Color(0xff8a3d))
                pen.oval(-8.5, -10.5, 1.1, 1.1, Color(0x222222))
            }
        case "wood":
            pen.moon(206, 76, 12)
            for (x, w) in [(58.0, 14.0), (96, 9), (168, 10), (204, 15)] { pen.box(x - w / 2, 60, w, 204, Color(0x0d2f2a, 0.5)) }
            pen.fill(Pen.shape((0, 264)) { path in
                for x in stride(from: 0.0, through: 264, by: 6) { path.addLine(to: CGPoint(x: x, y: 226 + 4 * sin(x * 0.06))) }
                path.addLine(to: CGPoint(x: 264, y: 264))
            }, Color(0x14392a))
        default:
            for i in 0..<2 {
                let n = Double(i), u = loop(t * (18 + n * 9) + n * 150, 340) - 40
                pen.car(i == 1 ? 264 - u : u, 140 + n * 17, Color(i == 1 ? 0x4ff0ff : 0xffe07a), right: i == 0)
            }
            pen.buildings(166, 5, Color(0x3a1a6c), [Color(0xffb8e6), Color(0xffd98a)], 0.55, count: 20, width: 264, bottom: 264)
            pen.buildings(206, 17, Color(0x1c0e46), [Color(0x4ff0ff), Color(0xff7ad6)], 0.7, count: 16, width: 264, bottom: 264)
        }
    }

    /// 누운 사람 뒤쪽 받침.
    func restUnder(_ pen: Pen, _ t: Double) {
        switch id {
        case "sky":
            for (x, y, a, b) in [(-46.0, -3.0, 26.0, 19.0), (0, -4, 52, 17), (46, -2, 26, 18)] { pen.oval(x, y, a, b, Color(0xe9d9ee)) }
        case "water":
            pen.stroke(Pen.ovalPath(0, 0, 47, 11).trimmedPath(from: 0.5, to: 1), 15, Color(0x1c9c92))
        case "wood":
            pen.line([(-112, -70), (-70, -28)], 2, Color(0xe9d8b0))
            pen.line([(112, -70), (72, -24)], 2, Color(0xe9d8b0))
            pen.fill(Pen.shape((-76, -32)) {
                $0.addQuadCurve(to: CGPoint(x: 76, y: -28), control: CGPoint(x: 0, y: 26))
                $0.addQuadCurve(to: CGPoint(x: -76, y: -32), control: CGPoint(x: 0, y: 6))
            }, Color(0x8fb23a))
        default:
            for x in [-40.0, 40] {
                let end = 40 + 4 * sin(t * 9)
                pen.fill(Pen.shape((x - 12, 10)) {
                    $0.addLines([CGPoint(x: x - 12, y: 10), CGPoint(x: x + 12, y: 10), CGPoint(x: x + 4, y: end), CGPoint(x: x - 4, y: end)])
                }, Pen.fall([(0, Color(0x4ff0ff, 0.35)), (1, Color(0x4ff0ff, 0))], 10, 46))
            }
            pen.moved(-56, -12, turn: -0.5) { $0.neon(0, -6, 34, 11, Color(0xff5fd0), Color(0x24124f)) }
        }
    }

    /// 누운 사람 앞쪽 받침.
    func restOver(_ pen: Pen) {
        switch id {
        case "sky":
            for (x, y, a, b) in [(-54.0, 7.0, 20.0, 12.0), (-24, 10, 26, 14), (14, 11, 30, 14), (50, 7, 22, 12)] { pen.oval(x, y, a, b, .white) }
        case "water":
            let ring = Pen.ovalPath(0, 0, 47, 11)
            for i in 0..<8 {
                let n = Double(i)
                pen.stroke(ring.trimmedPath(from: n / 16, to: (n + 1) / 16), 15, i % 2 == 1 ? .white : Color(0x35cfc0), butt: i % 7 != 0)
            }
        case "wood":
            let cloth = Pen.shape((-76, -32)) {
                $0.addQuadCurve(to: CGPoint(x: 0, y: 4), control: CGPoint(x: -36, y: 6))
                $0.addQuadCurve(to: CGPoint(x: 76, y: -28), control: CGPoint(x: 38, y: 4))
                $0.addQuadCurve(to: CGPoint(x: 0, y: 24), control: CGPoint(x: 44, y: 24))
                $0.addQuadCurve(to: CGPoint(x: -76, y: -32), control: CGPoint(x: -44, y: 24))
            }
            pen.fill(cloth, Color(0xc9ee6e))
            pen.clipped(cloth) { pen in
                for x in [-54.0, -30, -6, 18, 42] { pen.line([(x, -40), (x + 7, 30)], 6, Color(0xfff7dc)) }
            }
        default:
            pen.neon(2, -1, 134, 13, Color(0xff5fd0), Color(0x24124f))
        }
    }

    func restFront(_ pen: Pen, _ t: Double, _ b: Double) {
        switch id {
        case "sky":
            for i in 0..<5 {
                let n = Double(i)
                pen.cloud(n * 66 - 4 + 6 * sin(t * 0.4 + n), 250 - b * 3 + Double(i % 2) * 8, 96, 0.85, i % 2 == 1 ? Color(0xf3d3dc) : .white)
            }
        case "water":
            pen.wave(212 - b * 6, 2.6, 0.045, 1.3, t, Color(0x3e74ae, 0.93), Color(0x12305f))
            let a = 4 * sin(t), c = 5 * sin(t * 0.8)
            pen.line([(60 + a, 226 - b * 4), (96 + a, 226 - b * 4)], 2, .white.opacity(0.4))
            pen.line([(150 - c, 236 - b * 3), (176 - c, 236 - b * 3)], 2, .white.opacity(0.4))
        case "wood":
            for (j, tree) in [(-2.0, 40.0), (266, 40)].enumerated() {
                pen.box(tree.0 - tree.1 / 2, 0, tree.1, 264, Color(0x3a2a20))
                for (k, leaf) in [(24.0, -6.0, 20.0), (8, 16, 18), (40, 8, 15), (22, 24, 14)].enumerated() {
                    pen.oval(tree.0 + (j == 1 ? -leaf.0 : leaf.0), 96 + leaf.1 + 1.5 * sin(t + Double(k)), leaf.2, leaf.2 * 0.75,
                             Color(k % 2 == 1 ? 0x1f6e48 : 0x2f8a58))
                }
            }
            for i in 0..<9 {
                let n = Double(i), glow = 0.2 + 0.8 * pow(sin(t * 1.5 + n * 1.4), 2)
                let x = 36 + Double(i * 47 % 196) + 8 * sin(t * 0.6 + n), y = 138 + Double(i * 31 % 98) + 6 * sin(t * 0.8 + n)
                pen.oval(x, y, 7, 7, Color(0xe8ff8a, glow * 0.25))
                pen.oval(x, y, 1.8, 1.8, Color(0xfbffd0, glow))
            }
        default: break
        }
    }
}
