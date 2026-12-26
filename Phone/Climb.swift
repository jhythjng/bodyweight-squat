import SwiftUI

/// 운동 중 풍경의 움직임. 한 개마다 한 칸 뛰어오르고, 전체 진행에 따라 풍경이 바뀐다.
/// 화면을 새로 그리게 하지 않도록 관찰 대상으로 두지 않는다.
final class Climb {
    private struct Puff {
        var x, y, vx, vy, life, size: Double
        var isStar: Bool
    }

    private static let hopTime = 0.62
    private static let height = 58.0

    /// 사람이 설 자리. 화면 좌표다.
    var stage = CGRect.zero
    var isStill = false

    private(set) var time = 0.0
    private(set) var shown = 0.0
    private var target = 0.0
    private var place = 0.0, from = 0.0, to = 0, camera = 0.0
    private var hop = 1.0, since = 0.0
    private(set) var splash = 0.0
    private var squash = 0.0, justLanded = false, isTen = false
    private var puffs: [Puff] = []
    private var last: Date?
    private var plan: UUID?
    private var isPaused = false
    /// 티비에서 멈춰 있는 풍경이 따라가는 진행. 조금씩 끊어서 바꾸어 자주 다시 그리지 않게 한다.
    var scene: Double { (target * 60).rounded(.down) / 60 }

    func set(_ flow: WorkoutFlow, _ now: Date) {
        let count = flow.total
        target = flow.progress(now)
        isPaused = flow.isPaused
        if plan != flow.plan.id {
            plan = flow.plan.id
            place = Double(count); camera = place; to = count
            hop = 1; since = 0; puffs = []
            shown = isStill ? target : max(0, target - 0.03)
        } else if count > to {
            from = place
            to = count
            hop = 0; since = 0; splash = isStill ? 0 : 22
            isTen = flow.reps % 10 == 0 && !isStill
        } else if count < to {
            to = count
            hop = 1
        }
        if isStill { place = Double(to); camera = place; hop = 1; shown = target }
    }

    func advance(_ now: Date) {
        let dt = min(0.05, max(0, last.map { now.timeIntervalSince($0) } ?? 0))
        last = now
        guard !isPaused, !isStill else { return }
        time += dt
        since += dt
        splash *= exp(-dt * 2.6)
        squash = max(0, squash - dt * 3.2)
        shown += (target - shown) * min(1, dt * 3)
        if hop < 1 {
            hop = min(1, hop + dt / Self.hopTime)
            place = from + (Double(to) - from) * hop * hop * (3 - 2 * hop)
            justLanded = hop == 1
        } else {
            place += (Double(to) - place) * min(1, dt * 10)
        }
        camera += (place - camera) * min(1, dt * 9)
        puffs = puffs.compactMap { old in
            var p = old
            p.life -= dt * 1.7
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.vx *= 1 - 2 * dt
            p.vy *= 1 - 2 * dt
            return p.life > 0 ? p : nil
        }
    }

    private func layout(_ width: Double) -> (floor: Double, x: Double, isWide: Bool) {
        let z = width / Pen.width
        return (stage.maxY / z - 15, stage.midX / z, stage.width / z > 200)
    }

    /// 먼 풍경. 티비에서는 앞쪽보다 작게 그린다.
    func drawFar(_ pen: Pen, _ theme: Theme) { theme.back(pen, shown, time, camera, splash: splash) }

    /// 올라온 칸 수.
    var height: Double { camera }

    /// 땅의 높이.
    func ground(_ width: Double) -> Double { layout(width).floor + camera * Self.height }

    /// 지금 보이는 발판. 멀리 있는 것부터다.
    func steps(_ width: Double) -> [(n: Int, x: Double, y: Double, amount: Double)] {
        let (floor, center, isWide) = layout(width), now = Int(camera.rounded(.down))
        return stride(from: now + 4, through: max(1, now - 3), by: -1).compactMap { n in
            let up = Double(n) - camera, y = floor - up * Self.height
            let amount = unit((3.4 - up) / 1.6) * unit((floor + 120 - y) / 60)
            guard amount > 0 else { return nil }
            return (n, center + side(n, isWide), y + (n == to ? squash * 6 : 0) + 1.5 * sin(time * 1.4 + Double(n)), amount * (up < 0.6 ? 1 : 0.82))
        }
    }

    /// 뒤쪽 풍경과 발판.
    func drawBack(_ pen: Pen, _ theme: Theme, width: Double) {
        let (floor, _, isWide) = layout(width), q = shown
        drawFar(pen, theme)
        let ground = ground(width)
        if ground < 830 { theme.ground(pen, ground) }
        if !theme.floats { for step in steps(width) { theme.step(pen, step.x, step.y, isWide ? 88 : 76, step.amount, q, step.n) } }
        // 글자가 잘 읽히도록 위와 아래를 살짝 어둡게 한다.
        // 시간과 자유 운동은 글자가 풍경 위에 바로 놓이므로 더 넓게 어둡게 한다.
        let isBare = !isWide
        let low = isBare ? floor - 6 : floor + 34, high = isBare ? 400.0 : 170.0
        pen.fill(Path(CGRect(x: 0, y: low, width: 352, height: 800)), Pen.fall([
            (0, theme.base.opacity(0)), (isBare ? 0.16 : 0.45, theme.base.opacity(0.62)), (1, theme.base.opacity(0.85)),
        ], low, 780))
        pen.fill(Path(CGRect(x: 0, y: 0, width: 352, height: high)), Pen.fall([
            (0, theme.base.opacity(0.5)), (isBare ? 0.8 : 0.5, theme.base.opacity(isBare ? 0.5 : 0.25)), (1, theme.base.opacity(0)),
        ], 0, high))
    }

    /// 사람의 발이 있는 자리.
    func feet(_ theme: Theme, _ width: Double) -> CGPoint {
        let (floor, center, isWide) = layout(width), floats = theme.floats, t = time
        let k = Int(place.rounded(.down)), part = place - Double(k)
        let x = center + side(k, isWide) * (floats ? 0 : 1 - part) + side(k + 1, isWide) * (floats ? 0 : part) + (floats ? 5 * sin(t * 0.8) : 0)
        let arc = hop < 1 ? sin(hop * .pi) * (floats ? 34 : 24) : floats ? 2.5 * sin(t * 1.6) : 0
        return CGPoint(x: x, y: floor - (floats ? 3 : (place - camera) * Self.height) - arc)
    }

    /// 앞쪽 사람. 원형 그래프보다 앞에 그린다.
    func drawPerson(_ pen: Pen, _ theme: Theme, width: Double) {
        guard stage.width > 0 else { return }
        puff(theme, width)
        drawPuffs(pen, theme)
        drawBody(pen, theme, width: width)
    }

    /// 딛는 순간의 먼지와 열 개마다 터지는 별을 만든다.
    func puff(_ theme: Theme, _ width: Double) {
        guard justLanded || isTen else { return }
        let floor = layout(width).floor, x = feet(theme, width).x
        if justLanded {
            justLanded = false
            squash = 1
            for i in 0..<8 {
                let n = Double(i) - 3.5
                puffs.append(Puff(x: x + n * 7, y: floor + 3, vx: n * 17, vy: -12 - Double(i % 3) * 12, life: 1, size: 4 + Double(i % 3) * 2, isStar: false))
            }
        }
        if isTen {
            isTen = false
            for i in 0..<16 {
                let w = Double(i) * .pi / 8, v = 110 + Double(i % 2) * 55
                puffs.append(Puff(x: x, y: floor - 46, vx: cos(w) * v, vy: sin(w) * v, life: 1.5, size: 6 + Double(i % 2) * 3, isStar: true))
            }
        }
    }

    /// 먼지와 별이 있는 자리.
    var puffPlace: CGRect? {
        guard let first = puffs.first else { return nil }
        return puffs.reduce(CGRect(x: first.x, y: first.y, width: 0, height: 0)) { $0.union(CGRect(x: $1.x, y: $1.y, width: 0, height: 0)) }.insetBy(dx: -12, dy: -12)
    }

    func drawPuffs(_ pen: Pen, _ theme: Theme) {
        let t = time
        for p in puffs {
            if p.isStar {
                var star = Path()
                star.addLines((0..<10).map { i in
                    let w = Double(i) * .pi / 5 - .pi / 2 + t, r = i % 2 == 1 ? p.size * 0.45 : p.size
                    return CGPoint(x: p.x + r * cos(w), y: p.y + r * sin(w))
                })
                pen.fill(star, theme.star.opacity(unit(p.life)))
            } else {
                pen.oval(p.x, p.y, p.size, p.size * 0.8, theme.puff.opacity(unit(p.life)))
            }
        }
    }

    func drawBody(_ pen: Pen, _ theme: Theme, width: Double) {
        let floats = theme.floats, at = feet(theme, width), x = at.x, y = at.y
        func ease(_ v: Double) -> Double { let u = unit(v); return u * u * (3 - 2 * u) }
        let c = since - Self.hopTime
        let dip = isStill ? 0 : hop < 1 ? 0.35 * (1 - ease(hop / 0.25))
            : max(ease(1 - c / 0.25) * 0.45, ease((c - 0.35) / 0.75) * (1 - ease((c - 1.55) / 0.5)))
        let facesRight = floats || (hop < 1 ? side(to, true) > 0 : side(to, true) < 0)
        let size = floats ? 78.0 : 92.0
        theme.bubble(pen, x, y, time, hop: hop)
        pen.moved(x, y - size * 0.967 + size / 2, flip: !facesRight) {
            Figure.draw($0, theme, squat: dip, arms: hop < 1 ? sin(hop * .pi) : 0, size: size, raised: true)
        }
    }

    private func side(_ n: Int, _ isWide: Bool) -> Double { (n % 2 != 0 ? 1 : -1) * (isWide ? 38 : 8) }
}

/// 화면 뒤에 깔리는 풍경.
struct Backdrop: View {
    enum Kind: Equatable { case menu, ready, live, none }

    @Environment(\.accessibilityReduceMotion) private var isStill
    let theme: Theme
    let kind: Kind
    let climb: Climb
    var isPaused = false

    var body: some View {
        if kind == .none {
            Color.black
        } else {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: isStill && kind != .live)) { timeline in
                Canvas(opaque: true) { context, size in
                    var pen = Pen(g: context)
                    pen.g.scaleBy(x: size.width / Pen.width, y: size.width / Pen.width)
                    if kind == .live {
                        climb.isStill = isStill
                        climb.advance(timeline.date)
                        climb.drawBack(pen, theme, width: size.width)
                    } else {
                        let t = isStill ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000)
                        theme.back(pen, theme.menu, t, t * 0.12)
                        let veil: [(Double, Double)] = kind == .ready ? [(0, 0.44), (1, 0.72)] : [(0, 0.3), (0.24, 0.65), (0.5, 0.94), (1, 1)]
                        pen.fill(Path(CGRect(x: 0, y: 0, width: 352, height: 800)),
                                 Pen.fall(veil.map { ($0.0, theme.base.opacity($0.1)) }, 0, 780))
                    }
                }
            }
            .grayscale(isPaused ? 1 : 0)
            .brightness(isPaused ? -0.18 : 0)
        }
    }
}

/// 운동 화면 맨 앞의 사람.
struct Climber: View {
    let theme: Theme
    let climb: Climb
    var isPaused = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60)) { timeline in
            Canvas { context, size in
                _ = timeline.date
                var pen = Pen(g: context)
                pen.g.scaleBy(x: size.width / Pen.width, y: size.width / Pen.width)
                climb.drawPerson(pen, theme, width: size.width)
            }
        }
        .grayscale(isPaused ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
