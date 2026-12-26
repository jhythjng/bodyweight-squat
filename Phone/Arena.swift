import SceneKit
import UIKit

/// 대결이 벌어지는 세계. 멈춰 있는 것은 재질마다 한 덩어리로 합쳐 두어 그리는 부담을 줄인다.
final class Arena {
    let root = SCNNode()
    let sun = SCNNode()
    private let id: String
    private var movers: [(SCNNode, (SCNNode, Double) -> Void)] = []
    private var seed: UInt64 = 7

    struct Mood {
        var sky: [(CGFloat, UInt32)]
        var fog: UInt32
        /// 해의 색과 밝기, 둘레의 밝기.
        var sun: UInt32, power: CGFloat, fill: CGFloat
        var haze: (CGFloat, CGFloat) = (16, 62)
        /// 둘레를 비추는 위, 옆, 아래의 색.
        var around: [UInt32]
    }

    let mood: Mood

    init(_ id: String) {
        self.id = id
        mood = Self.moods[id] ?? Self.moods["sky"]!
        light()
        switch id {
        case "wood": wood()
        case "water": water()
        case "city": city()
        case "fire": fire()
        default: sky()
        }
    }

    func update(_ t: Double) { for (n, move) in movers { move(n, t) } }

    private static let moods: [String: Mood] = [
        "wood": Mood(sky: [(0, 0x0f5a4b), (0.4, 0x3f9a68), (0.72, 0xc7e89a), (1, 0xd9f0ac)], fog: 0x9fd08a, sun: 0xfff0c4, power: 1250, fill: 1.15, haze: (13, 48), around: [0xbfe8d0, 0x9cd08c, 0x3c6b34]),
        "water": Mood(sky: [(0, 0x46d0dc), (0.35, 0x1c93b8), (0.75, 0x0f5a8c), (1, 0x0c4674)], fog: 0x1a7ea6, sun: 0xd6fbff, power: 1150, fill: 1.2, haze: (10, 40), around: [0xa8f4ff, 0x3aa8c8, 0x6a7a66]),
        "sky": Mood(sky: [(0, 0x1b60c2), (0.5, 0x4fa3ea), (0.85, 0xb8e2fb), (1, 0xe2f4ff)], fog: 0xb4defa, sun: 0xfff6df, power: 1150, fill: 1.0, haze: (22, 90), around: [0x9fd0ff, 0xcfe8ff, 0x7fae72]),
        "city": Mood(sky: [(0, 0x120a38), (0.42, 0x4a1f86), (0.72, 0xc0408f), (0.86, 0xff8a78), (1, 0xffa07c)], fog: 0x7a2f8c, sun: 0xffb0dc, power: 900, fill: 1.25, haze: (16, 70), around: [0x7a68ff, 0xff6fc8, 0x2a1c60]),
        "fire": Mood(sky: [(0, 0x1a0a16), (0.45, 0x5c1c26), (0.78, 0xd0502c), (1, 0xff8a3c)], fog: 0x8c3426, sun: 0xffc79a, power: 1050, fill: 1.1, haze: (13, 55), around: [0x8a4a5a, 0xff8a4a, 0xff5a1f]),
    ]

    private func light() {
        let l = SCNLight()
        l.type = .directional
        l.color = hex(mood.sun)
        l.intensity = mood.power
        l.castsShadow = true
        l.shadowMode = .forward
        l.shadowMapSize = CGSize(width: 2048, height: 2048)
        l.shadowSampleCount = 8
        l.shadowRadius = 5
        l.shadowColor = UIColor(white: 0, alpha: 0.5)
        l.automaticallyAdjustsShadowProjection = false
        l.orthographicScale = 5.2
        l.zNear = 1
        l.zFar = 30
        l.shadowBias = 4
        l.categoryBitMask = 1
        sun.light = l
        sun.position = SCNVector3(-5, 9, 7)
        sun.look(at: SCNVector3(0.4, 0.8, 0))
        root.addChildNode(sun)
        // 뒤에서 비춰 윤곽을 살린다.
        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = mood.power * 0.75
        rim.light?.color = hex(mood.around[1])
        rim.position = SCNVector3(4, 4, -8)
        rim.look(at: SCNVector3(0, 1, 0))
        root.addChildNode(rim)
    }

    /// 화면 뒤에 까는 하늘. `horizon`은 땅과 만나는 높이(위에서부터 0…1)다.
    func backdrop(_ horizon: CGFloat) -> UIImage {
        Self.gradient(mood.sky.map { ($0.0 * horizon, $0.1) } + [(1, mood.fog)])
    }

    var surroundings: UIImage { Self.gradient([(0, mood.around[0]), (0.45, mood.around[1]), (0.55, mood.around[1]), (1, mood.around[2])], wide: 2) }

    private static func gradient(_ stops: [(CGFloat, UInt32)], wide: CGFloat = 0) -> UIImage {
        let size = CGSize(width: wide > 0 ? 512 : 16, height: wide > 0 ? 256 : 1024), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { c in
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops.map { hex($0.1).cgColor } as CFArray, locations: stops.map { $0.0 })!
            c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [.drawsAfterEndLocation])
        }
    }

    // MARK: 도구

    private func random(_ a: Double, _ b: Double) -> Double {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return a + (b - a) * Double(seed >> 40) / Double(1 << 24)
    }

    /// 움직이지 않는 것들을 합친다.
    private func settle(_ n: SCNNode, shadow: Bool = false) {
        let one = n.flattenedClone()
        one.castsShadow = shadow
        root.addChildNode(one)
    }

    private func floor(_ image: UIImage?, _ color: UInt32, repeats: Float = 1, rough: CGFloat = 0.95, glow: UIImage? = nil) {
        let m = Clay.paint(color, rough: rough)
        if let image {
            m.diffuse.contents = image
            m.diffuse.wrapS = .repeat
            m.diffuse.wrapT = .repeat
            m.diffuse.mipFilter = .linear
            m.diffuse.maxAnisotropy = 8
            m.diffuse.contentsTransform = SCNMatrix4MakeScale(repeats, repeats, 1)
        }
        if let glow {
            m.emission.contents = glow
            m.emission.wrapS = .repeat
            m.emission.wrapT = .repeat
            m.emission.mipFilter = .linear
            m.emission.maxAnisotropy = 8
            m.emission.contentsTransform = SCNMatrix4MakeScale(repeats, repeats, 1)
        }
        let plane = SCNPlane(width: 160, height: 160), n = Clay.node(plane, m)
        n.eulerAngles.x = -.pi / 2
        n.castsShadow = false
        root.addChildNode(n)
    }

    /// 고르지 않은 얼룩으로 덮은 땅.
    private func soil(_ base: UInt32, _ spots: [UInt32], count: Int = 420, size: ClosedRange<Double> = 4...22) -> UIImage {
        Clay.image(512, opaque: true) { g, n in
            g.setFillColor(hex(base).cgColor)
            g.fill(CGRect(x: 0, y: 0, width: n, height: n))
            for _ in 0..<count {
                let r = random(size.lowerBound, size.upperBound), x = random(0, n), y = random(0, n)
                g.setFillColor(hex(spots[Int(random(0, Double(spots.count) - 0.01))], 0.35).cgColor)
                for dx in [-n, 0, n] { for dy in [-n, 0, n] { g.fillEllipse(in: CGRect(x: x + dx - r, y: y + dy - r * 0.6, width: r * 2, height: r * 1.2)) } }
            }
        }
    }

    /// 뒤쪽에 흩어 놓을 자리. 싸우는 곳과 카메라 앞은 비운다.
    private func spread(_ count: Int, near: Double, far: Double, wide: Double, _ make: (Double, Double, Double) -> Void) {
        for i in 0..<count {
            let k = (Double(i) + 0.5) / Double(count), z = -(near + (far - near) * k * k)
            make(random(-1, 1) * (wide + abs(z) * 0.62), z, k)
        }
    }

    private func beams(_ color: UIColor, _ count: Int) {
        let image = Clay.image(128) { g, n in
            let up = CGGradient(colorsSpace: nil, colors: [UIColor(white: 1, alpha: 0.5).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
            for i in 0..<Int(n) {
                let a = sin(Double(i) / n * .pi)
                g.saveGState()
                g.clip(to: CGRect(x: Double(i), y: 0, width: 1, height: n))
                g.setAlpha(a * a)
                g.drawLinearGradient(up, start: .zero, end: CGPoint(x: 0, y: n), options: [])
                g.restoreGState()
            }
        }
        for i in 0..<count {
            let m = Clay.light(color, image), n = Clay.node(SCNPlane(width: 1.6 + random(0, 1.6), height: 15), m, SCNVector3(Double(i) * 3.6 - Double(count) * 1.7 + random(-1, 1), 5.4, -5 - random(0, 5)))
            n.eulerAngles.z = -0.36
            n.castsShadow = false
            root.addChildNode(n)
            let o = Double(i)
            movers.append((n, { n, t in n.opacity = CGFloat(0.5 + 0.35 * sin(t * 0.5 + o * 1.7)) }))
        }
    }

    /// 떠다니는 작은 것들.
    private func drift(_ image: UIImage, _ colors: UIColor, count: CGFloat, life: CGFloat, size: CGFloat, up: Bool, speed: CGFloat, add: Bool, spin: CGFloat = 0, spread: CGFloat = 20) {
        let p = SCNParticleSystem()
        p.particleImage = image
        p.particleColor = colors
        p.particleColorVariation = SCNVector4(0.05, 0.1, 0.1, 0)
        p.birthRate = count / life
        p.particleLifeSpan = life
        p.particleLifeSpanVariation = life * 0.3
        p.warmupDuration = life
        p.particleSize = size
        p.particleSizeVariation = size * 0.6
        p.particleVelocity = speed
        p.particleVelocityVariation = speed * 0.6
        p.emittingDirection = SCNVector3(0.25, up ? 1 : -1, 0)
        p.spreadingAngle = spread
        p.particleAngularVelocity = spin
        p.particleAngularVelocityVariation = spin
        p.particleAngleVariation = 180
        p.blendMode = add ? .additive : .alpha
        p.isLightingEnabled = false
        p.emitterShape = SCNBox(width: 18, height: 1, length: 9, chamferRadius: 0)
        let fade = CAKeyframeAnimation()
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = [0, 0.2, 0.75, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        let n = SCNNode()
        n.position = SCNVector3(0, up ? 0.1 : 6.5, -2.5)
        n.addParticleSystem(p)
        root.addChildNode(n)
    }

    // MARK: 숲

    private func wood() {
        floor(soil(0x5fae4c, [0x4c9a3e, 0x74c05a, 0x86cf66, 0x3f8a38]), 0x5fae4c, repeats: 26)
        let trees = SCNNode(), bark = Clay.paint(0x6e4a30, rough: 0.9), leaves = [0x2f8a48, 0x3fa052, 0x57b45c, 0x2a7a52].map { Clay.paint($0, rough: 0.85) }
        spread(46, near: 4.6, far: 34, wide: 6) { x, z, k in
            let h = random(4.4, 7.4), w = random(0.8, 1.2), x = z > -7 && abs(x) < 3 ? x + (x < 0 ? -4 : 4) : x
            trees.addChildNode(Clay.cone(0.3 * w, 0.17 * w, h, bark, x, h / 2, z, parts: 10))
            for i in 0..<4 {
                let a = Double(i) * 1.7 + x, r = random(0.9, 1.5) * w
                trees.addChildNode(Clay.ball(r, leaves[Int(random(0, 3.99))], x + sin(a) * 0.7, h + Double(i % 2) * 0.8 - 0.3, z + cos(a) * 0.5, sy: 0.85, parts: 14))
            }
        }
        settle(trees)
        let small = SCNNode(), red = Clay.paint(0xe5483f, rough: 0.4), cream = Clay.paint(0xfff1dc), grass = [Clay.paint(0x7ccc5a, rough: 0.9), Clay.paint(0x4fa344, rough: 0.9)]
        for i in 0..<130 {
            let x = random(-9, 9), z = random(-7, 2.6), h = random(0.1, 0.26)
            guard abs(z) > 0.7 || abs(x) > 3.2 else { continue }
            for k in -1...1 {
                let b = Clay.cone(0.022, 0.001, h, grass[i % 2], x + Double(k) * 0.045, h / 2, z, parts: 5)
                b.eulerAngles.z = Float(-Double(k) * 0.35)
                small.addChildNode(b)
            }
        }
        for (x, z, r) in [(-3.9, -1.5, 1.2), (-3.5, -1.2, 0.7), (3.9, -1.9, 1.4), (4.4, -1.4, 0.8), (1.2, -3.4, 1.0), (-1.5, -4.2, 1.3)] {
            small.addChildNode(Clay.limb([x, 0.05, z], [x, 0.2 * r, z], 0.07 * r, cream))
            small.addChildNode(Clay.ball(0.2 * r, red, x, 0.27 * r, z, sy: 0.62, parts: 20))
            for i in 0..<5 { let a = Double(i) * 1.3; small.addChildNode(Clay.ball(0.035 * r, cream, x + sin(a) * 0.13 * r, 0.35 * r, z + cos(a) * 0.13 * r, sy: 0.6, parts: 8)) }
        }
        settle(small)
        beams(hex(0xfff3b8, 0.5), 5)
        drift(Clay.spot, hex(0xf6ffc4), count: 46, life: 9, size: 0.035, up: true, speed: 0.25, add: true)
        butterflies()
    }

    private func butterflies() {
        for (i, color) in [0xffd84d as UInt32, 0xff9ac0, 0x8fe6ff].enumerated() {
            let n = SCNNode(), wing = Clay.paint(color, rough: 0.8, glow: 0.2)
            for side in [-1.0, 1.0] {
                let w = SCNNode()
                w.addChildNode(Clay.ball(0.07, wing, side * 0.065, 0, 0, sy: 0.12, sz: 1.1, parts: 10))
                n.addChildNode(w)
            }
            root.addChildNode(n)
            let o = Double(i) * 2.1
            movers.append((n, { n, t in
                n.position = SCNVector3(-0.8 + o + 1.1 * sin(t * 0.5 + o), 1.9 + 0.35 * sin(t * 1.3 + o), -1.6 + 0.6 * cos(t * 0.4 + o))
                n.eulerAngles.y = Float(cos(t * 0.5 + o))
                for (k, w) in n.childNodes.enumerated() { w.eulerAngles.z = Float((k == 0 ? -1 : 1) * 0.9 * sin(t * 15 + o)) }
            }))
        }
    }

    // MARK: 바다

    private func water() {
        floor(soil(0xd8bd84, [0xcaac70, 0xe6cf9c, 0xbd9e64, 0xf0dcae]), 0xd8bd84, repeats: 26)
        let still = SCNNode(), rock = Clay.paint(0x4c6478, rough: 0.95), corals = [0xff6f7d, 0xffa24a, 0xc77bff, 0xff8fc4, 0x3fd0b8].map { Clay.paint($0, rough: 0.6) }
        spread(20, near: 5, far: 26, wide: 5) { x, z, _ in
            let r = random(0.6, 2.2)
            still.addChildNode(Clay.ball(r, rock, x, r * 0.2, z, sx: random(0.9, 1.6), sy: random(0.6, 1.5), parts: 9))
        }
        func coral(_ x: Double, _ z: Double, _ size: Double, _ m: SCNMaterial) {
            for i in 0..<6 {
                let a = Double(i) * 1.05 + x, tip = SIMD3<Double>(x + sin(a) * 0.36 * size, (0.6 + Double(i % 3) * 0.2) * size, z + cos(a) * 0.24 * size)
                still.addChildNode(Clay.limb([x, 0, z], tip, 0.07 * size, m))
                still.addChildNode(Clay.limb([(x + tip.x) / 2, tip.y / 2, (z + tip.z) / 2], [tip.x + sin(a + 1) * 0.22 * size, tip.y * 0.86, tip.z], 0.05 * size, m))
                still.addChildNode(Clay.ball(0.085 * size, m, tip.x, tip.y, tip.z, parts: 10))
            }
        }
        for (i, p) in [(-4.2, -1.6, 1.5), (-3.3, -2.8, 1.1), (4.3, -1.5, 1.7), (3.4, -3.1, 1.3), (0.4, -4.4, 1.6), (-1.7, -4, 1.1), (6.2, -4, 2.2), (-6.4, -4.5, 2.3), (2.2, -6, 1.8)].enumerated() { coral(p.0, p.1, p.2, corals[i % 5]) }
        for i in 0..<34 {
            let x = random(-7, 7), z = random(-5, 2.4), r = random(0.03, 0.12)
            guard abs(z) > 0.7 || abs(x) > 3.2 else { continue }
            still.addChildNode(Clay.ball(r, i % 3 == 0 ? Clay.paint(0xf6e6c8) : rock, x, r * 0.3, z, sy: 0.6, parts: 10))
        }
        settle(still)
        // 물살에 흔들리는 풀.
        let greens = [Clay.paint(0x2bb07f, rough: 0.7), Clay.paint(0x1d8f6e, rough: 0.7)]
        for (i, p) in [(-4.9, -2.2), (-4.6, -1.9), (-2.6, -3.6), (4.9, -2.4), (5.2, -2.1), (2.3, -3.9), (-5.6, -3.2), (1.1, -5), (5.8, -3.4)].enumerated() {
            var parent = SCNNode()
            parent.position = SCNVector3(p.0, 0, p.1)
            root.addChildNode(parent)
            for k in 0..<6 {
                let joint = SCNNode()
                joint.position.y = k == 0 ? 0 : 0.42
                joint.addChildNode(Clay.limb([0, 0, 0], [0, 0.42, 0], 0.075 - Double(k) * 0.008, greens[i % 2]))
                joint.childNodes[0].scale.z = 0.35
                joint.childNodes[0].castsShadow = false
                parent.addChildNode(joint)
                let o = Double(i) * 1.3 - Double(k) * 0.7
                movers.append((joint, { n, t in n.eulerAngles = SCNVector3(0.05 * sin(t * 0.9 + o), 0, 0.13 * sin(t * 1.1 + o)) }))
                parent = joint
            }
        }
        for i in 0..<9 {
            let color = [0xffb347, 0xff8fb0, 0x8ff0d8, 0xffe27a, 0xc9b8ff][i % 5] as UInt32, n = SCNNode(), m = Clay.paint(color, rough: 0.35)
            n.addChildNode(Clay.ball(0.17, m, sx: 1.5, sy: 0.95, sz: 0.45, parts: 18))
            let tail = SCNNode()
            tail.position.x = -0.22
            tail.addChildNode(Clay.ball(0.1, m, -0.08, 0, 0, sx: 0.9, sy: 1.25, sz: 0.2, parts: 12))
            n.addChildNode(tail)
            for s in [-1.0, 1.0] { n.addChildNode(Clay.ball(0.024, Clay.paint(0x1b1626), 0.16, 0.04, s * 0.062, parts: 8)) }
            root.addChildNode(n)
            let o = Double(i), way = i % 2 == 0 ? 1.0 : -1.0, speed = 0.5 + Double(i % 4) * 0.17
            movers.append((n, { n, t in
                let x = (t * speed + o * 2.7).truncatingRemainder(dividingBy: 17) - 8.5
                n.position = SCNVector3(x * way, 1.7 + (o * 0.73).truncatingRemainder(dividingBy: 2.6) + 0.12 * sin(t * 1.2 + o), -3.4 - (o * 0.9).truncatingRemainder(dividingBy: 4))
                n.eulerAngles = SCNVector3(0, way > 0 ? 0 : Double.pi, 0.07 * sin(t * 1.2 + o))
                n.childNodes[1].eulerAngles.y = Float(0.6 * sin(t * 9 + o))
            }))
        }
        beams(hex(0xc4fbff, 0.6), 6)
        let ring = Clay.image(64) { g, n in
            g.setStrokeColor(UIColor(white: 1, alpha: 0.9).cgColor)
            g.setLineWidth(5)
            g.strokeEllipse(in: CGRect(x: 6, y: 6, width: n - 12, height: n - 12))
            g.setFillColor(UIColor(white: 1, alpha: 0.9).cgColor)
            g.fillEllipse(in: CGRect(x: 17, y: 15, width: 13, height: 9))
        }
        drift(ring, hex(0xd8fbff, 0.7), count: 60, life: 7, size: 0.06, up: true, speed: 0.85, add: false, spread: 8)
    }

    // MARK: 하늘

    private func cloud(_ x: Double, _ y: Double, _ z: Double, _ size: Double, on parent: SCNNode, _ m: SCNMaterial) {
        for (dx, dy, r) in [(0, 0, 1), (-0.95, -0.12, 0.72), (0.98, -0.1, 0.76), (-0.45, 0.42, 0.74), (0.48, 0.46, 0.66), (1.65, -0.25, 0.46), (-1.6, -0.26, 0.44)] as [(Double, Double, Double)] {
            parent.addChildNode(Clay.ball(r * size, m, x + dx * size, y + dy * size, z, sz: 0.8, parts: 18))
        }
    }

    private func sky() {
        // 구름 위에 떠 있는 섬. 발밑의 풀밭 끝이 보인다.
        let island = SCNNode(), grass = Clay.paint(0x66bd57, rough: 0.95), soilPaint = Clay.paint(0x9a7350, rough: 0.95), puff = Clay.paint(0xf4f9ff, rough: 1, glow: 0.05)
        grass.diffuse.contents = soil(0x66bd57, [0x55a84a, 0x7ed066, 0x92dc78], count: 260)
        let top = Clay.node(SCNCylinder(radius: 7.2, height: 0.5), grass, SCNVector3(0, -0.25, -0.6))
        (top.geometry as? SCNCylinder)?.radialSegmentCount = 72
        top.scale.z = 0.62
        top.castsShadow = false
        root.addChildNode(top)
        island.addChildNode(Clay.cone(1.6, 7.1, 3.4, soilPaint, 0, -2.2, -0.6, parts: 40))
        island.childNodes.last?.scale.z = 0.62
        for (x, y, z, s) in [(-13.0, 3.2, -26.0, 1.0), (12.5, 5.6, -30, 1.25), (3.5, 7.4, -40, 1.1)] {
            island.addChildNode(Clay.cone(0.4 * s, 2.4 * s, 2.6 * s, soilPaint, x, y - 1.6 * s, z, parts: 14))
            island.addChildNode(Clay.ball(2.45 * s, grass, x, y - 0.3 * s, z, sy: 0.2, parts: 24))
            for dx in [-0.9, 0.5] {
                island.addChildNode(Clay.limb([x + dx * s, y, z], [x + dx * s, y + 0.8 * s, z], 0.1 * s, soilPaint))
                island.addChildNode(Clay.ball(0.62 * s, Clay.paint(0x3fa052, rough: 0.9), x + dx * s, y + 1.2 * s, z, parts: 14))
            }
        }
        for i in 0..<70 {
            let x = random(-6, 6), z = random(-3.6, 2.4), h = random(0.08, 0.2)
            guard abs(z) > 0.7 || abs(x) > 3.2, x * x / 44 + (z + 0.6) * (z + 0.6) / 17 < 1 else { continue }
            if i % 4 == 0 {
                island.addChildNode(Clay.ball(0.05, Clay.paint([0xff9ac0, 0xffe066, 0xffffff][i % 3]), x, h, z, sy: 0.6, parts: 10))
                island.addChildNode(Clay.limb([x, 0, z], [x, h, z], 0.01, Clay.paint(0x3f9a3a)))
            } else { for k in -1...1 { island.addChildNode(Clay.cone(0.02, 0.001, h, Clay.paint(0x8ad86c), x + Double(k) * 0.04, h / 2, z, parts: 5)) } }
        }
        for (x, z) in [(-4.3, -2.5), (4.4, -2.7), (3.5, -3.3)] {
            island.addChildNode(Clay.limb([x, 0, z], [x, 1.1, z], 0.11, soilPaint))
            for (dx, dy, r) in [(0, 1.7, 0.62), (-0.4, 1.4, 0.44), (0.42, 1.45, 0.42)] { island.addChildNode(Clay.ball(r, Clay.paint(0x3fa052, rough: 0.9), x + dx, dy, z, parts: 18)) }
        }
        settle(island)
        // 섬 아래와 뒤의 구름 바다.
        let sea = SCNNode()
        spread(40, near: 7, far: 60, wide: 10) { x, z, _ in cloud(x, -2.6 - random(0, 1.6), z, random(1.4, 3), on: sea, puff) }
        settle(sea)
        for i in 0..<7 {
            let holder = SCNNode()
            cloud(0, 0, 0, 0.7 + Double(i % 3) * 0.4, on: holder, puff)
            let one = holder.flattenedClone()
            one.castsShadow = false
            root.addChildNode(one)
            let o = Double(i)
            movers.append((one, { n, t in n.position = SCNVector3((t * (0.12 + 0.05 * o) + o * 6.3).truncatingRemainder(dividingBy: 40) - 20, 3.2 + (o * 1.7).truncatingRemainder(dividingBy: 5), -12 - o * 2.2) }))
        }
        for (i, colors) in [[0xff5b4a, 0xffd24a], [0x4a8cff, 0xffffff], [0x9a5bd6, 0xffb0e0]].enumerated() {
            let n = SCNNode()
            for k in 0..<8 {
                let slice = SCNSphere(radius: 1)
                slice.segmentCount = 20
                let a = Double(k) * .pi / 4
                n.addChildNode(Clay.ball(0.62, Clay.paint(UInt32(colors[k % 2]), rough: 0.6), sin(a) * 0.36, 0, cos(a) * 0.36, sx: 0.62, sy: 1.6, sz: 0.62, parts: 16))
            }
            n.addChildNode(Clay.box(0.36, 0.3, 0.36, Clay.paint(0x9a6b3c), 0, -1.75, 0))
            for x in [-0.15, 0.15] { n.addChildNode(Clay.limb([x, -1.6, 0], [x * 2.4, -0.8, 0], 0.012, Clay.paint(0x6b4a2c))) }
            let one = n.flattenedClone()
            one.castsShadow = false
            root.addChildNode(one)
            let o = Double(i)
            movers.append((one, { n, t in n.position = SCNVector3([3.6, -5.8, 9.5][i] + 0.4 * sin(t * 0.2 + o), [4.6, 5.4, 6.4][i] + 0.25 * sin(t * 0.6 + o * 2), [-10, -15, -20][i]); n.eulerAngles = SCNVector3(0, t * 0.12, 0.03 * sin(t * 0.7 + o)) }))
        }
        drift(Clay.spot, hex(0xffffff, 0.8), count: 24, life: 8, size: 0.03, up: true, speed: 0.3, add: true, spread: 60)
    }

    // MARK: 도시

    private func city() {
        let lines = Clay.image(512, opaque: true) { g, n in
            g.setFillColor(UIColor.black.cgColor)
            g.fill(CGRect(x: 0, y: 0, width: n, height: n))
            for (w, a) in [(26.0, 0.16), (12, 0.35), (4, 1)] {
                g.setStrokeColor(hex(0xff4fd0, a).cgColor)
                g.setLineWidth(w)
                g.stroke(CGRect(x: 0, y: 0, width: n, height: n))
            }
        }
        floor(nil, 0x1c1440, repeats: 72, rough: 0.62, glow: lines)
        let faces = (0..<3).map { kind in
            Clay.image(256, opaque: true) { g, n in
                g.setFillColor(UIColor.black.cgColor)
                g.fill(CGRect(x: 0, y: 0, width: n, height: n))
                for x in 0..<8 { for y in 0..<16 where random(0, 1) < 0.42 {
                    let c: UInt32 = [0xffd98a, 0x6ff0ff, 0xff8fe0][random(0, 1) < 0.7 ? 0 : kind]
                    g.setFillColor(hex(c, random(0.45, 1)).cgColor)
                    g.fill(CGRect(x: Double(x) * 32 + 7, y: Double(y) * 16 + 4, width: 18, height: 8))
                } }
            }
        }
        let towers = SCNNode(), walls = faces.enumerated().map { i, image in
            let m = Clay.paint([0x2c1f66, 0x351f70, 0x241a58][i], rough: 0.6)
            m.emission.contents = image
            m.emission.mipFilter = .linear
            return m
        }
        let edges = [0xff4fd0, 0x4ff0ff, 0xffe07a].map { Clay.paint($0, glow: 1.3) }
        spread(60, near: 11, far: 54, wide: 8) { x, z, k in
            // 해가 보이도록 가운데 길을 비운다.
            let road = -z * 0.09, x = abs(x - road) < 2.6 + abs(z) * 0.13 ? road + (x < road ? -1 : 1) * (4.4 + abs(z) * 0.2) : x
            let w = random(1.6, 3.2), h = random(3, 8) + k * 11, d = random(1.6, 3)
            towers.addChildNode(Clay.box(w, h, d, walls[Int(random(0, 2.99))], x, h / 2, z, round: 0))
            if random(0, 1) < 0.4 { towers.addChildNode(Clay.box(w * 1.02, 0.09, d * 1.02, edges[Int(random(0, 2.99))], x, h, z, round: 0)) }
            if random(0, 1) < 0.25 { towers.addChildNode(Clay.limb([x, h, z], [x, h + 1.4, z], 0.04, edges[0])) }
        }
        settle(towers)
        // 층층이 잘린 큰 해.
        let disc = Clay.image(512) { g, n in
            let c = CGGradient(colorsSpace: nil, colors: [hex(0xffe07a).cgColor, hex(0xff7a8c).cgColor, hex(0xff4fb0).cgColor] as CFArray, locations: [0, 0.6, 1])!
            g.addEllipse(in: CGRect(x: 4, y: 4, width: n - 8, height: n - 8))
            g.clip()
            g.drawLinearGradient(c, start: .zero, end: CGPoint(x: 0, y: n), options: [])
            g.setBlendMode(.clear)
            for i in 0..<6 { g.fill(CGRect(x: 0, y: n * (0.52 + Double(i) * 0.08), width: n, height: 5 + Double(i) * 4)) }
        }
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = disc
        m.blendMode = .alpha
        m.writesToDepthBuffer = false
        let sunset = Clay.node(SCNPlane(width: 19, height: 19), m, SCNVector3(6, 10.5, -58))
        sunset.renderingOrder = -5
        sunset.castsShadow = false
        root.addChildNode(sunset)
        // 가로등처럼 선 네온 기둥.
        let posts = SCNNode()
        for (i, p) in [(-4.6, -2.4), (4.9, -2.6), (-6.4, -5), (6.8, -5.4)].enumerated() {
            posts.addChildNode(Clay.limb([p.0, 0, p.1], [p.0, 2.9, p.1], 0.045, Clay.paint(0x3a3360, metal: 0.6)))
            posts.addChildNode(Clay.limb([p.0, 1.2, p.1 + 0.05], [p.0, 2.8, p.1 + 0.05], 0.05, edges[i % 2]))
        }
        settle(posts)
        for i in 0..<8 {
            let n = SCNNode(), color = [0xff6fd0, 0x4ff0ff, 0xffe07a][i % 3] as UInt32
            n.addChildNode(Clay.box(0.9, 0.18, 0.36, Clay.paint(0x4b4470, rough: 0.3, metal: 0.5), round: 0.08))
            n.addChildNode(Clay.box(0.45, 0.14, 0.3, Clay.paint(0x120c2c, rough: 0.05), 0, 0.13, 0, round: 0.06))
            n.addChildNode(Clay.box(1.5, 0.035, 0.05, Clay.paint(color, glow: 1.4), -1.1, 0, 0, round: 0.015))
            let one = n.flattenedClone()
            one.castsShadow = false
            root.addChildNode(one)
            let o = Double(i), way = i % 2 == 0 ? 1.0 : -1.0
            movers.append((one, { n, t in
                n.position = SCNVector3(way * ((t * (2.2 + 0.4 * o) + o * 7).truncatingRemainder(dividingBy: 40) - 20), 3.4 + (o * 1.3).truncatingRemainder(dividingBy: 4) + 0.08 * sin(t * 2 + o), -9 - o * 1.6)
                n.eulerAngles.y = way > 0 ? 0 : .pi
            }))
        }
        drift(Clay.spot, hex(0xff9ae4), count: 40, life: 8, size: 0.03, up: true, speed: 0.35, add: true)
    }

    // MARK: 화산

    private func fire() {
        // 갈라진 바위 사이로 빛나는 용암.
        let points = (0..<34).map { _ in CGPoint(x: random(0, 512), y: random(0, 512)) }
        let cracks = Clay.image(512, opaque: true) { g, n in
            g.setFillColor(UIColor.black.cgColor)
            g.fill(CGRect(x: 0, y: 0, width: n, height: n))
            var lines: [(CGPoint, CGPoint)] = []
            for p in points { for q in points {
                let d = hypot(p.x - q.x, p.y - q.y)
                if d > 1, d < 92 { lines.append((p, q)) }
            } }
            for (w, c, a) in [(16.0, 0xff4a12 as UInt32, 0.16), (7, 0xff6a1c, 0.45), (2.6, 0xffc85a, 1)] {
                g.setStrokeColor(hex(c, a).cgColor)
                g.setLineWidth(w)
                g.setLineCap(.round)
                for (p, q) in lines { g.move(to: p); g.addLine(to: q) }
                g.strokePath()
            }
        }
        floor(soil(0x3c262b, [0x2c1a20, 0x4c3238, 0x35222a]), 0x3c262b, repeats: 22, glow: cracks)
        let still = SCNNode(), rock = Clay.paint(0x4a3036, rough: 0.95), dark = Clay.paint(0x2e1c22, rough: 0.95), lava = Clay.paint(0xff6a1f, glow: 1.3), hot = Clay.paint(0xffc04d, glow: 1.4)
        still.addChildNode(Clay.cone(17, 3.4, 17, dark, 3, 8, -46, parts: 26))
        still.addChildNode(Clay.node(SCNCylinder(radius: 3.3, height: 0.4), hot, SCNVector3(3, 16.6, -46)))
        for (i, a) in [-0.34, 0.04, 0.4].enumerated() {
            // 비탈을 타고 흐르는 용암.
            var last = SIMD3<Double>(3 + sin(a) * 3.4, 16.4, -46 + cos(a) * 3.5)
            for k in 1...8 {
                let r = 3.4 + Double(k) * 1.55, w = a + 0.1 * sin(Double(k) * 1.7 + Double(i)), next = SIMD3<Double>(3 + sin(w) * r, 16.4 - Double(k) * 1.93, -46 + cos(w) * r + 0.2)
                still.addChildNode(Clay.limb(last, next, 0.32 + Double(k) * 0.03, k < 4 ? hot : lava))
                last = next
            }
        }
        spread(38, near: 5, far: 32, wide: 5.5) { x, z, _ in
            let h = random(0.8, 4.2), w = random(0.5, 1.5), n = Clay.cone(w, w * 0.18, h, random(0, 1) < 0.5 ? rock : dark, x, h / 2 - 0.1, z, parts: 6)
            n.eulerAngles = SCNVector3(random(-0.12, 0.12), random(0, 3), random(-0.16, 0.16))
            still.addChildNode(n)
        }
        for (x, z, r) in [(-4.4, -1.9, 1.0), (4.8, -2.1, 1.2), (0.6, -4.4, 1.5), (-2.8, -5.8, 1.7), (6.5, -5.6, 1.9)] {
            still.addChildNode(Clay.node(SCNCylinder(radius: r, height: 0.05), lava, SCNVector3(x, 0.02, z)))
            still.childNodes.last?.scale.z = 0.55
            still.addChildNode(Clay.node(SCNCylinder(radius: r * 0.7, height: 0.06), hot, SCNVector3(x, 0.025, z)))
            still.childNodes.last?.scale.z = 0.55
            for k in 0..<12 { let a = Double(k) * .pi / 6; still.addChildNode(Clay.ball(0.16 * r, dark, x + sin(a) * r * 1.04, 0.03, z + cos(a) * r * 0.58, sy: 0.7, parts: 7)) }
        }
        settle(still)
        let glow = SCNNode()
        glow.light = SCNLight()
        glow.light?.type = .omni
        glow.light?.color = hex(0xff7a2b)
        glow.light?.attenuationEndDistance = 12
        glow.position = SCNVector3(1, 0.4, -3.2)
        root.addChildNode(glow)
        movers.append((glow, { n, t in n.light?.intensity = CGFloat(620 + 160 * sin(t * 3.1) + 70 * sin(t * 7.7)) }))
        let smoke = Clay.paint(0x3a2028, rough: 1)
        for i in 0..<5 {
            let holder = SCNNode()
            cloud(0, 0, 0, 1.6 + Double(i % 2), on: holder, smoke)
            let one = holder.flattenedClone()
            one.castsShadow = false
            root.addChildNode(one)
            let o = Double(i)
            movers.append((one, { n, t in n.position = SCNVector3((t * 0.35 + o * 9).truncatingRemainder(dividingBy: 46) - 23, 11 + o, -34 - o) }))
        }
        drift(Clay.spot, hex(0xffa040), count: 110, life: 5, size: 0.034, up: true, speed: 1.15, add: true)
    }
}
