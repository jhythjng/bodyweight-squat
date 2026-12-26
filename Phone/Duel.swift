import SceneKit
import SwiftUI

/// 입체로 그리는 몬스터 대결. 운동의 변화는 메인 스레드에서 `set`으로 받아 쌓아 두고, 움직임은 그리는 스레드에서만 계산한다.
/// 그래서 앱이 다른 일로 잠깐 바빠도 화면은 끊기지 않는다.
final class Duel: NSObject {
    /// 장면이 화면의 어디에 놓이는지. 단위는 화면의 포인트다.
    struct Place: Equatable {
        /// 두 사람 가운데의 가로 자리와 발이 닿는 땅의 높이.
        var center, ground: Double
        /// 1미터의 크기.
        var meter: Double
    }

    private enum Event {
        case stage(Set)
        case hit(isSpecial: Bool, number: UIImage)
        case fall(next: Int?, title: UIImage)
        case phase(isFighting: Bool, isWeak: Bool)
        case win
        case place(CGSize, Place)
    }

    /// 만들어 둔 등장인물 한 벌.
    private final class Set {
        let arena: Arena, hero: HeroModel, foes: [FoeModel], current: Int, isLineup: Bool, back: UIImage
        init(arena: Arena, hero: HeroModel, foes: [FoeModel], current: Int, isLineup: Bool, back: UIImage) {
            self.arena = arena; self.hero = hero; self.foes = foes; self.current = current; self.isLineup = isLineup; self.back = back
        }
    }

    let scene = SCNScene()
    /// 칼이 상대에게 닿는 순간의 소리.
    var onBlow: (Sounds.Blow) -> Void = { _ in }
    /// 쉬지 않고 이어 한 개수.
    private(set) var combo = 0

    // 메인 스레드에서만 쓴다.
    private var plan: UUID?, shown = "", seen = 0, beaten = 0, lastHit = Date.distantPast, wasFighting = false, wasWeak = false, isOver = false
    private let maker = DispatchQueue(label: "duel", qos: .userInitiated)
    private var arenas: [String: Arena] = [:]

    // 두 스레드가 함께 쓴다.
    private let lock = NSLock()
    private var events: [Event] = []
    private var paused = false, still = false, owner: ObjectIdentifier?
    /// 장면을 보여 주고 있는 화면들. 메인 스레드에서만 쓴다.
    private var viewers: [Viewer] = []
    private struct Viewer { let id: ObjectIdentifier, isTV: Bool; var size = CGSize.zero, place: Place? }

    // 그리는 스레드에서만 쓴다.
    private let camera = SCNNode(), rig = SCNNode(), effects = SCNNode()
    private var cast: Set?
    private var last = 0.0, time = 0.0, freeze = 0.0
    private var size = CGSize.zero, place = Place(center: 0, ground: 0, meter: 100)
    private var isFighting = false, isWeak = false, isWon = false, current = 0
    private var strike: Strike?
    private var since = 0.0, pose = HeroModel.Pose.guardUp, spot = SIMD2<Double>(-1.4, 0), wasX = -1.4, joy = 0.0
    private var hurt = 0.0, squash = 0.0, squashSpeed = 0.0, push = 0.0, pushSpeed = 0.0
    private var death: Double?, waiting: Int?, drop: Double?, landed = false
    private var shake = 0.0, zoom = 0.0, zoomTo = 0.0
    private var floats: [Sign] = []
    private var orbs: [Orb] = []
    private var arcs: [Arc] = []
    private var turn = 0
    /// 용사가 보는 쪽과, 이긴 뒤 꽃가루를 뿌린 지 지난 시간.
    private var turned = 1.12, party = 0.0
    /// 쓰러질 상대에게 띄울 글자. 마지막 공격이 닿을 때 쓰러진다.
    private var doomed: UIImage?

    private struct Strike {
        var t = 0.0, isSpecial: Bool, style: Int, isLanded = false, number: UIImage
        var from: HeroModel.Pose, start: SIMD2<Double>
        var impact: Double { isSpecial ? 0.3 : 0.14 }
        var length: Double { isSpecial ? 1.15 : 0.74 }
    }
    private struct Sign { var node: SCNNode, t = 0.0, life: Double, from: SCNVector3, isTitle: Bool, size: Double }
    private struct Orb { var node: SCNNode, t: Double, from: SIMD3<Double>, bend: SIMD3<Double> }
    private struct Arc { var node: SCNNode, t = 0.0, life: Double, isRing: Bool, size: Double }

    override init() {
        super.init()
        let lens = SCNCamera()
        lens.zNear = 0.3
        lens.zFar = 140
        camera.camera = lens
        rig.addChildNode(camera)
        scene.rootNode.addChildNode(rig)
        scene.rootNode.addChildNode(effects)
        rig.position = SCNVector3(0, 1.7, 9)
        rig.eulerAngles.x = -0.045
    }

    // MARK: 메인 스레드

    func set(_ flow: WorkoutFlow, level: Int) {
        guard let stage = Game.stage(flow.plan) else { return }
        let count = flow.total, isNew = plan != flow.plan.id
        change { paused = flow.isPaused }
        if isNew {
            plan = flow.plan.id
            seen = count; beaten = flow.sets.count; combo = 0; wasFighting = false; wasWeak = false; isOver = false
            show(stage, level: level, isLineup: false, plan: flow.plan.id, from: beaten)
        }
        let isWeak = flow.isActive && { if case .reps(let goal) = flow.goal { return goal - flow.reps == 1 } else { return false } }()
        if count > seen { hit(count - seen) }
        seen = count
        if flow.sets.count > beaten {
            beaten = flow.sets.count
            let boss = stage.monsters.indices.contains(beaten - 1) && stage.monsters[beaten - 1].isBoss
            send(.fall(next: beaten < stage.monsters.count ? beaten : nil, title: Self.sign(boss ? "대장 처치!" : "처치!", gold: true)))
        }
        if flow.isComplete, !isOver {
            isOver = true
            send(.win)
        }
        if flow.isActive, lastHit.timeIntervalSinceNow < -7 { combo = 0 }
        if isNew || flow.isActive != wasFighting || isWeak != wasWeak {
            if flow.isActive, !wasFighting { lastHit = Date() }
            wasFighting = flow.isActive
            wasWeak = isWeak
            send(.phase(isFighting: flow.isActive, isWeak: isWeak))
        }
    }

    /// 운동을 시작하기 전에 미리 만들어 둔다. 고르는 화면에서는 상대를 모두 줄지어 세운다.
    func show(_ stage: Game.Stage, level: Int, isLineup: Bool, plan: UUID? = nil, from: Int = 0) {
        let key = "\(stage.id) \(level) \(plan?.uuidString ?? "") \(from)"
        guard key != shown else { return }
        shown = key
        let theme = Theme.of(stage.world.id), from = min(from, stage.monsters.count - 1)
        let shirt = Self.number(theme.shirt), sleeve = Self.number(theme.sleeve)
        maker.async { [weak self] in
            guard let self else { return }
            let arena = self.arenas[stage.world.id] ?? Arena(stage.world.id)
            self.arenas = [stage.world.id: arena]
            let set = Set(arena: arena, hero: HeroModel(level: level, shirt: shirt, sleeve: sleeve), foes: stage.monsters.map { FoeModel($0, world: stage.world.id) },
                          current: from, isLineup: isLineup, back: arena.backdrop(1))
            DispatchQueue.main.async { if self.shown == key { self.send(.stage(set)) } }
        }
    }

    func layout(_ view: AnyObject, _ size: CGSize, _ place: Place, isStill: Bool) {
        change { still = isStill }
        guard let i = viewers.firstIndex(where: { $0.id == ObjectIdentifier(view) }) else { return }
        viewers[i].size = size
        viewers[i].place = place
        if owner == viewers[i].id { send(.place(size, place)) }
    }

    /// 화면이 생기고 사라질 때마다 부른다. 티비가 있으면 언제나 티비가, 없으면 나중에 생긴 화면이 장면을 움직인다.
    /// 움직이던 화면이 사라지면 남은 화면이 제 자리와 크기로 바로 이어받는다.
    func enter(_ view: AnyObject, isTV: Bool) {
        leave(view)
        viewers.append(Viewer(id: ObjectIdentifier(view), isTV: isTV))
        choose()
    }

    func leave(_ view: AnyObject) {
        viewers.removeAll { $0.id == ObjectIdentifier(view) }
        choose()
    }

    private func choose() {
        let next = viewers.last(where: \.isTV) ?? viewers.last
        guard next?.id != owner else { return }
        change { owner = next?.id }
        if let next, let place = next.place { send(.place(next.size, place)) }
    }

    private func hit(_ count: Int) {
        combo += count
        lastHit = Date()
        let isSpecial = combo % 5 < count, power = isSpecial ? 2 : 1
        send(.hit(isSpecial: isSpecial, number: Self.sign("\((100 + min(combo, 30) * 10) * power)", gold: isSpecial)))
        let wait = isSpecial ? 0.3 : 0.14
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in self?.onBlow(isSpecial ? .special : .hit) }
    }

    private func change(_ body: () -> Void) { lock.lock(); body(); lock.unlock() }
    private func send(_ event: Event) { change { events.append(event) } }

    private static let finisher = sign("필살기!", gold: true)

    private static func number(_ color: Color) -> UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        func part(_ v: CGFloat) -> UInt32 { UInt32(max(0, min(1, v)) * 255) }
        return part(r) << 16 | part(g) << 8 | part(b)
    }

    /// 공중에 뜨는 글자 한 장. 테두리를 둘러 어떤 풍경에서도 보인다.
    private static func sign(_ text: String, gold: Bool) -> UIImage {
        var font = UIFont.systemFont(ofSize: 150, weight: .black)
        if let round = font.fontDescriptor.withDesign(.rounded) { font = UIFont(descriptor: round, size: 150) }
        let edge = NSAttributedString(string: text, attributes: [.font: font, .strokeColor: UIColor(red: 0.08, green: 0.05, blue: 0.16, alpha: 1), .strokeWidth: 16, .foregroundColor: UIColor.black])
        let face = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: gold ? hex(0xffdf4d) : .white])
        let box = edge.size(), full = CGSize(width: ceil(box.width) + 40, height: ceil(box.height) + 20), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: full, format: format).image { _ in
            edge.draw(at: CGPoint(x: 20, y: 16))
            edge.draw(at: CGPoint(x: 20, y: 10))
            face.draw(at: CGPoint(x: 20, y: 10))
        }
    }
}

// MARK: 그리는 스레드

extension Duel: SCNSceneRendererDelegate {
    func renderer(_ renderer: any SCNSceneRenderer, updateAtTime now: TimeInterval) {
        // 아이폰에서 티비로 옮겨 가는 동안에는 두 화면이 잠깐 함께 있다. 한 화면만 장면을 움직인다.
        lock.lock()
        guard owner == ObjectIdentifier(renderer) else { return lock.unlock() }
        let news = events, isPaused = paused, isStill = still
        events = []
        lock.unlock()
        let real = min(0.05, max(0, last == 0 ? 0 : now - last))
        last = now
        for event in news { take(event) }
        guard let cast else { return }
        var dt = isPaused ? 0 : real
        // 칼이 닿는 순간 아주 잠깐 멈춰 묵직하게 느껴지게 한다.
        if freeze > 0, !isStill { freeze -= dt; dt *= 0.08 }
        time += dt
        cast.arena.update(isStill ? 1 : time)
        if cast.isLineup { lineup(cast, isStill) } else {
            fight(cast, dt, isStill)
        }
        fly(dt)
        look(dt, isStill)
    }

    private func take(_ event: Event) {
        switch event {
        case .place(let size, let place):
            self.size = size
            self.place = place
            if let cast { scene.background.contents = cast.arena.backdrop(horizon) }
        case .stage(let set):
            if cast?.arena !== set.arena {
                cast?.arena.root.removeFromParentNode()
                scene.rootNode.addChildNode(set.arena.root)
                let mood = set.arena.mood
                scene.lightingEnvironment.contents = set.arena.surroundings
                scene.lightingEnvironment.intensity = mood.fill
                scene.fogColor = hex(mood.fog)
                scene.fogStartDistance = mood.haze.0
                scene.fogEndDistance = mood.haze.1
                scene.fogDensityExponent = 1.4
            }
            cast?.hero.root.removeFromParentNode()
            cast?.foes.forEach { $0.root.removeFromParentNode() }
            cast = set
            scene.background.contents = set.arena.backdrop(horizon)
            scene.rootNode.addChildNode(set.hero.root)
            for (i, foe) in set.foes.enumerated() {
                scene.rootNode.addChildNode(foe.root)
                foe.root.isHidden = !set.isLineup && i != set.current
            }
            current = set.current
            isWon = false
            turned = 1.12
            strike = nil; death = nil; waiting = nil; doomed = nil; drop = set.isLineup ? nil : 0; landed = false; hurt = 0; joy = 0
            spot = [-1.4, 0]; wasX = -1.4; pose = .guardUp
            if !set.isLineup { warm() }
        case .phase(let isFighting, let isWeak):
            if isFighting, !self.isFighting {
                since = 0
                // 쉬는 시간을 건너뛰면 다음 상대를 바로 부른다.
                if let next = waiting { enter(next) }
            }
            self.isFighting = isFighting
            self.isWeak = isWeak
        case .win: isWon = true
        case .hit(let isSpecial, let number):
            // 앞 공격이 끝나기 전에 또 오면 닿지 못한 것을 먼저 맞힌다.
            if let old = strike, !old.isLanded { land(old) }
            if let next = waiting { enter(next) }
            turn += 1
            strike = Strike(isSpecial: isSpecial, style: turn % 3, number: number, from: pose, start: spot)
            since = 0
        case .fall(let next, let title):
            waiting = next
            doomed = title
            if strike == nil { die() }
        }
    }

    private var horizon: CGFloat { size.height > 0 ? max(0.2, min(0.95, CGFloat((place.ground - place.meter * 1.32) / size.height))) : 0.6 }
    private var foe: FoeModel? { cast.flatMap { $0.foes.indices.contains(current) ? $0.foes[current] : nil } }
    /// 상대가 용사를 보면서도 얼굴이 보이는 각도.
    private static let gaze = -0.52
    private var foeX: Double { (foe?.size ?? 1) > 1 ? 1.5 : 1.3 }

    private func fight(_ cast: Set, _ dt: Double, _ isStill: Bool) {
        typealias Pose = HeroModel.Pose
        since += dt
        joy = max(0, joy - dt)
        var goal: Pose, isGrounded = true
        if var s = strike {
            s.t += dt
            let k = s.t, hit = s.impact, reach = foeX - (foe?.size ?? 1) * 0.62 - 0.72, isShort = isStill
            let (ready, end): (Pose, Pose) = s.isSpecial ? (.raise, .chop) : [(.raise, .chop), (.draw, .sweep), (.low, .uplift)][s.style]
            if k < hit {
                let u = k / hit
                goal = Pose.mix(s.from, ready, smooth(u * 1.5))
                goal = Pose.mix(goal, end, u > 0.72 ? smooth((u - 0.72) / 0.28) * 0.75 : 0)
                spot.x = s.start.x + (reach - s.start.x) * smooth(u)
                spot.y = max(s.start.y * (1 - u), sin(u * .pi) * (isShort ? 0 : s.isSpecial ? 1.35 : s.style == 0 ? 0.55 : 0.16))
                if s.isSpecial, !isShort { goal.flip = 2 * .pi * smooth(u) }
                isGrounded = spot.y < 0.02
            } else {
                if !s.isLanded { s.isLanded = true; land(s) }
                let after = (k - hit) / (s.length - hit), hold = s.isSpecial ? 0.42 : 0.3, back = smooth((after - hold) / (1 - hold))
                goal = Pose.mix(end, .guardUp, smooth((after - hold * 0.8) / 0.6))
                if s.style == 1, !s.isSpecial, !isShort { goal.twist += 0.5 * (1 - smooth(after * 3)) }
                spot.x = reach + (-1.4 - reach) * back
                spot.y = isShort ? 0 : sin(back * .pi) * 0.3
                isGrounded = spot.y < 0.02
            }
            strike = k >= s.length ? nil : s
        } else if isFighting {
            // 다음 공격을 위해 천천히 힘을 모은다. 세는 것이 늦어 보이지 않게 스스로 앉았다 일어나지는 않는다.
            let charge = isStill ? 0.2 : smooth((since - 0.35) / 1.3) * 0.62
            goal = Pose.mix(.guardUp, .coil, charge)
            goal.hip += 0.012 * sin(time * 5)
            goal.bend += 0.02 * sin(time * 2.6)
            goal.lean = 0.02 * sin(time * 1.9)
            spot = [spot.x + (-1.4 - spot.x) * min(1, dt * 8), max(0, spot.y - dt * 3)]
        } else if joy > 0 || isWon {
            // 다 이기면 끝난 화면에서도 계속 기뻐한다.
            let beat = isWon ? time : joy, hop = isStill ? 0 : abs(sin(beat * 5.4)) * (isWon ? 0.14 : 0.22)
            goal = .cheer
            goal.lean = 0.08 * sin(beat * 5.4)
            spot = [spot.x + ((isWon ? 0.55 : -1.4) - spot.x) * min(1, dt * (isWon ? 2.2 : 8)), hop]
            if isWon, !isStill, death ?? 9 > 1.6 {
                party += dt
                if party > 1.5 { party = 0; confetti(SCNVector3(0.55 + 0.9 * sin(time * 2.3), 2.1, -0.3)) }
            }
            isGrounded = hop < 0.02
        } else {
            goal = .rest
            let breath = sin(time * 1.7)
            goal.bend += 0.05 * breath
            goal.nod += 0.05 * breath
            spot = [spot.x + (-1.4 - spot.x) * min(1, dt * 6), max(0, spot.y - dt * 3)]
        }
        // 공격은 바로, 다른 자세는 부드럽게 따라간다.
        pose = strike != nil ? goal : Pose.mix(pose, goal, 1 - exp(-dt * 11))
        cast.hero.apply(pose, isGrounded: isGrounded)
        cast.hero.root.position = SCNVector3(spot.x, spot.y, 0.1)
        turned += ((isWon && strike == nil ? 0.35 : 1.12) - turned) * min(1, dt * 4)
        cast.hero.root.eulerAngles.y = Float(turned)
        let rush = dt > 0 ? (spot.x - wasX) / dt : 0
        wasX = spot.x
        cast.hero.flutter(isStill ? 0 : time, rush: rush)

        // 상대
        hurt = max(0, hurt - dt * 2.7)
        squashSpeed += (-190 * squash - 13 * squashSpeed) * dt
        squash = max(-0.32, min(0.42, squash + squashSpeed * dt))
        pushSpeed += (-60 * push - 11 * pushSpeed) * dt
        push += pushSpeed * dt
        guard let foe else { return }
        if var d = death {
            d += dt
            death = d
            let k = min(1, d / 0.5), s = foe.size * (k < 0.24 ? 1 + 0.9 * k : 1.216 * (1 - smooth((k - 0.24) / 0.76)))
            foe.root.scale = SCNVector3(max(0.001, s), max(0.001, s), max(0.001, s))
            foe.root.position = SCNVector3(foeX + k * 0.9, sin(k * .pi * 0.7) * 1.3, 0)
            foe.root.eulerAngles = SCNVector3(0, Self.gaze + k * 3, -k * 2.2)
            foe.update(time, hurt: 1, squash: 0, weak: false)
            if k >= 1 { foe.root.isHidden = true }
            if d > 1.7, let next = waiting { enter(next) }
        } else if var d = drop {
            // 위에서 떨어져 쿵 내려앉는다.
            d += dt
            let h = isStill ? 0 : max(0, 5.2 - 0.5 * 26 * d * d)
            foe.root.position = SCNVector3(foeX, h, 0)
            foe.root.eulerAngles = SCNVector3(0, Self.gaze, 0)
            if h == 0, !landed {
                landed = true
                squashSpeed = 5.2
                shake = max(shake, foe.size > 1 ? 0.5 : 0.22)
                dust(foeX, foe.size)
                DispatchQueue.main.async { [weak self] in self?.onBlow(.arrive) }
            }
            drop = landed ? nil : d
            foe.update(time, hurt: 0, squash: h > 0 ? -0.16 : squash, weak: false)
        } else {
            foe.root.position = SCNVector3(foeX + push, 0, 0)
            foe.root.eulerAngles = SCNVector3(0, Self.gaze + push * 0.5, -push * 0.35)
            foe.update(isStill ? 1 : time, hurt: hurt, squash: squash, weak: isWeak)
        }
    }

    /// 칼이 닿았다.
    private func land(_ s: Strike) {
        guard let foe, death == nil else { return }
        let power = s.isSpecial ? 2.0 : 1
        hurt = 1
        squashSpeed += 4.4 + 2.4 * power
        pushSpeed += 2.6 * power
        shake = max(shake, 0.16 * power * power)
        freeze = s.isSpecial ? 0.11 : 0.05
        zoom += s.isSpecial ? 0.07 : 0.018
        let x = foeX - 0.3 * foe.size, y = 0.85 * foe.size
        spark(SCNVector3(x, y, 0.55), power)
        slash(s, x, y)
        if s.isSpecial {
            ring(foeX, foe.size)
            dust(foeX - 0.5, 1.3)
            float(Self.finisher, SCNVector3(0.1, 2.35, 0.8), 0.5, 1.1, isTitle: true)
        }
        float(s.number, SCNVector3(foeX + 0.12 - Double(turn % 3) * 0.16, (foe.size > 1 ? 1.75 : 1.62) * foe.size * 0.96, 0.7), s.isSpecial ? 0.62 : 0.44, 1, isTitle: false)
        if doomed != nil { die() }
    }

    private func die() {
        guard let title = doomed else { return }
        doomed = nil
        death = 0
        joy = 1.9
        confetti(SCNVector3(foeX + 0.3, 1.1, 0.2))
        float(title, SCNVector3(0.25, 2.35, 0.8), 0.62, 1.7, isTitle: true)
        for i in 0..<12 {
            let a = Double(i) * 2.4, n = Clay.node(SCNPlane(width: 0.26, height: 0.26), Clay.light(hex(i % 3 == 0 ? 0x8ff0ff : 0xffe066), Clay.spot))
            n.constraints = [SCNBillboardConstraint()]
            n.isHidden = true
            effects.addChildNode(n)
            orbs.append(Orb(node: n, t: -0.25 - Double(i) * 0.045, from: [foeX + 0.3, 1, 0.3], bend: [cos(a) * 1.1 + 0.4, 0.9 + sin(a) * 0.9, 0.8]))
        }
        DispatchQueue.main.async { [weak self] in self?.onBlow(.fall) }
    }

    private func enter(_ next: Int) {
        if doomed != nil { doomed = nil }
        waiting = nil
        death = nil
        foe?.root.isHidden = true
        current = next
        hurt = 0; squash = 0; squashSpeed = 0; push = 0; pushSpeed = 0
        guard let foe else { return }
        foe.root.scale = SCNVector3(foe.size, foe.size, foe.size)
        foe.root.position = SCNVector3(foeX, 5.2, 0)
        foe.root.isHidden = false
        drop = 0
        landed = false
        zoomTo = foe.size > 1 ? -0.07 : 0
    }

    private func lineup(_ cast: Set, _ isStill: Bool) {
        let t = isStill ? 1 : time, count = cast.foes.count
        pose = .guardUp
        pose.bend += 0.03 * sin(t * 2)
        pose.hip += 0.01 * sin(t * 4)
        cast.hero.apply(pose)
        cast.hero.root.position = SCNVector3(-1.75, 0, 0.3)
        cast.hero.root.eulerAngles.y = 0.85
        cast.hero.flutter(t, rush: 0)
        let step = count > 3 ? 1.12 : count > 2 ? 1.42 : 1.75
        for (i, foe) in cast.foes.enumerated() {
            let k = count > 3 ? 0.68 : count > 2 ? 0.82 : 0.95, s = foe.size * k
            foe.root.isHidden = false
            foe.root.scale = SCNVector3(s, s, s)
            foe.root.position = SCNVector3(-0.42 + Double(i) * step, 0, -0.3 * Double(i % 2) * (count > 2 ? 1 : 0))
            foe.root.eulerAngles = SCNVector3(0, -0.55, 0)
            foe.update(t + Double(i) * 1.3, hurt: 0, squash: 0, weak: false)
        }
    }

    // MARK: 효과

    private func burst(_ image: UIImage, _ color: UIColor, count: CGFloat, life: CGFloat, size: CGFloat, speed: CGFloat, spread: CGFloat, fall: CGFloat, add: Bool, spin: CGFloat = 0, vary: SCNVector4 = SCNVector4Zero, at: SCNVector3, toward: SCNVector3 = SCNVector3(0, 1, 0), stretch: CGFloat = 0) {
        let p = SCNParticleSystem()
        p.loops = false
        // 짧게 내뿜으면 1초에 나오는 수가 한꺼번에 나온다.
        p.emissionDuration = 0.04
        p.birthRate = count
        p.particleLifeSpan = life
        p.particleLifeSpanVariation = life * 0.45
        p.particleImage = image
        p.particleColor = color
        p.particleColorVariation = vary
        p.particleSize = size
        p.particleSizeVariation = size * 0.6
        p.particleVelocity = speed
        p.particleVelocityVariation = speed * 0.7
        p.emittingDirection = toward
        p.spreadingAngle = spread
        p.acceleration = SCNVector3(0, -Double(fall), 0)
        p.particleAngularVelocity = spin
        p.particleAngularVelocityVariation = spin
        p.particleAngleVariation = 180
        p.stretchFactor = stretch
        p.blendMode = add ? .additive : .alpha
        p.isLightingEnabled = false
        let fade = CAKeyframeAnimation()
        fade.values = [1, 1, 0]
        fade.keyTimes = [0, 0.5, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        scene.addParticleSystem(p, transform: SCNMatrix4MakeTranslation(at.x, at.y, at.z))
    }

    /// 모든 효과를 땅속에서 한 번씩 미리 그려, 첫 공격 때 준비하느라 멈칫하지 않게 한다.
    private func warm() {
        let at = SCNVector3(0, -1.2, -2)
        spark(at, 1)
        confetti(at)
        burst(Clay.spot, .white, count: 2, life: 0.3, size: 0.1, speed: 0, spread: 0, fall: 0, add: false, at: at)
        slash(Strike(isSpecial: false, style: 0, number: UIImage(), from: pose, start: spot), 0, -1.4)
        ring(0, 0.4)
        arcs[arcs.count - 1].node.position = at
    }

    private func spark(_ at: SCNVector3, _ power: Double) {
        burst(Clay.spot, hex(0xffe9a0), count: 26 * power, life: 0.38, size: 0.05, speed: 4.6, spread: 180, fall: 7, add: true, at: at, stretch: 0.035)
        burst(Clay.star, hex(power > 1 ? 0xffe066 : 0xffffff), count: 7 * power, life: 0.6, size: 0.12, speed: 2.8, spread: 110, fall: 6, add: false, spin: 340, vary: SCNVector4(0.08, 0.3, 0, 0), at: at)
        // 닿은 자리에서 한 번 번지는 빛.
        let n = Clay.node(SCNPlane(width: 1.3, height: 1.3), Clay.light(hex(0xffe08a, 0.8), Clay.spot), at)
        n.constraints = [SCNBillboardConstraint()]
        effects.addChildNode(n)
        arcs.append(Arc(node: n, life: 0.16, isRing: true, size: 0.6 * power.squareRoot()))
    }

    private func slash(_ s: Strike, _ x: Double, _ y: Double) {
        // 초승달 모양으로 지나간 칼자국.
        let path = UIBezierPath()
        path.addArc(withCenter: .zero, radius: 1, startAngle: -1.25, endAngle: 1.25, clockwise: true)
        path.addArc(withCenter: CGPoint(x: -0.3, y: 0), radius: 1.13, startAngle: 1.0, endAngle: -1.0, clockwise: false)
        path.close()
        path.flatness = 0.01
        let level = cast?.hero.isFiery == true
        let n = Clay.node(SCNShape(path: path, extrusionDepth: 0), Clay.light(hex(level ? 0xff9a3c : s.isSpecial ? 0xffe066 : 0xd8f4ff)), SCNVector3(x - 0.42, y + 0.12, 0.75))
        n.eulerAngles = SCNVector3(0, -0.2, s.isSpecial || s.style == 0 ? -0.55 : s.style == 1 ? -1.45 : 0.7)
        if s.style == 1, !s.isSpecial { n.eulerAngles.x = -1.0 }
        effects.addChildNode(n)
        arcs.append(Arc(node: n, life: s.isSpecial ? 0.3 : 0.2, isRing: false, size: s.isSpecial ? 1.35 : 0.92))
    }

    private func ring(_ x: Double, _ size: Double) {
        let n = Clay.node(SCNTorus(ringRadius: 0.6, pipeRadius: 0.05), Clay.light(hex(0xffd86a)), SCNVector3(x, 0.06, 0))
        n.scale.y = 0.3
        effects.addChildNode(n)
        arcs.append(Arc(node: n, life: 0.5, isRing: true, size: 3.4 * size))
    }

    private func dust(_ x: Double, _ size: Double) {
        burst(Clay.spot, UIColor(white: 1, alpha: 0.55), count: 22 * size, life: 0.75, size: 0.24 * size, speed: 1.9 * size, spread: 84, fall: -0.4, add: false, at: SCNVector3(x, 0.08, 0.3))
    }

    private func confetti(_ at: SCNVector3) {
        for color in [0xffe066, 0xff6f7d, 0x7ef0ff, 0x9be86a] as [UInt32] {
            burst(Clay.star, hex(color), count: 14, life: 1.3, size: 0.13, speed: 4.4, spread: 150, fall: 7.5, add: false, spin: 420, at: at)
        }
        burst(Clay.spot, hex(0xfff2c0), count: 40, life: 0.6, size: 0.07, speed: 6, spread: 180, fall: 4, add: true, at: at, stretch: 0.03)
    }

    private func float(_ image: UIImage, _ at: SCNVector3, _ height: Double, _ life: Double, isTitle: Bool) {
        if isTitle { for f in floats where f.isTitle { f.node.removeFromParentNode() }; floats.removeAll(where: \.isTitle) }
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = image
        m.blendMode = .alpha
        m.readsFromDepthBuffer = false
        m.writesToDepthBuffer = false
        let n = Clay.node(SCNPlane(width: height * image.size.width / image.size.height, height: height), m, at)
        n.renderingOrder = 50
        n.castsShadow = false
        n.scale = SCNVector3(0.01, 0.01, 0.01)
        effects.addChildNode(n)
        floats.append(Sign(node: n, life: life, from: at, isTitle: isTitle, size: 1))
    }

    private func fly(_ dt: Double) {
        floats = floats.compactMap { old -> Sign? in
            var f = old
            f.t += dt
            guard f.t < f.life else { f.node.removeFromParentNode(); return nil }
            // 톡 튀어 커졌다가 제 크기로.
            let u = f.t / 0.2, pop = u < 1 ? 1 + 0.45 * sin(u * .pi) * (1 - u * 0.4) - pow(1 - u, 3) : 1
            f.node.scale = SCNVector3(max(0.01, pop), max(0.01, pop), 1)
            f.node.position.y = f.from.y + (f.isTitle ? 0 : 0.5 * Float(1 - pow(1 - f.t / f.life, 2)))
            f.node.opacity = CGFloat(min(1, (f.life - f.t) * 4))
            return f
        }
        arcs = arcs.compactMap { old -> Arc? in
            var a = old
            a.t += dt
            guard a.t < a.life else { a.node.removeFromParentNode(); return nil }
            let k = a.t / a.life
            if a.isRing { let s = a.size * (0.35 + 0.65 * (1 - pow(1 - k, 3))); a.node.scale = SCNVector3(s, Double(a.node.scale.y), s); if a.node.geometry is SCNPlane { a.node.scale = SCNVector3(s, s, s) } } else {
                let s = a.size * (0.82 + 0.3 * smooth(k * 2))
                a.node.scale = SCNVector3(s * (1 - 0.35 * k), s, s)
            }
            a.node.opacity = CGFloat(1 - k * k)
            return a
        }
        let to = SIMD3<Double>(spot.x, 1.05 + spot.y, 0.35)
        orbs = orbs.compactMap { old -> Orb? in
            var o = old
            o.t += dt / 0.75
            guard o.t < 1 else { o.node.removeFromParentNode(); return nil }
            guard o.t > 0 else { return o }
            let u = o.t * o.t, p = o.from + (to - o.from) * u + o.bend * sin(o.t * .pi) * 0.9
            o.node.isHidden = false
            o.node.position = SCNVector3(p.x, p.y, p.z)
            return o
        }
    }

    // MARK: 카메라

    private func look(_ dt: Double, _ isStill: Bool) {
        guard size.width > 0, let lens = camera.camera else { return }
        shake = max(0, shake * exp(-dt * 7.5) - dt * 0.01)
        if isFighting || waiting != nil { zoomTo *= exp(-dt * 0.8) }
        zoom += (zoomTo - zoom) * (1 - exp(-dt * 5))
        let sway = isStill ? 0 : 1.0, s = isStill ? 0 : shake * 0.16
        camera.position = SCNVector3(0.09 * sin(time * 0.31) * sway + s * sin(time * 61), 0.05 * sin(time * 0.43) * sway + s * cos(time * 53), 0)
        // 싸우는 자리가 정해 둔 화면 자리에 오도록 렌즈를 옮긴다. 화면의 크기와 모양이 달라도 사람의 크기는 같다.
        let far = 9.0, tall = Double(size.height) / (2 * place.meter * (1 + zoom) * far), wide = tall * Double(size.width / size.height)
        let near = lens.zNear, end = lens.zFar, pitch = 0.045
        // 땅 위의 (0, 0, 0)이 옮기지 않았을 때 놓이는 높이.
        let y = -1.7 * cos(pitch) + 9 * sin(pitch), z = 1.7 * sin(pitch) + 9 * cos(pitch), base = y / (z * tall)
        let sx = 2 * place.center / Double(size.width) - 1, sy = 1 - 2 * place.ground / Double(size.height) - base
        var m = SCNMatrix4Identity
        m.m11 = Float(1 / wide); m.m22 = Float(1 / tall)
        m.m31 = Float(-sx); m.m32 = Float(-sy)
        m.m33 = Float(-(end + near) / (end - near)); m.m34 = -1
        m.m43 = Float(-2 * end * near / (end - near)); m.m44 = 0
        lens.projectionTransform = m
    }
}

/// 대결 장면을 띄우는 화면.
struct DuelView: UIViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let duel: Duel
    let place: Duel.Place
    var isTV = false

    /// 그리기 버거우면 조금씩 덜 선명하게 그린다. 바꿔도 앞 그림이 남아 있어 깜박이지 않는다.
    final class Screen: SCNView {
        var steps: [CGFloat] = [1] { didSet { step = min(steps.count - 1, max(0, UserDefaults.standard.integer(forKey: key) - 1)) } }
        /// 지난번에 매끄러웠던 단계보다 한 단계 선명하게 시작한다.
        private var key: String { steps.count > 3 ? "duelTV" : "duelPhone" }
        private var step = 0, count = 0, since = 0.0, slow = 0
        fileprivate var place: Duel.Place?, laid = CGSize.zero
        var name = ""

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let screen = window?.windowScene?.screen else { return isPlaying = false }
            sharpen(screen)
            isPlaying = true
        }

        private func sharpen(_ screen: UIScreen) { contentScaleFactor = max(0.5, screen.scale * steps[step]) }

        /// 그리는 스레드에서 한 장마다 부른다.
        func count(_ now: Double) {
            if since == 0 || now - since > 6 { since = now; count = 0; return }
            count += 1
            guard now - since > 2 else { return }
            let rate = Double(count) / (now - since)
            since = now
            count = 0
            slow = rate < 54 ? slow + 1 : 0
            let isSlow = slow > 1
            if isSlow { slow = 0 }
            DispatchQueue.main.async { [weak self] in
                guard let self, let screen = self.window?.windowScene?.screen else { return }
                if screen != UIScreen.main { TV.note("\(self.name) \(self.steps[self.step]) \(Int(rate.rounded()))") }
                if isSlow, self.step < self.steps.count - 1 {
                    self.step += 1
                    UserDefaults.standard.set(self.step, forKey: self.key)
                    self.sharpen(screen)
                }
            }
        }
    }

    final class Helper: NSObject, SCNSceneRendererDelegate {
        let duel: Duel
        weak var view: Screen?
        init(_ duel: Duel) { self.duel = duel }
        func renderer(_ renderer: any SCNSceneRenderer, updateAtTime time: TimeInterval) { duel.renderer(renderer, updateAtTime: time) }
        func renderer(_ renderer: any SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) { view?.count(CACurrentMediaTime()) }
    }

    func makeCoordinator() -> Helper { Helper(duel) }

    func makeUIView(context: Context) -> Screen {
        let view = Screen(frame: .zero, options: nil)
        view.name = "duel"
        view.steps = isTV ? [1, 0.85, 0.7, 0.6, 0.5] : [1, 0.8, 0.67]
        view.scene = duel.scene
        view.delegate = context.coordinator
        context.coordinator.view = view
        duel.enter(view, isTV: isTV)
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = .black
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        return view
    }

    func updateUIView(_ view: Screen, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Screen, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions()
        if size.width > 10, view(uiView, size) { duel.layout(uiView, size, place, isStill: isStill) }
        return size
    }

    private func view(_ screen: Screen, _ size: CGSize) -> Bool {
        guard screen.laid != size || screen.place != place else { return false }
        screen.laid = size
        screen.place = place
        return true
    }

    static func dismantleUIView(_ view: Screen, coordinator: Helper) {
        coordinator.duel.leave(view)
        view.isPlaying = false
        view.scene = nil
    }
}

// MARK: 그림 한 장

/// 로비와 고르는 화면에 놓는 대결의 한 장면. 뒤에서 한 번만 그려 두고 다시 쓴다. `level`이 있으면 용사도 마주 선다.
struct DuelPicture: View {
    @Environment(\.displayScale) private var scale
    let stage: Game.Stage
    var level: Int?
    @State private var shown: UIImage?

    private static let maker = DispatchQueue(label: "duel picture", qos: .userInitiated)
    private static let made = NSCache<NSString, UIImage>()

    var body: some View {
        GeometryReader { area in
            let size = CGSize(width: area.size.width.rounded(), height: area.size.height.rounded()), key = "\(stage.world.id) \(level ?? 0) \(size)" as NSString
            ZStack {
                Theme.of(stage.world.id).base
                if let image = Self.made.object(forKey: key) ?? shown { Image(uiImage: image).resizable().scaledToFill() }
            }
            .frame(width: area.size.width, height: area.size.height)
            .clipped()
            .task(id: key) {
                guard size.width > 10, size.height > 10, Self.made.object(forKey: key) == nil else { return }
                let stage = stage, level = level, scale = min(scale, 3)
                let image = await withCheckedContinuation { done in
                    Self.maker.async {
                        let image = Self.made.object(forKey: key) ?? Duel.picture(stage, level: level, size: size, scale: scale)
                        Self.made.setObject(image, forKey: key)
                        done.resume(returning: image)
                    }
                }
                if !Task.isCancelled { withAnimation(.easeOut(duration: 0.25)) { shown = image } }
            }
        }
        .accessibilityHidden(true)
    }
}

extension Duel {
    fileprivate static func picture(_ stage: Game.Stage, level: Int?, size: CGSize, scale: CGFloat) -> UIImage {
        let duel = Duel(), theme = Theme.of(stage.world.id), arena = Arena(stage.world.id), foe = FoeModel(stage.monsters[0], world: stage.world.id)
        let set = Set(arena: arena, hero: HeroModel(level: level ?? 1, shirt: number(theme.shirt), sleeve: number(theme.sleeve)), foes: [foe], current: 0, isLineup: false, back: arena.backdrop(1))
        // 혼자 있을 때는 칸이 좁으므로 상대가 칸을 채우게 한다.
        let meter = level == nil ? size.width / 1.75 : size.width / 4.4
        duel.take(.place(size, Place(center: size.width / 2 - (level == nil ? 1.3 * meter : 6), ground: size.height * (level == nil ? 0.79 : 0.86), meter: meter)))
        duel.take(.stage(set))
        duel.drop = nil
        duel.isFighting = true
        duel.time = 1
        set.hero.root.isHidden = level == nil
        arena.update(1)
        duel.fight(set, 0, true)
        duel.look(0, true)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = duel.scene
        return renderer.snapshot(atTime: 1, with: CGSize(width: size.width * scale, height: size.height * scale), antialiasingMode: .multisampling4X)
    }
}
