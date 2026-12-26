import SwiftUI

/// 대결 장면의 움직임. 한 개마다 용사가 뛰어들어 때리고, 체력이 다하면 상대가 터진다.
/// 화면을 새로 그리게 하지 않도록 관찰 대상으로 두지 않는다.
final class Battle {
    private struct Note { var text: String; var x, y, life: Double; var isBig: Bool; var isTitle = false }
    private struct Spark { var x, y, vx, vy, life, size: Double; var color: Color; var isStar: Bool }

    /// 이만큼 쉬지 않고 이어 하면 콤보가 끊기지 않는다(초).
    private static let patience = 7.0

    var stage = CGRect.zero
    var isStill = false
    var level = 1
    private(set) var combo = 0
    private var time = 0.0, since = 9.0
    private var strike = 1.0, power = 1.0
    private var shake = 0.0, flash = 0.0, hurt = 0.0
    private var seen = 0, beaten = 0, current = 0
    private var death: Double?
    private var entry = 0.0
    private var isFighting = false, isPaused = false
    private var notes: [Note] = [], sparks: [Spark] = []
    private var plan: UUID?
    private var last: Date?
    private var game: Game.Stage?

    func set(_ flow: WorkoutFlow) {
        let count = flow.total
        isPaused = flow.isPaused
        if plan != flow.plan.id {
            plan = flow.plan.id
            game = Game.stage(flow.plan)
            seen = count; beaten = flow.sets.count; current = beaten
            combo = 0; strike = 1; death = nil; entry = 0; notes = []; sparks = []; since = 9
        }
        if count > seen { hit(count - seen) }
        seen = count
        if flow.sets.count > beaten {
            beaten = flow.sets.count
            fall()
        }
        if flow.isActive, !isFighting {
            since = 0
            if death != nil { arrive() }
        }
        isFighting = flow.isActive
    }

    private var monster: Game.Monster? { game.flatMap { $0.monsters.indices.contains(current) ? $0.monsters[current] : nil } }
    private var floor: Double { stage.maxY }
    private let heroX = 88.0, foeX = 256.0

    private func hit(_ count: Int) {
        combo += count
        since = 0
        let isSpecial = combo % 5 == 0
        power = isSpecial ? 2 : 1
        strike = 0
        notes.append(Note(text: "\((100 + min(combo, 30) * 10) * Int(power))", x: foeX + 8 + Double(combo % 3 - 1) * 14, y: monster?.isBoss == true ? -122 : -100, life: 1.1, isBig: isSpecial))
        if isSpecial { title("필살기!", 1.1) }
        if isStill { hurt = 0.4 }
    }

    /// 가운데에 뜨는 큰 글자는 한 번에 하나만, 움직이지 않고 개수 아래에 머문다.
    private func title(_ text: String, _ life: Double) {
        notes.removeAll(where: \.isTitle)
        notes.append(Note(text: text, x: 192, y: -164, life: life, isBig: true, isTitle: true))
    }

    private func fall() {
        death = 0
        burst(26, 240, isStar: true)
        title(monster?.isBoss == true ? "대장 처치!" : "처치!", 1.9)
    }

    private func arrive() {
        death = nil
        entry = 0
        current = min(beaten, (game?.monsters.count ?? 1) - 1)
    }

    private func burst(_ count: Int, _ speed: Double, isStar: Bool) {
        guard !isStill else { return }
        let colors = [Color(0xffe066), .white, Color(0xff9f43), Color(0x7ef0ff)]
        for i in 0..<count {
            let a = Double(i) * 2.4, v = speed * (0.4 + 0.6 * Double(i * 7 % 10) / 10)
            sparks.append(Spark(x: foeX, y: -40, vx: cos(a) * v, vy: sin(a) * v - 60, life: 1, size: 4 + Double(i % 3) * 2, color: colors[i % 4], isStar: isStar))
        }
    }

    func advance(_ now: Date) {
        let dt = min(0.05, max(0, last.map { now.timeIntervalSince($0) } ?? 0))
        last = now
        guard !isPaused else { return }
        time += dt
        entry += dt
        if isFighting {
            since += dt
            if since > Self.patience { combo = 0 }
        }
        if strike < 1 {
            let old = strike
            strike = min(1, strike + dt / 0.62)
            // 개수와 소리에 맞춰 0.12초 만에 때린다.
            if old < 0.2, strike >= 0.2 {
                hurt = 1
                shake = isStill ? 0 : 5 * power
                flash = isStill || power < 2 ? 0 : 0.5
                burst(power > 1 ? 18 : 9, 130 * power, isStar: power > 1)
            }
        }
        hurt = max(0, hurt - dt * 2.6)
        shake *= exp(-dt * 9)
        flash = max(0, flash - dt * 2.4)
        if let old = death {
            death = old + dt
            // 쓰러진 자리에 다음 상대가 걸어온다.
            if old + dt > 2.2, beaten < (game?.monsters.count ?? 0) { arrive() }
        }
        notes = notes.compactMap { old in
            var n = old
            n.life -= dt
            n.y -= isStill || n.isTitle ? 0 : 30 * dt
            return n.life > 0 ? n : nil
        }
        sparks = sparks.compactMap { old in
            var s = old
            s.life -= dt * 1.5
            s.x += s.vx * dt
            s.y += s.vy * dt
            s.vy += 420 * dt
            return s.life > 0 ? s : nil
        }
    }

    func draw(_ outer: Pen, _ theme: Theme, width: Double) {
        let z = width / Pen.width, floor = stage.maxY / z - 26, t = isStill ? 0 : time
        guard stage.width > 0 else { return theme.back(outer, theme.battle, t, 0) }
        var pen = outer
        pen.g.translateBy(x: shake * sin(time * 71), y: shake * 0.6 * cos(time * 83))
        theme.back(pen, theme.battle, t, t * 0.1)
        theme.arena(pen, floor + 4, t)
        // 글자가 놓이는 위와 아래를 어둡게 한다.
        pen.fill(Path(CGRect(x: -10, y: -10, width: 372, height: 420)), Pen.fall([
            (0, theme.base.opacity(0.82)), (0.6, theme.base.opacity(0.55)), (1, theme.base.opacity(0))], 0, 400))
        pen.fill(Path(CGRect(x: -10, y: floor + 14, width: 372, height: 800)), Pen.fall([
            (0, theme.base.opacity(0)), (0.12, theme.base.opacity(0.7)), (1, theme.base.opacity(0.92))], floor + 14, 780))
        pen.g.translateBy(x: 0, y: floor)
        for actor in Actor.allCases { draw(actor, pen, theme) }
        if flash > 0 { outer.fill(Path(CGRect(x: -400, y: -400, width: 1200, height: 1600)), .white.opacity(flash * 0.45)) }
    }

    /// 따로 움직이는 것들. 티비에서는 저마다 작은 자리에 그려서 화면 전체를 다시 그리지 않는다.
    /// 큰 화면이 통째로 흔들리거나 번쩍이면 깜박이는 것처럼 보이므로 티비에서는 흔들림과 번쩍임을 쓰지 않는다.
    enum Actor: CaseIterable { case foe, hero, slash, sparks, notes, combo }

    /// 그릴 것이 있는 자리. 바닥이 0이다. 없으면 그리지 않아도 된다.
    func place(_ actor: Actor) -> CGRect? {
        switch actor {
        case .foe:
            guard let monster, death.map({ $0 < 0.55 && !isStill }) ?? true else { return nil }
            let at = foeAt, r = monster.isBoss ? 1.42 : 1.0
            return CGRect(x: at.x - 84 * r, y: at.y - 122 * r, width: 168 * r, height: 134 * r)
        case .hero:
            let at = heroAt
            return CGRect(x: at.x - 68, y: at.y - 130, width: 154, height: 142)
        case .slash: return strike > 0.13 && strike < 0.43 && !isStill ? CGRect(x: foeX - 76, y: -136, width: 130, height: 150) : nil
        case .sparks:
            guard let first = sparks.first else { return nil }
            var box = CGRect(x: first.x, y: first.y, width: 0, height: 0)
            for s in sparks { box = box.union(CGRect(x: s.x, y: s.y, width: 0, height: 0)) }
            return box.insetBy(dx: -14, dy: -14)
        case .notes:
            guard let first = notes.first else { return nil }
            var box = CGRect(x: first.x, y: first.y, width: 0, height: 0)
            for n in notes { box = box.union(CGRect(x: n.x - 80, y: n.y - 22, width: 160, height: 46)) }
            return box
        case .combo: return combo >= 2 ? CGRect(x: heroX - 62, y: -168, width: 112, height: 40) : nil
        }
    }

    func draw(_ actor: Actor, _ pen: Pen, _ theme: Theme) {
        let t = isStill ? 0 : time
        switch actor {
        case .foe: foe(pen, theme, t)
        case .hero: hero(pen, theme, t)
        case .slash: slash(pen)
        case .sparks:
            for s in sparks {
                if s.isStar { pen.fill(Self.star(s.x, s.y, s.size * 1.5, time * 4), s.color.opacity(unit(s.life * 1.6))) }
                else { pen.oval(s.x, s.y, s.size * s.life, s.size * s.life, s.color) }
            }
        case .notes:
            for n in notes {
                let size = n.isBig ? 32.0 : 25, text = Text(n.text).font(.system(size: size, weight: .heavy, design: .rounded))
                var g = pen.g
                g.opacity = unit(n.life * 2.5)
                g.draw(text.foregroundStyle(.black.opacity(0.65)), at: CGPoint(x: n.x + 1.5, y: n.y + 2.5))
                g.draw(text.foregroundStyle(n.isBig ? Color(0xffe066) : .white), at: CGPoint(x: n.x, y: n.y))
            }
        case .combo:
            guard combo >= 2 else { return }
            let fresh = 1 + 0.25 * max(0, 1 - since * 3)
            pen.moved(heroX - 6, -148, scale: isStill ? 1 : fresh) {
                $0.box(-42, -14, 84, 28, .black.opacity(0.6), radius: 14)
                $0.g.draw(Text("콤보 \(combo)").font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(theme.accent), at: .zero)
            }
        }
    }

    /// 상대가 선 자리.
    private var foeAt: CGPoint {
        if let death { let k = unit(death / 0.55); return CGPoint(x: foeX + 60 * k, y: -90 * k) }
        let come = isStill ? 1 : 1 - pow(1 - unit(entry / 0.8), 3), back = strike < 1 ? 16 * power * hurt : 0
        return CGPoint(x: foeX + back + (1 - come) * 130, y: 0)
    }

    /// 용사가 선 자리.
    private var heroAt: CGPoint {
        let go = isStill ? 0 : strike < 0.2 ? ease(strike / 0.2) : 1 - ease((strike - 0.38) / 0.62)
        let arc = isStill || strike >= 1 ? 0 : sin(unit(strike / 0.3) * .pi) * 40 + sin(unit((strike - 0.38) / 0.62) * .pi) * 18
        return CGPoint(x: heroX + go * 104, y: -arc)
    }

    private func ease(_ v: Double) -> Double { let u = unit(v); return u * u * (3 - 2 * u) }

    private func foe(_ pen: Pen, _ theme: Theme, _ t: Double) {
        guard let monster else { return }
        let size = monster.isBoss ? 1.42 : 1.0, at = foeAt
        if let death {
            let k = unit(death / 0.55)
            guard k < 1, !isStill else { return }
            pen.fade(1 - k) { pen in
                pen.moved(at.x, at.y, turn: k * 2.4) { monster.draw($0, theme.id, t, hurt: 1, scale: size * (1 - k * 0.5)) }
            }
        } else {
            pen.fade(isStill ? 1 : 1 - pow(1 - unit(entry / 0.8), 3)) { pen in
                pen.moved(at.x, at.y) { monster.draw($0, theme.id, t, hurt: hurt, scale: size) }
            }
        }
    }

    private func hero(_ pen: Pen, _ theme: Theme, _ t: Double) {
        // 때리지 않을 때는 앉았다 일어나며 다음 한 개를 이끈다.
        let c = since - 0.8
        let dip = isStill || !isFighting || strike < 1 ? 0 : max(0, ease((c - 0.1) / 0.7) * (1 - ease((c - 1.2) / 0.5)))
        let swing = strike < 1 && !isStill ? (strike < 0.12 ? -1.5 : -1.5 + 2.7 * ease((strike - 0.12) / 0.12)) : 0
        let at = heroAt, size = 128.0
        if level >= 30 { pen.oval(at.x, -56, 56, 66, Color(0xfff0a0, 0.16 + 0.06 * sin(t * 3))) }
        pen.moved(at.x, at.y - size * 0.967 + size / 2) {
            Figure.draw($0, theme, squat: dip, arms: 0, size: size, raised: true, level: level, swing: swing, time: t)
        }
    }

    private func slash(_ pen: Pen) {
        if strike > 0.13, strike < 0.43, !isStill {
            let k = (strike - 0.13) / 0.3, color = level >= 20 ? Color(0xff8a2b) : power > 1 ? Color(0xffe066) : .white
            pen.fade(1 - k) { pen in
                pen.stroke(Pen.shape((foeX - 46, -112)) {
                    $0.addQuadCurve(to: CGPoint(x: foeX - 26, y: -14), control: CGPoint(x: foeX + 44, y: -66))
                }, 13 * power * (1 - k * 0.6), color)
            }
        }
    }

    static func star(_ x: Double, _ y: Double, _ r: Double, _ turn: Double = 0) -> Path {
        var path = Path()
        path.addLines((0..<10).map { i in
            let w = Double(i) * .pi / 5 - .pi / 2 + turn, d = i % 2 == 1 ? r * 0.46 : r
            return CGPoint(x: x + d * cos(w), y: y + d * sin(w))
        })
        path.closeSubpath()
        return path
    }
}

extension Theme {
    /// 대결 장면에서 쓰는 풍경의 진행 정도.
    var battle: Double { ["wood": 0.1, "water": 0.75, "sky": 0.2, "city": 0.2][id] ?? 0.5 }

    func arena(_ pen: Pen, _ y: Double, _ t: Double) {
        switch id {
        case "water":
            pen.hills(y, Color(0xb79a62), Color(0xd9bd80))
            guard !pen.isStill else { return }
            for (x, h) in [(24.0, 54.0), (40, 36), (322, 60), (338, 40)] {
                pen.grass(x, y, h, t)
            }
        case "fire":
            pen.hills(y, Color(0x3a1a20), Color(0x4a242a))
            for (x, w) in [(30.0, 40.0), (176, 54), (316, 38)] {
                pen.oval(x, y + 14, w, 6, Color(0xff5a1f).opacity(0.8 + 0.2 * sin(t * 2 + x)))
                pen.oval(x, y + 13, w * 0.7, 3.4, Color(0xffc04d))
            }
        default: ground(pen, y)
        }
    }

    /// 화산. 게임에만 나온다.
    func fireBack(_ pen: Pen, _ t: Double) {
        if pen.isTiled {
            // 이어 붙인 자리에서 둥근 빛이 끊겨 보이지 않게 고르게 번지게 한다.
            pen.fill(Path(CGRect(x: 0, y: 160, width: 352, height: 340)), Pen.fall([(0, Color(0xff6a2b, 0)), (0.6, Color(0xff6a2b, 0.2)), (1, Color(0xff6a2b, 0))], 160, 500))
        } else {
            pen.oval(176, 330, 190, 150, Color(0xff6a2b, 0.18))
        }
        pen.fill(Pen.shape((-20, 640)) {
            $0.addLines([CGPoint(x: -20, y: 640), CGPoint(x: 126, y: 306), CGPoint(x: 150, y: 318), CGPoint(x: 176, y: 308), CGPoint(x: 204, y: 318), CGPoint(x: 226, y: 304), CGPoint(x: 372, y: 640)])
        }, Pen.fall([(0, Color(0x5a2430)), (1, Color(0x2a1018))], 304, 640))
        let glow = 0.8 + 0.2 * sin(t * 1.7)
        for line in [[(170.0, 314.0), (162, 372), (178, 420), (158, 520), (172, 640)], [(198, 318), (212, 390), (204, 450), (232, 560), (228, 640)]] {
            pen.line(line, 11, Color(0xff5a1f, 0.5 * glow))
            pen.line(line, 5, Color(0xffc04d, glow))
        }
        guard !pen.isStill else { return }
        for i in 0..<26 {
            let n = Double(i), k = loop(t * (0.1 + Double(i % 4) * 0.03) + n * 0.37, 1)
            pen.oval(loop(n * 71 + 24 * sin(t * 0.8 + n), 352), 660 - k * 620, 2.4 * (1 - k * 0.5), 2.4 * (1 - k * 0.5), Color(i % 3 == 0 ? 0xffe066 : 0xff8a3a).opacity(1 - k))
        }
        for i in 0..<4 { pen.cloud(loop(Double(i) * 118 + t * 5, 460) - 54, 230 - Double(i % 2) * 54, 130, 0.35, Color(0x2a1420)) }
    }
}

/// 화면 뒤에 깔리는 대결 장면.
struct BattleScene: View {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let theme: Theme
    let battle: Battle
    let level: Int
    var isPaused = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60)) { timeline in
            Canvas(opaque: true) { context, size in
                var pen = Pen(g: context)
                pen.g.scaleBy(x: size.width / Pen.width, y: size.width / Pen.width)
                battle.isStill = isStill
                battle.level = level
                battle.advance(timeline.date)
                battle.draw(pen, theme, width: size.width)
            }
        }
        .grayscale(isPaused ? 1 : 0)
        .brightness(isPaused ? -0.18 : 0)
        .accessibilityHidden(true)
    }
}
