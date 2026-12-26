import SwiftUI

/// 테마 그림을 그리는 도구. 좌표는 폭 352짜리 화면을 기준으로 한다.
struct Pen {
    var g: GraphicsContext
    /// 넓은 티비를 채우려고 이어 붙이는 그림인지.
    var isTiled = false
    /// 이어 붙인 것 가운데 가운데 한 장이 아닌 것. 해와 달처럼 하나뿐인 것은 그리지 않는다.
    var isCopy = false
    /// 멈춰 있는 것만 그린다. 티비는 화면이 커서 매번 다 그리면 버겁다. 풍경은 한 번만 그리고 움직이는 것은 `Sprite`로 따로 옮긴다.
    var isStill = false

    static let width = 352.0
    static let pi = Double.pi

    func fill(_ path: Path, _ color: Color) { g.fill(path, with: .color(color)) }
    func fill(_ path: Path, _ shading: GraphicsContext.Shading) { g.fill(path, with: shading) }

    func oval(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ color: Color, turn: Double = 0) {
        g.fill(Self.ovalPath(x, y, a, b, turn), with: .color(color))
    }

    static func ovalPath(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ turn: Double = 0) -> Path {
        let path = Path(ellipseIn: CGRect(x: -a, y: -b, width: 2 * a, height: 2 * b))
        return path.applying(CGAffineTransform(translationX: x, y: y).rotated(by: turn))
    }

    func line(_ points: [(Double, Double)], _ width: Double, _ color: Color, butt: Bool = false) {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        stroke(path, width, color, butt: butt)
    }

    func stroke(_ path: Path, _ width: Double, _ color: Color, butt: Bool = false) {
        g.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: butt ? .butt : .round, lineJoin: .round))
    }

    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color, radius: Double = 0) {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        g.fill(radius > 0 ? Path(roundedRect: rect, cornerRadius: radius) : Path(rect), with: .color(color))
    }

    func fade(_ amount: Double, _ draw: (Pen) -> Void) {
        guard amount > 0 else { return }
        var pen = self
        pen.g.opacity *= min(1, amount)
        draw(pen)
    }

    /// 하나뿐인 것. 이어 붙인 그림에서는 가운데 한 장에만, 가장자리에서 잘리지 않게 `shift`만큼 옮겨 그린다.
    func once(_ amount: Double, shift: Double = 0, _ draw: (Pen) -> Void) {
        if !isCopy { fade(amount) { $0.moved(isTiled ? shift : 0, 0, draw) } }
    }

    /// 옆으로 지나가는 것. 이어 붙인 그림에서는 이은 자리에서 잘리지 않게 가장자리에서 흐려진다.
    func passing(_ x: Double, _ draw: (Pen) -> Void) {
        if isTiled { once(unit(min(x - 34, Self.width - 34 - x) / 30), draw) } else { draw(self) }
    }

    func moved(_ x: Double, _ y: Double, turn: Double = 0, scale: Double = 1, flip: Bool = false, _ draw: (Pen) -> Void) {
        var pen = self
        pen.g.translateBy(x: x, y: y)
        pen.g.rotate(by: .radians(turn))
        pen.g.scaleBy(x: flip ? -scale : scale, y: scale)
        draw(pen)
    }

    /// 폭 352짜리 그림을 좌우로 뒤집어 가며 이어 붙여 넓은 화면을 채운다.
    func tiled(_ range: ClosedRange<Double>, _ draw: (Pen) -> Void) {
        // 이은 자리가 보이지 않게 조금 겹친다.
        let step = Self.width - 1.5
        for k in Int((range.lowerBound / step).rounded(.down))...Int((range.upperBound / step).rounded(.up)) - 1 {
            let isFlipped = k % 2 != 0, left = Double(k) * step
            clipped(Path(CGRect(x: left, y: -2000, width: Self.width, height: 6000))) { pen in
                var pen = pen
                pen.isTiled = true
                pen.isCopy = k != 0
                pen.moved(isFlipped ? left + Self.width : left, 0, flip: isFlipped, draw)
            }
        }
    }

    func clipped(_ path: Path, _ draw: (Pen) -> Void) {
        var pen = self
        pen.g.clip(to: path)
        draw(pen)
    }

    /// 위에서 아래로 이어지는 색.
    static func fall(_ stops: [(Double, Color)], _ from: Double, _ to: Double) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: stops.map { .init(color: $0.1, location: $0.0) }),
                        startPoint: CGPoint(x: 0, y: from), endPoint: CGPoint(x: 0, y: to))
    }

    static func shape(_ start: (Double, Double), _ add: (inout Path) -> Void) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: start.0, y: start.1))
        add(&path)
        return path
    }

    // MARK: 여러 테마가 같이 쓰는 그림

    func stars(_ amount: Double, _ t: Double, _ climb: Double) {
        fade(amount) { pen in
            for i in 0..<46 {
                let n = Double(i)
                let x = (n * 97.3).truncatingRemainder(dividingBy: 352)
                let y = (n * 61.7 + n * n * 3.1 + climb * 5).truncatingRemainder(dividingBy: 780)
                let size = 0.6 + Double(i * 7 % 5) * 0.28
                pen.oval(x, y, size, size, .white.opacity(0.35 + 0.6 * pow(sin(t * 1.3 + n * 1.7), 2)))
            }
        }
    }

    func moon(_ x: Double, _ y: Double, _ r: Double) {
        oval(x, y, r, r, Color(0xf2ecd6))
        for (p, q, z) in [(-0.33, -0.28, 0.21), (0.28, 0.24, 0.28), (0.24, -0.48, 0.12)] {
            oval(x + p * r, y + q * r, z * r, z * r, Color(0xd9d0b2))
        }
    }

    func cloud(_ x: Double, _ y: Double, _ w: Double, _ amount: Double, _ color: Color) {
        guard amount > 0 else { return }
        var path = Path(roundedRect: CGRect(x: x - w * 0.49, y: y - w * 0.04, width: w * 0.98, height: w * 0.19), cornerRadius: w * 0.09)
        for (p, q, z) in [(-0.32, -0.02, 0.17), (-0.1, -0.15, 0.23), (0.15, -0.1, 0.2), (0.34, 0, 0.15)] {
            path.addEllipse(in: CGRect(x: x + (p - z) * w, y: y + (q - z) * w, width: 2 * z * w, height: 2 * z * w))
        }
        fill(path, color.opacity(min(1, amount)))
    }

    func fish(_ x: Double, _ y: Double, _ k: Double, right: Bool, _ body: Color, _ fin: Color, _ t: Double) {
        moved(x, y, scale: k, flip: !right) { pen in
            let w = 4 * sin(t * 9 + y)
            pen.fill(Pen.shape((-9, 0)) {
                $0.addLines([CGPoint(x: -9, y: 0), CGPoint(x: -20, y: -8 + w), CGPoint(x: -17, y: w * 0.6), CGPoint(x: -20, y: 8 + w)])
                $0.closeSubpath()
            }, fin)
            pen.oval(0, 0, 13, 7.5, body)
            pen.oval(-1, 0, 2.4, 7.1, fin)
            pen.oval(7, -1.8, 1.9, 1.9, .white)
            pen.oval(7.6, -1.8, 1, 1, Color(0x14202c))
        }
    }

    func balloon(_ x: Double, _ y: Double) {
        oval(x, y, 18, 20, Color(0xff6b4a))
        oval(x, y, 10, 20, Color(0xffd84d))
        oval(x, y, 3.6, 20, Color(0xff6b4a))
        line([(x - 9, y + 17), (x - 4, y + 29)], 1.2, .white)
        line([(x + 9, y + 17), (x + 4, y + 29)], 1.2, .white)
        box(x - 5, y + 28, 10, 7, Color(0x8a5a3c))
    }

    func bird(_ x: Double, _ y: Double, _ wing: Double) {
        stroke(Pen.shape((x - 8, y - wing)) {
            $0.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - 3, y: y - 3))
            $0.addQuadCurve(to: CGPoint(x: x + 8, y: y - wing), control: CGPoint(x: x + 3, y: y - 3))
        }, 2, .white)
    }

    func butterfly(_ x: Double, _ y: Double, _ wing: Double, _ color: Color) {
        oval(x - wing, y - 2, wing, 6, color, turn: 0.3)
        oval(x + wing, y - 2, wing, 6, color, turn: -0.3)
        line([(x, y - 5), (x, y + 5)], 1.8, Color(0x33241c))
    }

    func owl(_ x: Double, _ y: Double, isAwake: Bool) {
        oval(x, y, 11, 14, Color(0x8a6748))
        oval(x, y + 4, 7, 8.5, Color(0xc9a67c))
        for o in [-4.5, 4.5] {
            oval(x + o, y - 6, 4.6, 4.6, Color(0xfff2c8))
            if isAwake { oval(x + o, y - 6, 2.3, 2.3, Color(0x22160e)) }
        }
        fill(Pen.shape((x - 1.8, y - 3)) {
            $0.addLines([CGPoint(x: x - 1.8, y: y - 3), CGPoint(x: x + 1.8, y: y - 3), CGPoint(x: x, y: y + 1)])
        }, Color(0xffa53d))
    }

    /// 물풀. `y`에서 위로 `height`만큼 자란다.
    func weed(_ x: Double, _ y: Double, _ height: Double, _ color: Color, _ t: Double, _ o: Double) {
        let points = (0...9).map { k -> (Double, Double) in
            let n = Double(k)
            return (x + n * 1.5 * sin(t * 1.1 + n * 0.6 + o), y - height * n / 9)
        }
        line(points, 7, color)
        for k in 2..<9 {
            let left = k % 2 == 0
            oval(points[k].0 + (left ? -7 : 7), points[k].1, 8, 3.4, color, turn: left ? 0.5 : -0.5)
        }
    }

    /// 바닥에 난 짧은 풀.
    func grass(_ x: Double, _ y: Double, _ height: Double, _ t: Double) {
        stroke(Pen.shape((x, y + 8)) {
            $0.addQuadCurve(to: CGPoint(x: x + 8 * sin(t + x), y: y - height), control: CGPoint(x: x - 10 * sin(t * 1.1 + x), y: y - height / 2))
        }, 7, Color(0x2f9a78))
    }

    func turtle(_ f: Double) {
        oval(-12, 9, 4, 11, Color(0x6fc48c), turn: 0.7 + f)
        oval(12, 9, 3.4, 9, Color(0x6fc48c), turn: -0.6 - f)
        oval(-24, -1, 6.5, 5, Color(0x7fd29a))
        oval(0, 0, 20, 12, Color(0x3f9d6a))
        oval(0, -2, 13, 7, Color(0x58b884))
        oval(-26, -2.5, 1.1, 1.1, Color(0x112233))
    }

    func fireflies(_ count: Int, _ amount: Double, _ t: Double, _ climb: Double) {
        guard amount > 0 else { return }
        for i in 0..<count {
            let n = Double(i)
            let x = (n * 83 + 26 * sin(t * 0.5 + n * 2)).truncatingRemainder(dividingBy: 352)
            let y = (n * 127 + climb * 30 + 18 * sin(t * 0.7 + n)).truncatingRemainder(dividingBy: 800)
            let glow = amount * (0.25 + 0.75 * pow(sin(t * 1.8 + n * 1.3), 2))
            oval(x, y, 9, 9, Color(0xe8ff8a, min(1, glow * 0.22)))
            oval(x, y, 2.1, 2.1, Color(0xf6ffc4, min(1, glow)))
        }
    }

    func buildings(_ base: Double, _ seed: Int, _ color: Color, _ lights: [Color], _ k: Double, count: Int = 11,
                   width: Double = 352, bottom: Double = 790) {
        var walls = Path(), windows = [Path](repeating: Path(), count: lights.count), x = -14.0
        for i in 0..<count where x < width {
            let w = Double(26 + (i * 37 + seed) % 24) * k, top = base + Double((i * 53 + seed * 7) % 96) * k
            walls.addRect(CGRect(x: x, y: top, width: w, height: max(0, bottom - top)))
            if (i + seed) % 3 == 0 { walls.addRect(CGRect(x: x + w * 0.45, y: top - 16 * k, width: 2 * k, height: 16 * k)) }
            for r in 0..<15 {
                for c in 0..<3 where (i * 7 + r * 5 + c * 3 + seed) % 4 == 0 {
                    windows[(i + r + c) % lights.count].addRect(CGRect(
                        x: x + w * (0.18 + Double(c) * 0.26), y: top + Double(9 + r * 13) * k, width: w * 0.13, height: 5.5 * k))
                }
            }
            x += w + 2 * k
        }
        fill(walls, color)
        for (path, light) in zip(windows, lights) { fill(path, light) }
    }

    func car(_ x: Double, _ y: Double, _ color: Color, right: Bool) {
        let d = right ? 1.0 : -1.0
        fill(Path(CGRect(x: min(x, x - d * 46), y: y - 1, width: 46, height: 2.4)),
             .linearGradient(Gradient(colors: [color.opacity(0), color]), startPoint: CGPoint(x: x - d * 46, y: 0), endPoint: CGPoint(x: x, y: 0)))
        box(x - 7, y - 3.5, 15, 6, Color(0xe9e4ff), radius: 3)
        oval(x + d * 7, y, 2, 2, color)
    }

    func neon(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color, _ inside: Color) {
        let path = Path(roundedRect: CGRect(x: x - w / 2, y: y, width: w, height: h), cornerRadius: h / 2)
        fill(path, inside)
        for (width, amount) in [(11, 0.12), (6, 0.26), (2.2, 1)] { stroke(path, width, color.opacity(amount)) }
    }

    func hills(_ y: Double, _ back: Color, _ front: Color) {
        for (up, color) in [(26.0, back), (0, front)] {
            fill(Pen.shape((0, 790)) { path in
                for x in stride(from: 0.0, through: 352, by: 8) {
                    path.addLine(to: CGPoint(x: x, y: y - up + (up > 0 ? 9 * sin(x * 0.022 + 1) : 3 * sin(x * 0.03))))
                }
                path.addLine(to: CGPoint(x: 352, y: 790))
            }, color)
        }
    }

    /// 휴식 장면의 물결.
    func wave(_ y: Double, _ a: Double, _ k: Double, _ speed: Double, _ t: Double, _ top: Color, _ bottom: Color) {
        fill(Pen.shape((0, 264)) { path in
            for x in stride(from: 0.0, through: 264, by: 4) {
                path.addLine(to: CGPoint(x: x, y: y + a * sin(x * k + t * speed) + a * 0.5 * sin(x * k * 1.9 - t * speed * 0.7)))
            }
            path.addLine(to: CGPoint(x: 264, y: 264))
        }, Pen.fall([(0, top), (1, bottom)], y, 264))
    }
}

/// 0과 1 사이로 자른다.
func unit(_ x: Double) -> Double { min(1, max(0, x)) }
/// a에서 b 사이에서만 서서히 나타났다 사라진다.
func band(_ q: Double, _ a: Double, _ b: Double, _ w: Double = 0.1) -> Double { unit((q - a) / w) * unit((b - q) / w) }
/// 시간에 따라 되풀이해 흐르는 자리. 나머지는 항상 0 이상이다.
func loop(_ x: Double, _ size: Double) -> Double { let r = x.truncatingRemainder(dividingBy: size); return r < 0 ? r + size : r }
