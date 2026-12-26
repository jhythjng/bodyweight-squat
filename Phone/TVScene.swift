import SwiftUI

/// 티비의 풍경. 먼 풍경은 작게, 사람과 상대는 크게 그리고, 글자가 놓이는 왼쪽을 어둡게 한다.
struct TVScene: View {
    enum Cast {
        case none
        case climb(Climb)
        case battle(Battle, level: Int)
        /// 스테이지를 고를 때. 용사 앞에 상대가 줄지어 선다.
        case lineup(Game.Stage, level: Int)
    }

    @Environment(\.accessibilityReduceMotion) private var isStill
    let theme: Theme
    let cast: Cast
    var isPaused = false
    /// 화면 전체를 어둡게 하는 정도.
    var veil = 0.0

    /// 먼 풍경의 크기. 1280 가운데 800이 보인다.
    fileprivate static let far = 1.6

    var body: some View {
        // 4K 화면 전체를 매번 그리면 아이폰이 따라가지 못한다. 멈춰 있는 풍경은 한 번만 그리고, 그 위에 움직이는 것만 다시 그린다.
        TimelineView(.animation(minimumInterval: 1 / 60, paused: isPaused || isStill && !isLive)) { timeline in
            let now = timeline.date, _ = advance(now)
            ZStack {
                Sheets(sheet: sheet(.back))
                if theme.id == "water" {
                    Drawing(sheet: sheet(.deep)).equatable()
                        .frame(width: u(1280), height: u(1440))
                        .offset(y: u((theme.waterLevel(progress) - 100) * Self.far))
                        .frame(width: u(1280), height: u(720), alignment: .top)
                }
                Sprites(sprites: movers(now), z: Self.far, left: 260 * Self.far, top: -100 * Self.far, isGray: isPaused, now: now)
                if let floor {
                    Drawing(sheet: sheet(.land)).equatable()
                    if theme.id == "water" { Sprites(sprites: theme.weeds(time(now), floor.y / floor.z + 4), z: floor.z, left: floor.left, top: 0, isGray: isPaused, now: now) }
                }
                actors(now)
            }
        }
        .overlay {
            LinearGradient(stops: [.init(color: theme.base.opacity(0.86), location: 0), .init(color: theme.base.opacity(0.72), location: 0.26), .init(color: theme.base.opacity(0), location: 0.52)],
                           startPoint: .leading, endPoint: .trailing)
            theme.base.opacity(isPaused ? max(veil, 0.35) : veil)
        }
        .accessibilityHidden(true)
    }

    private var isLive: Bool {
        switch cast {
        case .climb, .battle: return true
        case .none, .lineup: return false
        }
    }

    private var progress: Double {
        switch cast {
        case .none: return theme.menu
        case .climb(let climb): return climb.shown
        case .battle, .lineup: return theme.battle
        }
    }

    /// 앞쪽 땅의 크기와 왼쪽 끝, 바닥의 높이. 땅이 함께 움직이는 운동에는 없다.
    fileprivate typealias Floor = (z: Double, left: Double, y: Double)
    private static let battle: Floor = (2.4, 400, 562)

    private var floor: Floor? {
        switch cast {
        case .none, .climb: return nil
        case .battle: return Self.battle
        case .lineup(let stage, _): return (stage.monsters.count > 3 ? 1.45 : 1.9, 0, 560)
        }
    }

    private func sheet(_ kind: Sheet.Kind) -> Sheet {
        var q = kind == .back ? progress : 0
        if kind == .back, case .climb(let climb) = cast { q = climb.scene }
        return Sheet(kind: kind, theme: theme, q: q, z: floor?.z ?? 0, left: floor?.left ?? 0, y: floor?.y ?? 0, isGray: isPaused)
    }

    private func advance(_ now: Date) {
        switch cast {
        case .none, .lineup: break
        case .climb(let climb):
            climb.isStill = isStill
            climb.stage = CGRect(x: 0, y: 0, width: Pen.width * 2.6, height: 588)
            climb.advance(now)
        case .battle(let battle, let level):
            battle.isStill = isStill
            battle.level = level
            battle.stage = CGRect(x: 0, y: 0, width: Pen.width * 2.4, height: 562)
            battle.advance(now)
        }
    }

    private func time(_ now: Date) -> Double { isStill ? 1 : now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000) }

    /// 먼 풍경에서 움직이는 작은 것들. 구름, 물고기, 불티 같은 것이다.
    private func movers(_ now: Date) -> [Sprite] {
        let t = time(now)
        switch cast {
        case .none: return theme.sprites(theme.menu, t, t * 0.12)
        case .climb(let climb): return theme.sprites(climb.shown, climb.time, climb.height, splash: climb.splash)
        case .battle: return theme.sprites(theme.battle, t, t * 0.1)
        case .lineup: return theme.sprites(theme.battle, t, 0)
        }
    }

    /// 앞쪽에서 움직이는 것들. 저마다 작은 자리에 그린다.
    @ViewBuilder private func actors(_ now: Date) -> some View {
        switch cast {
        case .none: EmptyView()
        case .climb(let climb): climber(climb, now)
        case .battle(let battle, _):
            let floor = Self.battle
            ForEach(Battle.Actor.allCases, id: \.self) { actor in
                if let place = battle.place(actor) {
                    Cell(place: place, z: floor.z, x: floor.left, y: floor.y, isGray: isPaused, now: now) { battle.draw(actor, $0, theme) }
                }
            }
        case .lineup(let stage, let level):
            let floor = floor ?? Self.battle, z = floor.z, t = time(now), count = stage.monsters.count, step = count > 3 ? 143.0 : count > 2 ? 185 : 235
            Cell(place: CGRect(x: -68, y: -130, width: 154, height: 142), z: z, x: count > 3 ? 545 : 585, y: floor.y, now: now) { pen in
                pen.moved(0, 64 - 128 * 0.967) {
                    Figure.draw($0, theme, squat: (1 - cos(t * 2 * .pi / 2.8)) / 2, arms: 0, size: 128, raised: true, level: level, time: t)
                }
            }
            ForEach(stage.monsters.indices, id: \.self) { i in
                let monster = stage.monsters[i], r = monster.isBoss ? 1.3 : 1
                Cell(place: CGRect(x: -84 * r, y: -122 * r, width: 168 * r, height: 134 * r), z: z, x: 1120 - Double(count - 1 - i) * step, y: floor.y, now: now) {
                    monster.draw($0, theme.id, t + Double(i), scale: r)
                }
            }
        }
    }

    @ViewBuilder private func climber(_ climb: Climb, _ now: Date) -> some View {
        let z = 2.6, left = 385.0, width = Pen.width * z, ground = climb.ground(width), _ = climb.puff(theme, width)
        if !theme.floats {
            if ground < 320 {
                Drawing(sheet: sheet(.ground)).equatable().frame(width: u(1280), height: u(720))
                    .offset(y: u((ground - 211) * z)).frame(width: u(1280), height: u(720), alignment: .top)
            }
            ForEach(climb.steps(width), id: \.n) { step in
                Step(theme: theme, q: climb.scene, n: step.n, isFlipped: step.x > 200, isGray: isPaused).equatable()
                    .modifier(Seat(x: left + step.x * z, y: step.y * z, w: Step.size.width * z / 2, h: Step.size.height * z / 2))
                    .opacity(step.amount)
            }
        }
        if let place = climb.puffPlace { Cell(place: place, z: z, x: left, y: 0, isGray: isPaused, now: now) { climb.drawPuffs($0, theme) } }
        let feet = climb.feet(theme, width)
        Cell(place: CGRect(x: feet.x - 62, y: feet.y - 108, width: 124, height: 122), z: z, x: left, y: 0, isGray: isPaused, now: now) { climb.drawBody($0, theme, width: width) }
    }
}

/// 화면의 한 자리에만 그리는 그림. `place`는 그림의 좌표이고, (0, 0)이 화면의 (x, y)에 놓인다.
private struct Cell: View {
    let place: CGRect
    let z, x, y: Double
    var isGray = false
    /// 바뀔 때마다 다시 그린다.
    let now: Date
    let draw: (Pen) -> Void

    var body: some View {
        let _ = now
        let left = (x + place.minX * z).rounded(.down), top = (y + place.minY * z).rounded(.down)
        let width = (place.width * z).rounded(.up) + 1, height = (place.height * z).rounded(.up) + 1
        Canvas { context, size in
            if isGray { context.addFilter(.grayscale(1)) }
            _ = now
            var pen = Pen(g: context)
            pen.g.scaleBy(x: size.width / width, y: size.width / width)
            pen.g.translateBy(x: x - left, y: y - top)
            pen.g.scaleBy(x: z, y: z)
            draw(pen)
        }
        .frame(width: u(width), height: u(height))
        .position(x: u(left + width / 2), y: u(top + height / 2))
    }
}

/// 올라가는 발판 한 칸. 한 번 그려 두고 자리만 옮긴다.
private struct Step: View, Equatable {
    static let size = CGSize(width: 340, height: 130)
    let theme: Theme
    let q: Double
    let n: Int
    let isFlipped, isGray: Bool

    var body: some View {
        Canvas { context, size in
            if isGray { context.addFilter(.grayscale(1)) }
            var pen = Pen(g: context)
            pen.g.scaleBy(x: size.width / Self.size.width, y: size.width / Self.size.width)
            pen.g.translateBy(x: Self.size.width / 2, y: Self.size.height / 2)
            // 숲의 잎은 놓인 쪽에 따라 뒤집힌다.
            let x = isFlipped ? 400.0 : 0
            pen.g.translateBy(x: -x, y: 0)
            theme.step(pen, x, 0, 88, 1, q, n)
        }
    }
}

private extension Pen {
    func far(_ draw: (Pen) -> Void) {
        var pen = self
        pen.g.scaleBy(x: TVScene.far, y: TVScene.far)
        pen.g.translateBy(x: 260, y: -100)
        pen.tiled(-260...540, draw)
    }

    /// 앞쪽. `left`는 352짜리 그림의 왼쪽 끝이 놓일 자리(1280 기준)다.
    func near(_ z: Double, _ left: Double, _ draw: (Pen, ClosedRange<Double>) -> Void) {
        var pen = self
        pen.g.translateBy(x: left, y: 0)
        pen.g.scaleBy(x: z, y: z)
        draw(pen, -left / z...(1280 - left) / z)
    }
}

/// 한 번만 그려 두는 그림 한 장.
private struct Sheet: Equatable {
    /// 먼 풍경, 물속, 대결의 땅, 올라가면 멀어지는 땅.
    enum Kind { case back, deep, land, ground }
    var kind: Kind
    var theme: Theme
    var q: Double
    /// 앞쪽 땅의 크기와 자리.
    var z, left, y: Double
    var isGray: Bool
}

/// 내용이 같으면 다시 그리지 않는다.
private struct Drawing: View, Equatable {
    let sheet: Sheet

    var body: some View {
        Canvas(opaque: sheet.kind == .back) { context, size in
            if sheet.isGray { context.addFilter(.grayscale(1)) }
            let theme = sheet.theme
            var pen = Pen(g: context, isStill: true)
            pen.g.scaleBy(x: size.width / 1280, y: size.width / 1280)
            switch sheet.kind {
            case .back: pen.far { theme.back($0, sheet.q, 1, 0) }
            case .deep:
                pen.g.scaleBy(x: TVScene.far, y: TVScene.far)
                pen.g.translateBy(x: 260, y: 0)
                pen.tiled(-260...540) { theme.deep($0) }
            case .land: pen.near(sheet.z, sheet.left) { pen, wide in pen.tiled(wide) { theme.arena($0, sheet.y / sheet.z + 4, 1) } }
            case .ground: pen.near(2.6, 385) { pen, wide in pen.tiled(wide) { theme.ground($0, 211) } }
            }
        }
    }
}

/// 먼 풍경이 바뀌면 옛 그림 위에 새 그림이 서서히 덮인다. 옛 그림은 다 덮일 때까지 그대로라 화면이 어두워지지 않는다.
private struct Sheets: View {
    private struct Page: Identifiable { let id: Int; let sheet: Sheet }

    let sheet: Sheet
    @State private var pages: [Page]
    @State private var ready = Date.distantPast

    init(sheet: Sheet) {
        self.sheet = sheet
        _pages = State(initialValue: [Page(id: 0, sheet: sheet)])
    }

    var body: some View {
        ZStack {
            ForEach(pages) { page in
                Drawing(sheet: page.sheet).equatable().transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
        .task(id: sheet) {
            guard let last = pages.last, last.sheet != sheet else { return }
            let isNear = last.sheet.theme == sheet.theme && last.sheet.isGray == sheet.isGray, time = isNear ? 0.8 : 0.3
            // 앞의 것이 다 덮인 뒤에 시작한다.
            let wait = ready.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            ready = Date().addingTimeInterval(time + 0.05)
            withAnimation(.linear(duration: time)) { pages = pages.suffix(1) + [Page(id: last.id + 1, sheet: sheet)] }
        }
    }
}

// MARK: 움직이는 작은 것

/// 풍경에서 움직이는 것 하나. 한 번 그려 두고 자리만 옮긴다. 모양이 바뀌는 것만 다시 그린다.
struct Sprite: Identifiable {
    var id: String
    var x, y: Double
    /// 가운데에서 가장자리까지의 크기.
    var w, h: Double
    var turn = 0.0
    var amount = 1.0
    /// 모양이 매번 바뀌는지.
    var isAlive = false
    var draw: (Pen) -> Void
}

private struct Sprites: View {
    let sprites: [Sprite]
    let z, left, top: Double
    let isGray: Bool
    let now: Date

    var body: some View {
        // 물고기의 꼬리처럼 작은 움직임은 1초에 20번이면 부드럽다.
        let beat = (now.timeIntervalSinceReferenceDate * 20).rounded(.down)
        ForEach(sprites) { sprite in
            let x = left + sprite.x * z, y = top + sprite.y * z, w = sprite.w * z, h = sprite.h * z
            if sprite.amount > 0.004, x + w > 0, x - w < 1280, y + h > 0, y - h < 720 {
                Stamp(id: sprite.id, z: z, w: w, h: h, isGray: isGray, now: sprite.isAlive ? beat : nil, draw: sprite.draw).equatable()
                    .modifier(Seat(x: x, y: y, w: w, h: h, turn: sprite.turn))
                    .opacity(min(1, sprite.amount))
            }
        }
    }
}

/// 그림을 화면의 점에 딱 맞춰 놓는다. 점 사이에 걸치거나 크기가 조금이라도 달라지면 그림을 다시 그리게 된다.
private struct Seat: ViewModifier {
    @EnvironmentObject private var tv: TV
    let x, y, w, h: Double
    var turn = 0.0

    func body(content: Content) -> some View {
        let dot = 1 / tv.scale, wide = (u(w) / dot).rounded(.up) * dot, tall = (u(h) / dot).rounded(.up) * dot
        // 돌리면 다시 그리게 되므로 조금씩 끊어서 돌린다.
        content.frame(width: wide * 2, height: tall * 2).rotationEffect(.radians((turn * 100).rounded() / 100))
            .position(x: (u(x) / dot).rounded() * dot, y: (u(y) / dot).rounded() * dot)
    }
}

private struct Stamp: View, Equatable {
    let id: String
    let z, w, h: Double
    let isGray: Bool
    let now: Double?
    let draw: (Pen) -> Void

    static func == (a: Stamp, b: Stamp) -> Bool { a.id == b.id && a.now == b.now && a.isGray == b.isGray && a.w == b.w && a.z == b.z }

    var body: some View {
        Canvas { context, size in
            if isGray { context.addFilter(.grayscale(1)) }
            var pen = Pen(g: context)
            pen.g.translateBy(x: size.width / 2, y: size.height / 2)
            pen.g.scaleBy(x: size.width / (w * 2) * z, y: size.width / (w * 2) * z)
            draw(pen)
        }
    }
}

/// 먼 풍경은 가로 -260부터 540, 세로 100부터 550까지 보인다.
extension Theme {
    /// 물결이 닿는 깊이.
    private static let shallow = 40.0

    /// 한 번만 그려 두는 물속. 수면이 0이고, 부르는 쪽이 수면 높이로 옮긴다.
    func deep(_ pen: Pen) {
        let box = CGRect(x: 0, y: Self.shallow, width: 352, height: 900)
        pen.fill(Path(box), Pen.fall([(0, Color(0x23a5ba)), (0.4, Color(0x10699a)), (1, Color(0x082c62))], Self.shallow, 560))
        // 빛은 물결 아래에서 서서히 나타난다.
        for i in 0..<5 {
            let x = 20 + Double(i) * 78 + 10 * sin(0.3 + Double(i))
            pen.fill(Pen.shape((x, Self.shallow)) {
                $0.addLines([CGPoint(x: x - 12, y: Self.shallow), CGPoint(x: x + 13, y: Self.shallow), CGPoint(x: x - 26, y: 430), CGPoint(x: x - 92, y: 430)])
                $0.closeSubpath()
            }, Pen.fall([(0, Color(0xe8ffff, 0)), (0.25, Color(0xe8ffff, 0.08)), (1, Color(0xe8ffff, 0.06))], Self.shallow, 430))
        }
    }

    func sprites(_ q: Double, _ t: Double, _ climb: Double, splash: Double = 0) -> [Sprite] {
        switch id {
        case "water": return waterSprites(q, t, splash)
        case "wood": return woodSprites(q, t, climb)
        case "city": return citySprites(t)
        case "fire": return fireSprites(t)
        default: return skySprites(q, t, climb)
        }
    }

    private func skySprites(_ q: Double, _ t: Double, _ climb: Double) -> [Sprite] {
        let color = cloudColor(q), tint = q < 0.45 ? 0 : q < 0.78 ? 1 : 2
        var all = (0..<11).map { i -> Sprite in
            let n = Double(i), w = 70 + Double(i % 3) * 34
            return Sprite(id: "cloud\(i % 3)\(tint)\(i)", x: loop(n * 211 + t * Double(3 + i % 3 * 2), 960) - 340, y: loop(n * 131 + climb * 21, 620) + 50,
                          w: w * 0.52, h: w * 0.4, amount: 0.3 * unit((1.02 - q) / 0.3)) { $0.cloud(0, 0, w, 1, color) }
        }
        all.append(Sprite(id: "balloon", x: 312 + 3 * sin(t * 0.5), y: 228 + 7 * sin(t * 0.8), w: 22, h: 38, amount: band(q, 0.08, 0.46, 0.08)) { $0.balloon(0, 0) })
        for (bx, y, o) in [(28.0, 206.0, 0.0), (52, 220, 1), (24, 232, 2)] {
            all.append(Sprite(id: "bird\(o)", x: bx + 8 * sin(t * 0.5 + o), y: y, w: 12, h: 10, amount: unit((0.3 - q) / 0.1) * 0.85, isAlive: true) { $0.bird(0, 0, 4 + 3 * sin(t * 7 + o)) })
        }
        return all
    }

    private func waterSprites(_ q: Double, _ t: Double, _ splash: Double) -> [Sprite] {
        let level = waterLevel(q), top = 40.0
        func wet(_ y: Double) -> Double { unit((y - level - 14) / 16) }
        // 수면 둘레의 띠. 아래쪽은 `deep`과 이어진다.
        var all = [Sprite(id: "surface", x: 140, y: level + (Self.shallow + 1 - top) / 2, w: 401, h: (Self.shallow + 1 + top) / 2, isAlive: true) { pen in
            var pen = pen
            pen.g.translateBy(x: -140, y: (top - Self.shallow - 1) / 2)
            // 사람은 화면에서 오른쪽에 있다.
            func line(_ o: Double) -> [CGPoint] { stride(from: -265.0, through: 545, by: 5).map { CGPoint(x: $0, y: ripple($0 - 90, o, t, splash)) } }
            func body(_ line: [CGPoint]) -> Path {
                var path = Path()
                path.addLines(line + [CGPoint(x: 545, y: Self.shallow + 1), CGPoint(x: -265, y: Self.shallow + 1)])
                path.closeSubpath()
                return path
            }
            let front = line(0)
            pen.fill(body(line(1)), Color(0x4fc3d2, 0.33))
            pen.fill(body(front), Color(0x23a5ba))
            var edge = Path()
            edge.addLines(front)
            pen.stroke(edge, 2.2, Color(0xe4ffff, 0.72))
        }]
        for (i, weed) in [(-24.0, 190.0, 0x2bb07f as UInt32), (-8, 250, 0x1d8f6e), (8, 250, 0x1d8f6e), (24, 190, 0x2bb07f), (330, 210, 0x2bb07f), (345, 270, 0x1d8f6e), (358, 270, 0x1d8f6e), (373, 210, 0x2bb07f)].enumerated() where weed.1 > 235 {
            all.append(Sprite(id: "weed\(i)", x: weed.0, y: 538, w: 24, h: 24, turn: 0.06 * sin(t * 1.1 + Double(i))) { $0.weed(0, 252, weed.1, Color(weed.2), Double(i), Double(i)) })
        }
        let school: [(Double, Double, Double, Bool, UInt32, UInt32)] = [
            (214, 22, 0.95, true, 0xffb347, 0xff7a45), (486, 17, 0.8, false, 0xff8fb0, 0xe2527e), (238, 13, 0.7, false, 0x8ff0d8, 0x2fb8a0),
            (520, 26, 1, true, 0xffe27a, 0xf2a93b), (455, 30, 0.55, true, 0xc9b8ff, 0x8a74e6), (330, 19, 0.75, true, 0x8ff0d8, 0x2fb8a0), (400, 15, 0.9, false, 0xffb347, 0xff7a45),
        ]
        for (i, f) in school.enumerated() {
            let go = loop(t * f.1 + Double(i) * 251, 860) - 290
            all.append(Sprite(id: "fish\(i)", x: f.3 ? go : 280 - go, y: f.0 + 5 * sin(t + Double(i)), w: 24, h: 16, amount: wet(f.0), isAlive: true) {
                $0.fish(0, 0, f.2, right: f.3, Color(f.4), Color(f.5), t)
            })
        }
        all.append(Sprite(id: "turtle", x: 590 - loop(t * 9, 900), y: 262 + 6 * sin(t * 0.8), w: 34, h: 26, amount: unit((q - 0.62) / 0.14) * wet(262), isAlive: true) { $0.turtle(0.5 * sin(t * 1.6)) })
        for i in 0..<24 {
            let n = Double(i), y = 580 - loop(t * Double(26 + i % 5 * 9) + n * 97, 560), r = 1.6 + Double(i % 4) * 1.5
            all.append(Sprite(id: "bubble\(i)", x: loop(n * 167, 800) - 260 + 5 * sin(t * 2 + n), y: y, w: 8, h: 8, amount: unit((y - level - 10) / 10)) {
                $0.stroke(Pen.ovalPath(0, 0, r, r), 1.2, .white.opacity(0.4))
                $0.oval(-r * 0.3, -r * 0.3, r * 0.24, r * 0.24, .white.opacity(0.56))
            })
        }
        return all
    }

    /// 물속 대결의 바닥에 난 풀.
    func weeds(_ t: Double, _ y: Double) -> [Sprite] {
        [(-40.0, 36.0), (-24, 54), (24, 54), (40, 36), (322, 60), (338, 40), (365, 40), (381, 60), (662, 60), (678, 36)].map { x, h in
            Sprite(id: "grass\(x)", x: x, y: y - 26, w: 16, h: 42, turn: 0.07 * sin(t + x)) { $0.moved(-x, 26 - y) { $0.grass(x, y, h, x) } }
        }
    }

    private func woodSprites(_ q: Double, _ t: Double, _ climb: Double) -> [Sprite] {
        var all: [Sprite] = []
        for (bx, by, color, o) in [(300.0, 232.0, 0xffd84d as UInt32, 0.0), (52, 330, 0xff9ac0, 2)] {
            all.append(Sprite(id: "butterfly\(o)", x: bx + 14 * sin(t * 0.6 + o), y: by + 9 * sin(t * 0.9 + o), w: 17, h: 12, amount: band(q, -0.2, 0.44, 0.1), isAlive: true) {
                $0.butterfly(0, 0, 2 + 5 * abs(sin(t * 8 + o)), Color(color))
            })
        }
        let colors: [Color] = [Color(0xffb84a), Color(0xf07c35), Color(0xffd97a)], fall = band(q, 0.36, 0.82, 0.1)
        if fall > 0 {
            for i in 0..<20 {
                let n = Double(i)
                all.append(Sprite(id: "leaf\(i)", x: loop(n * 171 + 22 * sin(t * 0.8 + n), 830) - 275, y: loop(n * 89 + t * Double(16 + i % 4 * 6) + climb * 24, 480) + 85,
                                  w: 7, h: 4, turn: t * 1.2 + n, amount: fall) { $0.oval(0, 0, 5.5, 2.7, colors[i % 3]) })
            }
        }
        let isAwake = loop(t, 5) > 0.16
        all.append(Sprite(id: "owl\(isAwake)", x: 306, y: 236, w: 50, h: 24, amount: unit((q - 0.7) / 0.1)) {
            $0.line([(46, 17), (-20, 14)], 6, Color(0x0a201e))
            $0.owl(0, 0, isAwake: isAwake)
        })
        let night = unit((q - 0.6) / 0.16)
        if night > 0 {
            for i in 0..<30 {
                let n = Double(i)
                all.append(Sprite(id: "firefly\(i)", x: loop(n * 183 + 26 * sin(t * 0.5 + n * 2), 820) - 270, y: loop(n * 127 + climb * 30 + 18 * sin(t * 0.7 + n), 480) + 85,
                                  w: 10, h: 10, amount: night * (0.25 + 0.75 * pow(sin(t * 1.8 + n * 1.3), 2))) {
                    $0.oval(0, 0, 9, 9, Color(0xe8ff8a, 0.22))
                    $0.oval(0, 0, 2.1, 2.1, Color(0xf6ffc4))
                })
            }
        }
        return all
    }

    private func citySprites(_ t: Double) -> [Sprite] {
        [(186.0, 34.0, true, 0xff6fd0 as UInt32), (470, 26, false, 0x4ff0ff), (226, 22, false, 0xffe07a), (206, 29, true, 0x4ff0ff), (164, 24, false, 0xff6fd0)].enumerated().map { i, c in
            let go = loop(t * c.1 + Double(i) * 270, 900) - 310
            return Sprite(id: "car\(i)", x: c.2 ? go : 280 - go, y: c.0 + 3 * sin(t + Double(i)), w: 48, h: 5) { $0.car(0, 0, Color(c.3), right: c.2) }
        }
    }

    private func fireSprites(_ t: Double) -> [Sprite] {
        (0..<6).map { i in
            Sprite(id: "smoke\(i)", x: loop(Double(i) * 160 + t * 5, 960) - 340, y: 230 - Double(i % 2) * 54, w: 68, h: 52, amount: 0.35) { $0.cloud(0, 0, 130, 1, Color(0x2a1420)) }
        } + (0..<40).map { i in
            let n = Double(i), k = loop(t * (0.1 + Double(i % 4) * 0.03) + n * 0.37, 1)
            return Sprite(id: "ember\(i)", x: loop(n * 171 + 24 * sin(t * 0.8 + n), 800) - 260, y: 560 - k * 480, w: 3, h: 3, amount: 1 - k) {
                $0.oval(0, 0, 2.2, 2.2, Color(i % 3 == 0 ? 0xffe066 : 0xff8a3a))
            }
        }
    }
}
