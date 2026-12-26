import SceneKit
import UIKit

/// 입체로 만든 대결의 용사와 상대. 1은 1미터다. 모두 단순한 도형을 이어 만들고 앞(+z)을 본다.
/// 화면을 그리는 쪽(Duel)에서만 움직인다.

func hex(_ value: UInt32, _ alpha: CGFloat = 1) -> UIColor {
    UIColor(red: CGFloat(value >> 16 & 255) / 255, green: CGFloat(value >> 8 & 255) / 255, blue: CGFloat(value & 255) / 255, alpha: alpha)
}

/// 0에서 1 사이로 부드럽게.
func smooth(_ v: Double) -> Double { let u = min(1, max(0, v)); return u * u * (3 - 2 * u) }

/// 도형을 만드는 도구. 같은 색은 재질을 나눠 쓴다.
enum Clay {
    static func paint(_ color: UInt32, rough: CGFloat = 0.62, metal: CGFloat = 0, glow: CGFloat = 0, alpha: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = hex(color)
        m.roughness.contents = rough
        m.metalness.contents = metal
        if glow > 0 { m.emission.contents = hex(color); m.emission.intensity = glow }
        if alpha < 1 { m.transparency = alpha; m.isDoubleSided = true }
        return m
    }

    /// 빛처럼 더해지는 재질. 그림자를 받지 않는다.
    static func light(_ color: UIColor, _ image: UIImage? = nil) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = image ?? color
        if image != nil { m.multiply.contents = color }
        m.blendMode = .add
        m.writesToDepthBuffer = false
        m.isDoubleSided = true
        return m
    }

    static func node(_ shape: SCNGeometry, _ m: SCNMaterial, _ at: SCNVector3 = SCNVector3Zero) -> SCNNode {
        shape.materials = [m]
        let n = SCNNode(geometry: shape)
        n.position = at
        return n
    }

    static func ball(_ r: Double, _ m: SCNMaterial, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0, sx: Double = 1, sy: Double = 1, sz: Double = 1, parts: Int = 36) -> SCNNode {
        let s = SCNSphere(radius: r)
        s.segmentCount = parts
        let n = node(s, m, SCNVector3(x, y, z))
        n.scale = SCNVector3(sx, sy, sz)
        return n
    }

    static func box(_ w: Double, _ h: Double, _ d: Double, _ m: SCNMaterial, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0, round: Double = 0.04) -> SCNNode {
        let b = SCNBox(width: w, height: h, length: d, chamferRadius: round)
        b.chamferSegmentCount = 5
        return node(b, m, SCNVector3(x, y, z))
    }

    static func cone(_ bottom: Double, _ top: Double, _ h: Double, _ m: SCNMaterial, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0, parts: Int = 28) -> SCNNode {
        let c = SCNCone(topRadius: top, bottomRadius: bottom, height: h)
        c.radialSegmentCount = parts
        return node(c, m, SCNVector3(x, y, z))
    }

    /// 두 점을 잇는 둥근 막대. 끝으로 갈수록 가늘어질 수 있다.
    static func limb(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ r: Double, _ m: SCNMaterial) -> SCNNode {
        let d = b - a, length = (d * d).sum().squareRoot()
        let c = SCNCapsule(capRadius: r, height: length + r * 2)
        c.radialSegmentCount = 24
        c.capSegmentCount = 12
        let n = node(c, m, SCNVector3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2))
        n.simdOrientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(SIMD3<Float>(Float(d.x), Float(d.y), Float(d.z))))
        return n
    }

    /// 납작한 모양을 두껍게.
    static func slab(_ points: [(Double, Double)], _ depth: Double, _ m: SCNMaterial, chamfer: Double = 0.01) -> SCNNode {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: points[0].0, y: points[0].1))
        for p in points.dropFirst() { path.addLine(to: CGPoint(x: p.0, y: p.1)) }
        path.close()
        let s = SCNShape(path: path, extrusionDepth: depth)
        s.chamferRadius = chamfer
        return node(s, m)
    }

    /// 가운데가 밝고 가장자리로 사라지는 점. 불꽃과 먼지에 쓴다.
    static let spot: UIImage = image(64) { g, n in
        let c = CGPoint(x: n / 2, y: n / 2)
        let fall = CGGradient(colorsSpace: nil, colors: [UIColor.white.cgColor, UIColor(white: 1, alpha: 0.55).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray, locations: [0, 0.3, 1])!
        g.drawRadialGradient(fall, startCenter: c, startRadius: 0, endCenter: c, endRadius: n / 2, options: [])
    }

    static let star: UIImage = image(96) { g, n in
        g.setFillColor(UIColor.white.cgColor)
        for i in 0..<10 {
            let a = Double(i) * .pi / 5 - .pi / 2, r = n * (i % 2 == 0 ? 0.48 : 0.2), p = CGPoint(x: n / 2 + cos(a) * r, y: n / 2 + sin(a) * r)
            if i == 0 { g.move(to: p) } else { g.addLine(to: p) }
        }
        g.closePath()
        g.fillPath()
    }

    static func image(_ size: CGFloat, opaque: Bool = false, _ draw: (CGContext, CGFloat) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image { draw($0.cgContext, size) }
    }
}

// MARK: 용사

/// 관절로 움직이는 사람. 장비는 레벨에 따라 늘어난다.
final class HeroModel {
    /// 몸의 자세. 각도는 라디안이고, 숫자는 모두 섞을 수 있다.
    struct Pose {
        /// 허리 높이의 변화, 몸통의 앞뒤, 비틀기, 옆 기울기, 고개.
        var hip = 0.0, bend = 0.06, twist = 0.0, lean = 0.0, nod = 0.0
        /// 칼을 든 오른팔: 앞으로 들기, 바깥으로 벌리기, 팔꿈치, 손목.
        var reach = 0.55, open = 0.16, elbow = 0.95, wrist = 0.45
        /// 왼팔.
        var reach2 = 0.45, open2 = 0.2, elbow2 = 1.15
        /// 다리: 허벅지 앞으로, 무릎. 1은 왼쪽, 2는 오른쪽.
        var thigh1 = 0.32, knee1 = 0.42, thigh2 = -0.18, knee2 = 0.36
        /// 몸 전체의 앞뒤 돌기와 옆 돌기.
        var flip = 0.0, spin = 0.0

        static func mix(_ a: Pose, _ b: Pose, _ u: Double) -> Pose {
            func m(_ k: KeyPath<Pose, Double>) -> Double { a[keyPath: k] + (b[keyPath: k] - a[keyPath: k]) * u }
            return Pose(hip: m(\.hip), bend: m(\.bend), twist: m(\.twist), lean: m(\.lean), nod: m(\.nod), reach: m(\.reach), open: m(\.open), elbow: m(\.elbow), wrist: m(\.wrist),
                        reach2: m(\.reach2), open2: m(\.open2), elbow2: m(\.elbow2), thigh1: m(\.thigh1), knee1: m(\.knee1), thigh2: m(\.thigh2), knee2: m(\.knee2), flip: m(\.flip), spin: m(\.spin))
        }

        static let guardUp = Pose()
        /// 힘을 모으며 앉은 자세.
        static let coil = Pose(hip: -0.3, bend: 0.42, twist: -0.35, nod: -0.25, reach: -0.35, open: 0.5, elbow: 1.35, wrist: 0.9, reach2: 0.9, open2: 0.1, elbow2: 0.9,
                               thigh1: 1.25, knee1: 1.7, thigh2: 0.75, knee2: 1.65)
        static let raise = Pose(hip: 0.02, bend: -0.28, twist: -0.3, nod: 0.12, reach: 2.75, open: 0.18, elbow: 0.9, wrist: 1.1, reach2: 1.9, open2: 0.3, elbow2: 0.7,
                                thigh1: 1.1, knee1: 1.5, thigh2: -0.5, knee2: 1.1)
        static let chop = Pose(hip: -0.2, bend: 0.75, twist: 0.35, nod: -0.4, reach: 0.75, open: -0.1, elbow: 0.12, wrist: 1.35, reach2: -0.4, open2: 0.7, elbow2: 0.5,
                               thigh1: 1.15, knee1: 1.05, thigh2: -0.55, knee2: 0.6)
        static let draw = Pose(hip: -0.14, bend: 0.2, twist: -1.05, nod: 0, reach: 1.1, open: -0.75, elbow: 1.3, wrist: 0.8, reach2: 1.2, open2: 0.2, elbow2: 0.6,
                               thigh1: 0.75, knee1: 0.95, thigh2: -0.3, knee2: 0.9)
        static let sweep = Pose(hip: -0.12, bend: 0.22, twist: 1.0, nod: 0, reach: 1.45, open: 0.85, elbow: 0.1, wrist: 1.4, reach2: -0.5, open2: 0.8, elbow2: 0.5,
                                thigh1: 0.85, knee1: 0.8, thigh2: -0.5, knee2: 0.5)
        static let low = Pose(hip: -0.34, bend: 0.6, twist: -0.7, nod: -0.2, reach: -0.5, open: 0.35, elbow: 0.35, wrist: 1.3, reach2: 0.8, open2: 0.4, elbow2: 0.9,
                              thigh1: 1.3, knee1: 1.8, thigh2: 0.4, knee2: 1.5)
        static let uplift = Pose(hip: 0.05, bend: -0.3, twist: 0.45, nod: 0.3, reach: 2.7, open: 0.25, elbow: 0.12, wrist: 1.2, reach2: -0.3, open2: 0.7, elbow2: 0.6,
                                 thigh1: 1.25, knee1: 1.6, thigh2: -0.35, knee2: 0.5)
        static let rest = Pose(hip: -0.05, bend: 0.3, twist: 0, nod: -0.12, reach: 0.62, open: 0.12, elbow: 0.5, wrist: 2.0, reach2: 0.35, open2: 0.25, elbow2: 0.75,
                               thigh1: 0.2, knee1: 0.3, thigh2: -0.1, knee2: 0.25)
        static let cheer = Pose(hip: 0.02, bend: -0.12, twist: 0.1, nod: 0.25, reach: 2.95, open: 0.2, elbow: 0.12, wrist: 0.35, reach2: 2.7, open2: 0.35, elbow2: 0.5,
                                thigh1: 0.14, knee1: 0.12, thigh2: -0.12, knee2: 0.12)
    }

    let root = SCNNode()
    private let turner = SCNNode(), hips = SCNNode(), chest = SCNNode(), head = SCNNode()
    private let arm1 = SCNNode(), arm2 = SCNNode(), fore1 = SCNNode(), fore2 = SCNNode(), hand = SCNNode()
    private let leg1 = SCNNode(), leg2 = SCNNode(), shin1 = SCNNode(), shin2 = SCNNode(), foot1 = SCNNode(), foot2 = SCNNode()
    private var cape: [SCNNode] = [], ribbon: SCNNode?, flames: [SCNNode] = []
    let blade = SCNNode()
    private let level: Int
    var isFiery: Bool { level >= 20 }
    private static let hipHeight = 0.93

    init(level: Int, shirt: UInt32, sleeve: UInt32) {
        self.level = level
        let skin = Clay.paint(0xe3ab86, rough: 0.7), hair = Clay.paint(0x2a1c17, rough: 0.8), pants = Clay.paint(0x34343f, rough: 0.85), shoe = Clay.paint(0xf4f6fa, rough: 0.6)
        let sole = Clay.paint(0xff7a3d), isGold = level >= 16
        let top = isGold ? Clay.paint(0xf0b12c, rough: 0.28, metal: 0.85) : Clay.paint(shirt, rough: 0.75)
        let arm = isGold ? Clay.paint(0xd99a1e, rough: 0.32, metal: 0.8) : Clay.paint(sleeve, rough: 0.75)
        let red = Clay.paint(0xd42f45, rough: 0.8), dark = Clay.paint(0x1b1626, rough: 0.3), white = Clay.paint(0xffffff, rough: 0.35)

        root.addChildNode(turner)
        // 공중제비는 허리를 가운데 두고 돈다.
        turner.pivot = SCNMatrix4MakeTranslation(0, 0.95, 0)
        turner.position.y = 0.95
        turner.addChildNode(hips)
        hips.position.y = Float(Self.hipHeight)
        hips.addChildNode(Clay.ball(0.15, pants, 0, 0, 0, sx: 1.12, sy: 0.85, sz: 0.9))
        hips.addChildNode(chest)
        chest.addChildNode(Clay.limb([0, 0.06, 0], [0, 0.17, 0], 0.13, top))
        chest.addChildNode(Clay.ball(0.19, top, 0, 0.34, 0, sx: 1.12, sy: 1.02, sz: 0.76))
        chest.addChildNode(Clay.limb([-0.12, 0.44, 0], [0.12, 0.44, 0], 0.08, top))
        chest.addChildNode(Clay.limb([0, 0.48, 0], [0, 0.58, 0.01], 0.055, skin))
        if isGold {
            for x in [-0.23, 0.23] { chest.addChildNode(Clay.ball(0.11, top, x, 0.46, 0, sy: 0.8)) }
            chest.addChildNode(Clay.box(0.34, 0.06, 0.3, Clay.paint(0x7a4a12, rough: 0.6), 0, 0.06, 0, round: 0.03))
            chest.addChildNode(Clay.ball(0.045, Clay.paint(0x54d6ff, rough: 0.1, glow: 0.8), 0, 0.36, 0.145))
        } else {
            chest.addChildNode(Clay.box(0.31, 0.04, 0.25, dark, 0, 0.02, 0, round: 0.02))
        }
        // 머리. 사람다운 크기로 두고 얼굴은 단순하게.
        chest.addChildNode(head)
        head.position = SCNVector3(0, 0.6, 0.01)
        head.addChildNode(Clay.ball(0.13, skin, 0, 0.1, 0.005, sx: 0.93, sy: 1.08, sz: 0.97))
        head.addChildNode(Clay.ball(0.139, hair, 0, 0.135, -0.022, sx: 0.96, sy: 0.96, sz: 0.93))
        if level < 12 { head.addChildNode(Clay.ball(0.05, hair, 0.05, 0.215, 0.07, sx: 1.6, sy: 0.7, sz: 0.9)) }
        for x in [-0.045, 0.045] {
            head.addChildNode(Clay.ball(0.021, white, x, 0.108, 0.112, sy: 1.25, sz: 0.5, parts: 16))
            head.addChildNode(Clay.ball(0.012, dark, x * 0.96, 0.106, 0.123, sy: 1.3, sz: 0.5, parts: 12))
            head.addChildNode(Clay.limb([x - 0.02, 0.143, 0.118], [x + 0.02, 0.143 + (x > 0 ? 0.008 : -0.008) * 0 + 0.002, 0.118], 0.0055, hair))
            head.addChildNode(Clay.ball(0.026, skin, x * 2.75, 0.095, 0, sx: 0.5, parts: 16))
        }
        head.addChildNode(Clay.ball(0.015, skin, 0, 0.082, 0.13, parts: 12))
        head.addChildNode(Clay.limb([-0.022, 0.046, 0.115], [0.022, 0.046, 0.115], 0.006, Clay.paint(0x8a3c34)))
        if level >= 4, level < 12 {
            let band = SCNTorus(ringRadius: 0.128, pipeRadius: 0.017)
            head.addChildNode(Clay.node(band, red, SCNVector3(0, 0.155, 0)))
            let tail = SCNNode()
            tail.position = SCNVector3(0, 0.155, -0.13)
            for x in [-0.02, 0.03] { tail.addChildNode(Clay.limb([x, 0, 0], [x * 2, -0.06, -0.2], 0.013, red)) }
            head.addChildNode(tail)
            ribbon = tail
        }
        if level >= 12 {
            let metal = isGold ? top : Clay.paint(0xb9c4d6, rough: 0.3, metal: 0.85)
            head.addChildNode(Clay.ball(0.152, metal, 0, 0.142, -0.02, sx: 0.98, sy: 0.98, sz: 0.96))
            head.addChildNode(Clay.box(0.26, 0.03, 0.07, metal, 0, 0.168, 0.11, round: 0.012))
            for x in [-0.125, 0.125] { head.addChildNode(Clay.box(0.025, 0.12, 0.09, metal, x, 0.07, 0.03, round: 0.012)) }
            if level < 25 {
                let plume = SCNNode()
                plume.position = SCNVector3(0, 0.28, -0.02)
                for i in 0..<5 { plume.addChildNode(Clay.ball(0.045 - Double(i) * 0.004, red, 0, 0.03 - Double(i * i) * 0.008, -0.04 - Double(i) * 0.045)) }
                head.addChildNode(plume)
                ribbon = plume
            }
        }
        if level >= 25 {
            let gold = Clay.paint(0xffd23f, rough: 0.2, metal: 0.9)
            head.addChildNode(Clay.node(SCNTube(innerRadius: 0.105, outerRadius: 0.12, height: 0.055), gold, SCNVector3(0, 0.29, -0.02)))
            for i in 0..<7 {
                let a = Double(i) * 2 * .pi / 7
                head.addChildNode(Clay.cone(0.026, 0.002, 0.09, gold, sin(a) * 0.112, 0.35, cos(a) * 0.112 - 0.02))
                head.addChildNode(Clay.ball(0.012, Clay.paint(0xff5b6e, rough: 0.1, glow: 0.5), sin(a) * 0.12, 0.29, cos(a) * 0.12 - 0.02, parts: 10))
            }
        }
        // 팔. 어깨에서 아래로 늘어뜨려 만들고 관절을 돌린다.
        for (shoulder, fore, x) in [(arm1, fore1, 0.225), (arm2, fore2, -0.225)] {
            chest.addChildNode(shoulder)
            shoulder.position = SCNVector3(x, 0.44, 0)
            shoulder.addChildNode(Clay.limb([0, 0, 0], [0, -0.25, 0], 0.056, arm))
            shoulder.addChildNode(fore)
            fore.position.y = -0.27
            fore.addChildNode(Clay.limb([0, 0, 0], [0, -0.2, 0], 0.043, isGold ? arm : skin))
            fore.addChildNode(Clay.ball(0.054, skin, 0, -0.26, 0.005))
        }
        fore2.addChildNode(hand)
        hand.position.y = -0.26
        for (leg, shin, foot, x) in [(leg1, shin1, foot1, 0.085), (leg2, shin2, foot2, -0.085)] {
            hips.addChildNode(leg)
            leg.position = SCNVector3(x, -0.03, 0)
            leg.addChildNode(Clay.limb([0, 0, 0], [0, -0.36, 0], 0.082, pants))
            leg.addChildNode(shin)
            shin.position.y = -0.41
            shin.addChildNode(Clay.limb([0, 0, 0], [0, -0.33, 0], 0.056, level >= 9 ? Clay.paint(0x5a4636, rough: 0.7) : skin))
            shin.addChildNode(foot)
            foot.position.y = -0.41
            foot.addChildNode(Clay.limb([0, 0, -0.03], [0, -0.015, 0.11], 0.052, shoe))
            foot.addChildNode(Clay.box(0.1, 0.026, 0.25, sole, 0, -0.06, 0.04, round: 0.012))
        }
        if level >= 6 {
            // 망토는 세 마디로 나눠 뒤따라 펄럭이게 한다.
            var parent = chest
            for i in 0..<4 {
                let part = SCNNode()
                part.position = i == 0 ? SCNVector3(0, 0.49, -0.13) : SCNVector3(0, -0.21, 0)
                let w = 0.19 + Double(i) * 0.03
                let cloth = Clay.slab([(-w, 0.012), (w, 0.012), (w + 0.03, -0.222), (-w - 0.03, -0.222)], 0.022, red, chamfer: 0.006)
                part.addChildNode(cloth)
                parent.addChildNode(part)
                cape.append(part)
                parent = part
            }
        }
        sword()
        apply(.guardUp)
    }

    private func sword() {
        hand.addChildNode(blade)
        let wood = Clay.paint(0x5a3a22, rough: 0.8)
        blade.addChildNode(Clay.limb([0, -0.05, 0], [0, 0.07, 0], 0.021, wood))
        guard level >= 2 else {
            // 아직 칼이 없으면 통나무 방망이를 든다.
            blade.addChildNode(Clay.limb([0, 0.08, 0], [0, 0.5, 0], 0.036, Clay.paint(0xb98a55, rough: 0.8)))
            return
        }
        let isFire = level >= 20, isSteel = level >= 9, long = isFire ? 0.98 : isSteel ? 0.9 : 0.74
        let metal = isFire ? Clay.paint(0xffa24d, rough: 0.2, metal: 0.4, glow: 0.9) : isSteel ? Clay.paint(0xe6eefb, rough: 0.16, metal: 0.95) : Clay.paint(0xc99a63, rough: 0.7)
        let body = Clay.slab([(-0.042, 0.1), (-0.036, long - 0.12), (0, long), (0.036, long - 0.12), (0.042, 0.1)], 0.02, metal, chamfer: 0.009)
        body.eulerAngles.y = .pi / 2
        blade.addChildNode(body)
        blade.addChildNode(Clay.box(0.045, 0.042, 0.23, isSteel ? Clay.paint(0xf2b632, rough: 0.25, metal: 0.9) : wood, 0, 0.09, 0, round: 0.018))
        blade.addChildNode(Clay.ball(0.03, isSteel ? Clay.paint(0xf2b632, rough: 0.25, metal: 0.9) : wood, 0, -0.08, 0, parts: 16))
        guard isFire else { return }
        for i in 0..<6 {
            let glow = SCNPlane(width: 0.3, height: 0.36), n = Clay.node(glow, Clay.light(hex(i % 2 == 0 ? 0xff7a1c : 0xffc04d, 1), Clay.spot), SCNVector3(0, 0.22 + Double(i) * 0.14, 0))
            n.constraints = [SCNBillboardConstraint()]
            blade.addChildNode(n)
            flames.append(n)
        }
    }

    /// 자세를 관절에 옮긴다. 발은 땅 아래로 내려가지 않게 허리 높이를 맞춘다.
    func apply(_ p: Pose, isGrounded: Bool = true) {
        func turn(_ n: SCNNode, _ x: Double, _ y: Double = 0, _ z: Double = 0) { n.eulerAngles = SCNVector3(x, y, z) }
        turn(turner, p.flip, p.spin)
        turn(chest, p.bend, p.twist, p.lean)
        turn(head, -p.bend * 0.75 - p.nod, -p.twist * 0.8, -p.lean * 0.6)
        turn(arm1, -p.reach2, 0, p.open2)
        turn(fore1, -p.elbow2)
        turn(arm2, -p.reach, 0, -p.open)
        turn(fore2, -p.elbow)
        turn(hand, .pi - p.wrist - 0.4, 0, 0)
        turn(leg1, -p.thigh1, 0, 0.09); turn(shin1, p.knee1); turn(foot1, p.thigh1 - p.knee1)
        turn(leg2, -p.thigh2, 0, -0.09); turn(shin2, p.knee2); turn(foot2, p.thigh2 - p.knee2)
        func reach(_ thigh: Double, _ knee: Double) -> Double { 0.41 * cos(thigh) + 0.41 * cos(thigh - knee) + 0.1 }
        let long = max(reach(p.thigh1, p.knee1), reach(p.thigh2, p.knee2))
        hips.position.y = Float(isGrounded ? long : max(long, Self.hipHeight + p.hip))
    }

    /// 뒤따라 움직이는 것들. `rush`는 앞으로 달려드는 속도다.
    func flutter(_ t: Double, rush: Double) {
        for (i, part) in cape.enumerated() {
            let wave = sin(t * 3.1 - Double(i) * 0.9) * 0.06 + sin(t * 7.3 - Double(i) * 1.4) * 0.03 * (1 + abs(rush))
            part.eulerAngles.x = Float((i == 0 ? 0.2 : 0.07) + wave + max(-0.1, min(0.42, rush * 0.09)))
        }
        ribbon?.eulerAngles = SCNVector3(0.3 + sin(t * 5) * 0.18 + max(0, min(0.9, rush * 0.14)), sin(t * 3.7) * 0.2, 0)
        for (i, flame) in flames.enumerated() {
            let k = 0.75 + 0.35 * sin(t * 13 + Double(i) * 1.9)
            flame.scale = SCNVector3(k, 0.9 + 0.4 * sin(t * 10 + Double(i) * 2.3), 1)
        }
    }
}

// MARK: 상대

/// 상대 하나. 숨 쉬고 눈을 깜박이고, 맞으면 눌렸다 튀어 오른다.
final class FoeModel {
    let root = SCNNode()
    /// 눌리고 늘어나는 몸.
    let body = SCNNode()
    private let monster: Game.Monster, world: String
    private var eyes: [SCNNode] = [], pupils: [SCNNode] = [], squints: [SCNNode] = [], mouth = SCNNode(), cry = SCNNode()
    /// 종류마다 따로 움직이는 부분.
    private var parts: [String: [SCNNode]] = [:]
    private var materials: [SCNMaterial] = []
    var flies: Bool { [.bird, .ghost, .storm, .puffer].contains(monster.kind) }
    var size: Double { monster.isBoss ? 1.4 : 1 }
    /// 머리 꼭대기의 높이.
    private(set) var top = 1.45

    init(_ monster: Game.Monster, world: String) {
        self.monster = monster
        self.world = world
        root.addChildNode(body)
        root.scale = SCNVector3(size, size, size)
        build()
        if monster.isBoss { crown() }
        body.enumerateHierarchy { n, _ in
            n.castsShadow = true
            for m in n.geometry?.materials ?? [] where !materials.contains(where: { $0 === m }) && m.lightingModel == .physicallyBased { materials.append(m) }
        }
        for m in materials { glows.append((m, m.emission.contents, m.emission.intensity)) }
    }

    private var glows: [(SCNMaterial, Any?, CGFloat)] = []
    private var isLit = false

    private func add(_ n: SCNNode, _ key: String? = nil) {
        body.addChildNode(n)
        if let key { parts[key, default: []].append(n) }
    }

    /// 눈과 입. `z`는 얼굴의 앞쪽이다.
    private func face(_ y: Double, _ z: Double, gap: Double = 0.24, size: Double = 0.125, angry: Bool = false, out: Double = 0, on parent: SCNNode? = nil) {
        let holder = SCNNode(), white = Clay.paint(0xffffff, rough: 0.18), ink = Clay.paint(0x1b1626, rough: 0.12), shine = Clay.paint(0xffffff, glow: 1)
        holder.position = SCNVector3(0, y, z)
        for side in [-1.0, 1.0] {
            let eye = SCNNode()
            eye.position = SCNVector3(side * gap, 0, 0)
            eye.addChildNode(Clay.ball(size, white, sy: 1.16, sz: 0.55))
            let pupil = SCNNode()
            pupil.addChildNode(Clay.ball(size * 0.58, ink, 0, 0, size * 0.4, sy: 1.15, sz: 0.5))
            pupil.addChildNode(Clay.ball(size * 0.17, shine, size * 0.18, size * 0.26, size * 0.66, parts: 10))
            eye.addChildNode(pupil)
            holder.addChildNode(eye)
            eyes.append(eye)
            pupils.append(pupil)
            // 맞았을 때의 질끈 감은 눈. > <
            let squint = SCNNode(), s = size
            squint.position = SCNVector3(side * gap, 0, 0.03)
            squint.addChildNode(Clay.limb([side * s * 0.75, s * 0.55, 0], [-side * s * 0.45, 0, 0.02], s * 0.17, ink))
            squint.addChildNode(Clay.limb([side * s * 0.75, -s * 0.55, 0], [-side * s * 0.45, 0, 0.02], s * 0.17, ink))
            squint.isHidden = true
            holder.addChildNode(squint)
            squints.append(squint)
            if angry || monster.isBoss {
                holder.addChildNode(Clay.limb([side * (gap + s * 0.95), s * 1.65, 0.02], [side * (gap - s * 0.9), s * 1.02, 0.05], s * 0.22, ink))
            }
        }
        // 입꼬리가 올라간 웃는 입.
        let points: [SIMD3<Double>] = (0...6).map { let a = (Double($0) / 6 - 0.5) * 1.9; return [sin(a) * size * 0.95, -size * 1.75 - cos(a) * size * 0.55 * (monster.isBoss ? -0.5 : 1) + size * 0.3, 0.01] }
        for (a, b) in zip(points, points.dropFirst()) { mouth.addChildNode(Clay.limb(a, b, size * 0.13, ink)) }
        cry.addChildNode(Clay.ball(size * 0.55, ink, 0, -size * 1.9, 0, sy: 1.15, sz: 0.4))
        cry.addChildNode(Clay.ball(size * 0.3, Clay.paint(0xff7a8c), 0, -size * 2.15, size * 0.12, sy: 0.7, sz: 0.5))
        cry.isHidden = true
        mouth.position.z = Float(out)
        cry.position.z = Float(out)
        holder.addChildNode(mouth)
        holder.addChildNode(cry)
        (parent ?? body).addChildNode(holder)
    }

    private func crown() {
        let gold = Clay.paint(0xffd23f, rough: 0.2, metal: 0.9), n = SCNNode()
        n.addChildNode(Clay.node(SCNTube(innerRadius: 0.21, outerRadius: 0.24, height: 0.12), gold))
        for i in 0..<7 {
            let a = Double(i) * 2 * .pi / 7
            n.addChildNode(Clay.cone(0.058, 0.004, 0.2, gold, sin(a) * 0.222, 0.14, cos(a) * 0.222))
            n.addChildNode(Clay.ball(0.028, Clay.paint(i % 2 == 0 ? 0xff5b6e : 0x54d6ff, rough: 0.1, glow: 0.5), sin(a) * 0.242, 0, cos(a) * 0.242, parts: 12))
        }
        let isDragon = monster.kind == .dragon
        n.position = SCNVector3(0, top + 0.03, isDragon ? 0.42 : 0)
        n.eulerAngles = SCNVector3(isDragon ? 0.2 : -0.06, 0, 0.08)
        add(n, "crown")
    }

    private func build() {
        switch monster.kind {
        case .blob:
            let color: UInt32 = world == "water" ? 0x3fb7e8 : world == "fire" ? 0xff6a2b : 0x74d14f
            let jelly = Clay.paint(color, rough: 0.16)
            jelly.clearCoat.contents = 1
            jelly.clearCoatRoughness.contents = 0.08
            // 물방울처럼 아래가 퍼지고 위가 뾰족한 몸.
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: 0))
            path.addCurve(to: CGPoint(x: 0.8, y: 0.24), controlPoint1: CGPoint(x: 0.5, y: -0.02), controlPoint2: CGPoint(x: 0.78, y: 0))
            path.addCurve(to: CGPoint(x: 0, y: 1.32), controlPoint1: CGPoint(x: 0.82, y: 0.78), controlPoint2: CGPoint(x: 0.42, y: 1.24))
            add(Clay.node(Self.lathe(path), jelly))
            add(Clay.ball(0.1, Clay.paint(0xffffff, rough: 0.1, glow: 0.25), -0.34, 0.92, 0.36, sx: 1.3, sy: 0.7, sz: 0.4))
            top = 1.3
            if world == "wood" {
                let leaf = Clay.paint(0x3f9a3a), sprout = SCNNode()
                sprout.position.y = 1.28
                sprout.addChildNode(Clay.limb([0, -0.04, 0], [0.02, 0.14, 0], 0.026, leaf))
                sprout.addChildNode(Clay.ball(0.16, leaf, 0.16, 0.2, 0, sx: 1.2, sy: 0.3, sz: 0.62))
                sprout.addChildNode(Clay.ball(0.12, leaf, -0.12, 0.17, 0, sx: 1.2, sy: 0.3, sz: 0.62))
                add(sprout, "wag")
            } else if world == "fire" {
                for i in 0..<6 {
                    let a = Double(i) * .pi / 3, r = i == 0 ? 0 : 0.17
                    add(Clay.cone(0.13, 0.004, i == 0 ? 0.55 : 0.34, Clay.paint(i % 2 == 0 ? 0xffd257 : 0xff9a2c, glow: 0.9), sin(a) * r, i == 0 ? 1.5 : 1.34, cos(a) * r), "flame")
                }
            } else {
                for (x, y, r) in [(0.3, 0.55, 0.07), (-0.2, 0.35, 0.05), (0.1, 1.0, 0.045)] { add(Clay.ball(r, Clay.paint(0xd8f6ff, rough: 0.1), x, y, 0.6 - abs(x) * 0.4, parts: 14)) }
            }
            face(0.6, 0.68, out: 0.13)
        case .mushroom:
            let stem = Clay.paint(0xf8e8cf, rough: 0.75), cap = Clay.paint(0x9a5bd6, rough: 0.35), dot = Clay.paint(0xf3d7ff, rough: 0.5)
            add(Clay.limb([0, 0.28, 0], [0, 0.6, 0], 0.32, stem))
            for x in [-0.2, 0.2] { add(Clay.ball(0.15, Clay.paint(0xc99f6f), x, 0.08, 0.1, sy: 0.6, sz: 1.3), "foot") }
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: -0.02))
            path.addQuadCurve(to: CGPoint(x: 0.82, y: -0.06), controlPoint: CGPoint(x: 0.5, y: 0.06))
            path.addCurve(to: CGPoint(x: 0, y: 0.72), controlPoint1: CGPoint(x: 0.95, y: 0.28), controlPoint2: CGPoint(x: 0.5, y: 0.72))
            let hat = SCNNode()
            hat.position.y = 0.78
            hat.addChildNode(Clay.node(Self.lathe(path), cap))
            for i in 0..<9 {
                let a = Double(i) * 2.4, v = 0.35 + Double(i % 3) * 0.27, r = 0.79 * cos(v), y = 0.02 + 0.66 * sin(v)
                hat.addChildNode(Clay.ball(0.1 + Double(i % 3) * 0.02, dot, sin(a) * r, y, cos(a) * r, sx: 1, sy: 0.7, sz: 1, parts: 18))
            }
            add(hat, "hat")
            top = 1.48
            face(0.56, 0.3, gap: 0.14, size: 0.09)
        case .stump:
            let bark = Clay.paint(0x8a5a34, rough: 0.9), deep = Clay.paint(0x5f3d22, rough: 0.95), leaf = Clay.paint(0x5fb94e, rough: 0.7)
            add(Clay.cone(0.66, 0.54, 1.25, bark, 0, 0.66, 0, parts: 12))
            for i in 0..<7 {
                let a = Double(i) * 2 * .pi / 7 + 0.2
                add(Clay.limb([sin(a) * 0.5, 0.16, cos(a) * 0.5], [sin(a) * 0.86, 0.05, cos(a) * 0.86], 0.1, deep))
                add(Clay.limb([sin(a) * 0.61, 0.3, cos(a) * 0.61], [sin(a) * 0.545, 1.15, cos(a) * 0.545], 0.03, deep))
            }
            add(Clay.node(SCNCylinder(radius: 0.55, height: 0.05), Clay.paint(0xe0b274), SCNVector3(0, 1.3, 0)))
            for r in [0.16, 0.32, 0.46] { add(Clay.node(SCNTorus(ringRadius: r, pipeRadius: 0.012), Clay.paint(0xa87642), SCNVector3(0, 1.325, 0))) }
            for side in [-1.0, 1.0] {
                let arm = SCNNode()
                arm.position = SCNVector3(side * 0.56, 0.85, 0)
                arm.addChildNode(Clay.limb([0, 0, 0], [side * 0.4, 0.12, 0.1], 0.085, deep))
                arm.addChildNode(Clay.limb([side * 0.4, 0.12, 0.1], [side * 0.55, 0.4, 0.16], 0.065, deep))
                for (dx, dy) in [(0.55, 0.52), (0.42, 0.44), (0.68, 0.4)] { arm.addChildNode(Clay.ball(0.15, leaf, side * dx, dy, 0.16, sy: 0.8)) }
                add(arm, "arm")
            }
            top = 1.34
            face(0.78, 0.6, gap: 0.22, size: 0.125, angry: true)
        case .puffer:
            let skin = Clay.paint(0xffc04a, rough: 0.3), spike = Clay.paint(0xe07a2a, rough: 0.4)
            let ball = SCNNode()
            ball.position.y = 0.95
            ball.addChildNode(Clay.ball(0.7, skin, sy: 0.95, parts: 48))
            ball.addChildNode(Clay.ball(0.6, Clay.paint(0xfff1cf, rough: 0.4), 0, -0.17, 0.09, sy: 0.9))
            for i in 0..<46 {
                // 공 위에 고르게 퍼진 가시. 얼굴 앞은 비워 둔다.
                let y = 1 - 2 * (Double(i) + 0.5) / 46, r = (1 - y * y).squareRoot(), a = Double(i) * 2.39996
                let d = SIMD3<Double>(cos(a) * r, y, sin(a) * r)
                guard !(d.z > 0.62 && abs(d.y) < 0.62) else { continue }
                let n = Clay.cone(0.065, 0.004, 0.26, spike, d.x * 0.79, d.y * 0.76, d.z * 0.79, parts: 12)
                n.simdOrientation = simd_quatf(from: [0, 1, 0], to: SIMD3<Float>(Float(d.x), Float(d.y), Float(d.z)))
                ball.addChildNode(n)
            }
            for side in [-1.0, 1.0] {
                let fin = SCNNode()
                fin.position = SCNVector3(side * 0.66, 0, 0.1)
                fin.addChildNode(Clay.ball(0.22, spike, side * 0.16, 0, 0, sx: 1, sy: 0.75, sz: 0.2))
                ball.addChildNode(fin)
                parts["fin", default: []].append(fin)
            }
            add(ball, "puff")
            top = 1.62
            face(0.12, 0.62, gap: 0.24, size: 0.13, out: 0.07, on: ball)
        case .octopus:
            let main = Clay.paint(0xf0608a, rough: 0.3), dark = Clay.paint(0xd8456f, rough: 0.35), pad = Clay.paint(0xffc3d3)
            add(Clay.ball(0.66, main, 0, 1.02, -0.05, sy: 1.02, parts: 48))
            add(Clay.ball(0.5, main, 0, 0.6, 0.05))
            for i in 0..<8 {
                let a = Double(i) * .pi / 4 + .pi / 8, leg = SCNNode()
                leg.eulerAngles.y = Float(a)
                var parent = leg
                for k in 0..<4 {
                    let joint = SCNNode()
                    joint.position = k == 0 ? SCNVector3(0, 0.42, 0.28) : SCNVector3(0, 0, 0.23)
                    joint.addChildNode(Clay.limb([0, 0, 0], [0, 0, 0.22], 0.135 - Double(k) * 0.026, i % 2 == 0 ? main : dark))
                    if k > 0 { joint.addChildNode(Clay.ball(0.045, pad, 0, -0.1 + Double(k) * 0.02, 0.12, parts: 12)) }
                    parent.addChildNode(joint)
                    parts["leg\(k)", default: []].append(joint)
                    parent = joint
                }
                add(leg)
            }
            for (x, y, r) in [(-0.34, 1.42, 0.09), (0.3, 1.5, 0.07), (0.44, 1.26, 0.05)] { add(Clay.ball(r, dark, x, y, 0.32, sz: 0.5, parts: 16)) }
            top = 1.66
            face(0.92, 0.6, gap: 0.24, size: 0.14)
        case .bird:
            let gold = Clay.paint(0xffd83b, rough: 0.55), deep = Clay.paint(0xe8a300, rough: 0.6), beak = Clay.paint(0xff7a2b, rough: 0.4)
            add(Clay.ball(0.55, gold, 0, 0.85, 0, sy: 1.02, parts: 40))
            add(Clay.ball(0.42, Clay.paint(0xfff2c0), 0, 0.72, 0.2, sy: 0.95))
            let bill = Clay.cone(0.14, 0.01, 0.34, beak, 0, 0.84, 0.66)
            bill.eulerAngles.x = .pi / 2 + 0.12
            add(bill)
            for side in [-1.0, 1.0] {
                let wing = SCNNode()
                wing.position = SCNVector3(side * 0.45, 0.95, -0.05)
                for i in 0..<4 {
                    let f = Clay.ball(0.3 - Double(i) * 0.03, i % 2 == 0 ? deep : gold, side * (0.24 + Double(i) * 0.17), 0.04 - Double(i) * 0.02, -0.06 * Double(i), sx: 1.25, sy: 0.22, sz: 0.72)
                    f.eulerAngles.y = Float(side * (0.15 + Double(i) * 0.16))
                    wing.addChildNode(f)
                }
                add(wing, "wing")
                add(Clay.limb([side * 0.17, 0.36, 0.05], [side * 0.18, 0.16, 0.1], 0.032, beak))
                add(Clay.ball(0.075, beak, side * 0.18, 0.12, 0.15, sy: 0.5, sz: 1.5))
            }
            let bolt = Clay.slab([(0, 0), (-0.16, 0.26), (-0.02, 0.24), (-0.1, 0.56), (0.17, 0.18), (0.03, 0.2), (0.12, 0)], 0.07, Clay.paint(0xfff2a0, glow: 0.7), chamfer: 0.015)
            bolt.position = SCNVector3(0, 1.32, 0)
            add(bolt, "wag")
            for i in 0..<3 {
                let f = Clay.ball(0.2, deep, Double(i - 1) * 0.15, 0.72, -0.6, sx: 0.5, sy: 0.25, sz: 1.3)
                f.eulerAngles = SCNVector3(-0.45, Double(i - 1) * -0.35, 0)
                add(f)
            }
            top = 1.42
            face(1.03, 0.45, gap: 0.2, size: 0.12, angry: true)
            mouth.isHidden = true
        case .storm:
            let near = Clay.paint(0x8d98c8, rough: 0.95), far = Clay.paint(0x5b6494, rough: 0.95)
            for (x, y, z, r, front) in [(0, 0.95, 0, 0.5, true), (-0.46, 0.86, 0.02, 0.36, true), (0.46, 0.88, 0.02, 0.38, true), (-0.24, 1.24, -0.06, 0.34, true), (0.24, 1.28, -0.06, 0.3, true),
                                        (-0.76, 0.78, -0.12, 0.26, false), (0.78, 0.78, -0.12, 0.27, false), (0, 1.12, -0.34, 0.46, false), (-0.2, 0.66, -0.05, 0.3, false), (0.26, 0.64, -0.05, 0.3, false)] as [(Double, Double, Double, Double, Bool)] {
                add(Clay.ball(r, front ? near : far, x, y, z), "cloud")
            }
            for (i, x) in [-0.42, 0.04, 0.46].enumerated() {
                let bolt = Clay.slab([(0.06, 0), (-0.13, -0.32), (0, -0.3), (-0.1, -0.62), (0.16, -0.2), (0.03, -0.22), (0.17, 0)], 0.06, Clay.paint(0xffe14d, glow: 1), chamfer: 0.012)
                bolt.position = SCNVector3(x, 0.55 - Double(i % 2) * 0.05, 0.08)
                add(bolt, "bolt")
            }
            top = 1.54
            face(0.96, 0.47, gap: 0.21, size: 0.13, angry: true, out: 0.08)
        case .robot:
            let color: UInt32 = monster.isBoss ? 0xff4f8b : 0x4ff0ff
            let shell = Clay.paint(monster.isBoss ? 0x5a4a8c : 0xa9a2de, rough: 0.32, metal: 0.55), dark = Clay.paint(0x3a3360, rough: 0.4, metal: 0.6), glow = Clay.paint(color, glow: 1.1), glass = Clay.paint(0x120c2c, rough: 0.05)
            for side in [-1.0, 1.0] {
                add(Clay.limb([side * 0.24, 0.45, 0], [side * 0.25, 0.2, 0], 0.09, dark))
                add(Clay.box(0.28, 0.17, 0.42, shell, side * 0.26, 0.09, 0.05, round: 0.06), "foot")
                let arm = SCNNode()
                arm.position = SCNVector3(side * 0.54, 0.88, 0)
                arm.addChildNode(Clay.ball(0.14, dark))
                arm.addChildNode(Clay.limb([0, 0, 0], [side * 0.2, -0.26, 0.06], 0.075, dark))
                arm.addChildNode(Clay.ball(0.17, shell, side * 0.24, -0.36, 0.1))
                arm.addChildNode(Clay.node(SCNTorus(ringRadius: 0.155, pipeRadius: 0.03), glow, SCNVector3(side * 0.24, -0.34, 0.1)))
                add(arm, "arm")
            }
            add(Clay.box(0.92, 0.66, 0.6, shell, 0, 0.72, 0, round: 0.14))
            add(Clay.box(0.44, 0.2, 0.05, glass, 0, 0.7, 0.3, round: 0.024))
            for i in 0..<3 { add(Clay.ball(0.045, Clay.paint(color, glow: 1), Double(i - 1) * 0.13, 0.7, 0.33, sz: 0.5, parts: 14), "lamp") }
            let skull = SCNNode()
            skull.position.y = 1.3
            skull.addChildNode(Clay.box(0.84, 0.48, 0.58, shell, round: 0.17))
            skull.addChildNode(Clay.box(0.68, 0.29, 0.08, glass, 0, 0, 0.28, round: 0.04))
            for side in [-1.0, 1.0] {
                let eye = SCNNode()
                eye.position = SCNVector3(side * 0.16, 0, 0.33)
                eye.addChildNode(Clay.box(0.13, 0.16, 0.03, glow, round: 0.03))
                skull.addChildNode(eye)
                eyes.append(eye)
                let squint = SCNNode()
                squint.position = SCNVector3(side * 0.16, 0, 0.34)
                for k in [-1.0, 1.0] { squint.addChildNode(Clay.limb([-0.05, -0.05 * k, 0], [0.05, 0.05 * k, 0], 0.017, glow)) }
                squint.isHidden = true
                skull.addChildNode(squint)
                squints.append(squint)
                skull.addChildNode(Clay.node(SCNCylinder(radius: 0.11, height: 0.09), dark, SCNVector3(side * 0.45, 0, 0)))
                skull.childNodes.last?.eulerAngles.z = .pi / 2
            }
            if !monster.isBoss {
                skull.addChildNode(Clay.limb([0, 0.22, 0], [0, 0.42, 0], 0.02, dark))
                skull.addChildNode(Clay.ball(0.065, glow, 0, 0.47, 0))
            }
            add(skull, "skull")
            top = 1.56
        case .ghost:
            let isNeon = world == "city", cloth = Clay.paint(isNeon ? 0xff8fe0 : 0xe6eeff, rough: 0.5, glow: isNeon ? 0.45 : 0.12)
            cloth.transparency = 0.94
            add(Clay.ball(0.56, cloth, 0, 1.0, 0, parts: 44))
            add(Clay.cone(0.66, 0.555, 0.62, cloth, 0, 0.7, 0, parts: 44))
            for i in 0..<9 {
                let a = Double(i) * 2 * .pi / 9
                add(Clay.ball(0.235, cloth, sin(a) * 0.46, 0.36, cos(a) * 0.46, sy: 1.1), "hem")
            }
            for side in [-1.0, 1.0] { add(Clay.ball(0.16, cloth, side * 0.66, 0.84, 0.18, sx: 1.25, sy: 0.75), "fin") }
            top = 1.5
            face(1.02, 0.5, gap: 0.2, size: 0.13, out: 0.07)
        case .golem:
            let rock = Clay.paint(0x6b4d52, rough: 0.95), dark = Clay.paint(0x46333a, rough: 0.95), lava = Clay.paint(0xff7a1f, glow: 1.2)
            func stone(_ r: Double, _ x: Double, _ y: Double, _ z: Double, _ m: SCNMaterial, sx: Double = 1, sy: Double = 1) -> SCNNode { Clay.ball(r, m, x, y, z, sx: sx, sy: sy, parts: 8) }
            for side in [-1.0, 1.0] {
                add(stone(0.24, side * 0.3, 0.2, 0.02, dark, sy: 0.95), "foot")
                let arm = SCNNode()
                arm.position = SCNVector3(side * 0.66, 1.08, 0)
                arm.addChildNode(stone(0.26, 0, 0, 0, rock))
                arm.addChildNode(stone(0.17, side * 0.12, -0.3, 0.06, dark))
                arm.addChildNode(stone(0.29, side * 0.16, -0.6, 0.12, rock))
                arm.addChildNode(Clay.ball(0.13, lava, side * 0.08, -0.17, 0.04, parts: 12))
                add(arm, "arm")
            }
            add(stone(0.66, 0, 0.84, -0.04, rock, sx: 1.05, sy: 0.92))
            add(stone(0.34, -0.3, 1.24, -0.1, dark)); add(stone(0.36, 0.32, 1.2, -0.12, dark))
            for line in [[(-0.42, 0.62), (-0.26, 0.5), (-0.12, 0.56), (0.02, 0.42)], [(0.2, 0.44), (0.34, 0.56), (0.46, 0.52)], [(-0.1, 1.33), (0.02, 1.22), (0.14, 1.3)]] {
                for (a, b) in zip(line, line.dropFirst()) {
                    func z(_ p: (Double, Double)) -> Double { 0.6 * max(0.1, 1 - pow(p.0 / 0.72, 2) - pow((p.1 - 0.84) / 0.66, 2)).squareRoot() }
                    add(Clay.limb([a.0, a.1, z(a) + 0.01], [b.0, b.1, z(b) + 0.01], 0.034, lava), "lava")
                }
            }
            top = 1.5
            face(0.93, 0.58, gap: 0.22, size: 0.12, angry: true)
        case .dragon:
            let red = Clay.paint(0xd23a3a, rough: 0.42), dark = Clay.paint(0x9c1f2e, rough: 0.5), belly = Clay.paint(0xffc56b, rough: 0.6), horn = Clay.paint(0xffe3b0, rough: 0.4)
            add(Clay.ball(0.58, red, 0, 0.66, -0.1, sy: 1.08, parts: 40))
            add(Clay.ball(0.44, belly, 0, 0.6, 0.12, sy: 1.12))
            add(Clay.limb([0, 0.95, 0.05], [0, 1.22, 0.24], 0.25, red))
            let skull = SCNNode()
            skull.position = SCNVector3(0, 1.32, 0.3)
            skull.addChildNode(Clay.ball(0.36, red, sy: 0.88, parts: 40))
            skull.addChildNode(Clay.ball(0.25, red, 0, -0.1, 0.33, sx: 1, sy: 0.72, sz: 1.1))
            for side in [-1.0, 1.0] {
                skull.addChildNode(Clay.ball(0.03, dark, side * 0.09, -0.02, 0.58, parts: 10))
                let h = Clay.cone(0.075, 0.006, 0.36, horn, side * 0.2, 0.36, -0.12)
                h.eulerAngles = SCNVector3(-0.5, 0, -side * 0.35)
                skull.addChildNode(h)
                skull.addChildNode(Clay.cone(0.032, 0.002, 0.09, Clay.paint(0xffffff), side * 0.12, -0.27, 0.47))
                skull.childNodes.last?.eulerAngles.x = .pi
                add(Clay.ball(0.17, dark, side * 0.34, 0.12, 0.2, sy: 0.7, sz: 1.35), "foot")
                add(Clay.limb([side * 0.42, 0.8, 0.2], [side * 0.5, 0.62, 0.42], 0.075, dark))
                let wing = SCNNode()
                wing.position = SCNVector3(side * 0.34, 1.0, -0.34)
                let web = Clay.slab([(0, 0), (side * 0.5, 0.62), (side * 1.25, 0.72), (side * 1.05, 0.28), (side * 0.86, 0.34), (side * 0.7, 0), (side * 0.48, 0.1), (side * 0.3, -0.22)], 0.03, dark)
                wing.addChildNode(web)
                wing.addChildNode(Clay.limb([0, 0, 0], [side * 0.5, 0.63, 0], 0.045, red))
                wing.addChildNode(Clay.limb([side * 0.5, 0.63, 0], [side * 1.25, 0.73, 0], 0.035, red))
                add(wing, "wing")
            }
            add(skull, "skull")
            var parent = body
            for i in 0..<5 {
                let joint = SCNNode()
                joint.position = i == 0 ? SCNVector3(0, 0.36, -0.52) : SCNVector3(0, 0, -0.2)
                joint.addChildNode(Clay.limb([0, 0, 0], [0, 0, -0.2], 0.17 - Double(i) * 0.03, red))
                joint.addChildNode(Clay.cone(0.05, 0.002, 0.14, belly, 0, 0.2 - Double(i) * 0.03, -0.08))
                parent.addChildNode(joint)
                parts["tail", default: []].append(joint)
                parent = joint
            }
            for i in 0..<4 { add(Clay.cone(0.06, 0.002, 0.18, belly, 0, 1.24 - Double(i) * 0.2, -0.42 - Double(min(i, 2)) * 0.12)) }
            top = 1.62
            face(0.06, 0.29, gap: 0.17, size: 0.095, angry: true, on: skull)
            mouth.isHidden = true
        }
    }

    /// 옆모습을 한 바퀴 돌려 만든 매끈한 몸.
    private static func lathe(_ path: UIBezierPath) -> SCNGeometry {
        var side: [SIMD2<Float>] = [], from = CGPoint.zero
        path.cgPath.applyWithBlock { e in
            let p = e.pointee.points
            func walk(_ n: Int, _ f: (CGFloat) -> CGPoint) { for i in 1...n { let q = f(CGFloat(i) / CGFloat(n)); side.append([Float(q.x), Float(q.y)]) } }
            switch e.pointee.type {
            case .moveToPoint: from = p[0]; side.append([Float(from.x), Float(from.y)])
            case .addQuadCurveToPoint:
                let (a, b, c) = (from, p[0], p[1])
                walk(12) { t in let u = 1 - t; return CGPoint(x: u * u * a.x + 2 * u * t * b.x + t * t * c.x, y: u * u * a.y + 2 * u * t * b.y + t * t * c.y) }
                from = c
            case .addCurveToPoint:
                let (a, b, c, d) = (from, p[0], p[1], p[2])
                walk(22) { t in
                    let u = 1 - t, k0 = u * u * u, k1 = 3 * u * u * t, k2 = 3 * u * t * t, k3 = t * t * t
                    return CGPoint(x: k0 * a.x + k1 * b.x + k2 * c.x + k3 * d.x, y: k0 * a.y + k1 * b.y + k2 * c.y + k3 * d.y)
                }
                from = d
            default: break
            }
        }
        let around = 56
        var points: [SCNVector3] = [], normals: [SCNVector3] = [], index: [Int32] = []
        for (i, p) in side.enumerated() {
            let a = side[max(0, i - 1)], b = side[min(side.count - 1, i + 1)], d = simd_normalize(b - a)
            for k in 0...around {
                let w = Float(k) / Float(around) * 2 * .pi
                points.append(SCNVector3(p.x * sin(w), p.y, p.x * cos(w)))
                normals.append(SCNVector3(d.y * sin(w), -d.x, d.y * cos(w)))
            }
        }
        let row = Int32(around + 1)
        for i in 0..<Int32(side.count - 1) {
            for k in 0..<Int32(around) {
                let a = i * row + k, b = a + 1, c = a + row, d = c + 1
                index += [a, b, d, a, d, c]
            }
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: points), SCNGeometrySource(normals: normals)], elements: [SCNGeometryElement(indices: index, primitiveType: .triangles)])
    }

    /// - Parameters:
    ///   - hurt: 맞은 직후 1, 서서히 0.
    ///   - weak: 한 대만 더 맞으면 끝날 때.
    func update(_ t: Double, hurt: Double, squash: Double, weak: Bool) {
        let breath = 0.022 * sin(t * 2.6)
        let s = breath + squash
        body.scale = SCNVector3(1 + s * 0.55, 1 - s, 1 + s * 0.55)
        body.position.y = Float(flies ? 0.2 + 0.09 * sin(t * 2.1) : 0)
        body.eulerAngles.z = Float((weak ? 0.05 * sin(t * 21) * (0.5 + 0.5 * sin(t * 2.3)) : 0) + 0.02 * sin(t * 1.3))
        // 눈
        let isHurt = hurt > 0.25, blink = t.truncatingRemainder(dividingBy: 3.6) < 0.11
        for (i, eye) in eyes.enumerated() {
            eye.isHidden = isHurt
            eye.scale.y = blink ? 0.12 : weak ? 0.7 : 1
            squints[i].isHidden = !isHurt
        }
        let look = 0.03 * sin(t * 0.9)
        for p in pupils { p.position = SCNVector3(-0.018 + look, 0.012 * sin(t * 0.7), 0) }
        if monster.kind != .bird, monster.kind != .dragon { mouth.isHidden = isHurt }
        cry.isHidden = !isHurt
        // 맞은 순간 몸이 하얗게 빛난다. 화면 전체는 번쩍이지 않는다.
        let isBright = hurt > 0.02
        if isBright || isLit {
            for (m, color, power) in glows {
                m.emission.contents = isBright ? UIColor.white : color ?? UIColor.black
                m.emission.intensity = isBright ? CGFloat(hurt * hurt) * 0.4 : power
            }
            isLit = isBright
        }
        move(t)
    }

    private func move(_ t: Double) {
        func each(_ key: String, _ change: (Int, SCNNode) -> Void) { for (i, n) in (parts[key] ?? []).enumerated() { change(i, n) } }
        func side(_ i: Int) -> Double { i % 2 == 0 ? -1 : 1 }
        each("wag") { _, n in n.eulerAngles = SCNVector3(0.1 * sin(t * 2.2), 0, 0.16 * sin(t * 3.1)) }
        each("flame") { i, n in let k = 1 + 0.28 * sin(t * 11 + Double(i) * 1.7); n.scale = SCNVector3(1, k, 1); n.eulerAngles.z = Float(0.16 * sin(t * 7 + Double(i))) }
        each("hat") { _, n in n.eulerAngles = SCNVector3(0.05 * sin(t * 2.1), 0, 0.07 * sin(t * 1.7)) }
        each("arm") { i, n in
            let s = side(i)
            n.eulerAngles = SCNVector3(0.25 * sin(t * 2.4 + Double(i) * .pi), 0, s * 0.1 * sin(t * 2.4 + 0.6))
        }
        each("puff") { _, n in let k = 1 + 0.045 * sin(t * 2.4); n.scale = SCNVector3(k, k, k); n.eulerAngles = SCNVector3(0.06 * sin(t * 1.4), 0.08 * sin(t * 1.1), 0) }
        each("fin") { i, n in n.eulerAngles = SCNVector3(0, side(i) * 0.5 * sin(t * 9), side(i) * 0.2 * sin(t * 4)) }
        for k in 0..<4 {
            each("leg\(k)") { i, n in
                let w = sin(t * 2.6 + Double(i) * 0.8 - Double(k) * 0.9)
                n.eulerAngles = SCNVector3([0.72, -0.2, -0.42, -0.5][k] + 0.13 * w, 0.16 * w, 0)
            }
        }
        each("wing") { i, n in
            let isBird = monster.kind == .bird, w = sin(t * (isBird ? 10 : 3.4))
            n.eulerAngles = SCNVector3(0, side(i) * (isBird ? 0.1 : 0.35 + 0.25 * w), side(i) * (isBird ? 0.65 * w : -0.05 + 0.16 * w))
        }
        each("cloud") { i, n in let k = 1 + 0.04 * sin(t * 1.9 + Double(i) * 1.3); n.scale = SCNVector3(k, k, k) }
        each("bolt") { i, n in let u = (t + Double(i) * 0.43).truncatingRemainder(dividingBy: 1.3); n.opacity = u < 0.75 ? 1 : 0.15; n.scale = SCNVector3(1, u < 0.12 ? 0.5 + u * 4.2 : 1, 1) }
        each("lamp") { i, n in n.opacity = (t * 2 + Double(i)).truncatingRemainder(dividingBy: 3) < 1 ? 1 : 0.25 }
        each("skull") { _, n in n.eulerAngles = SCNVector3(0.05 * sin(t * 1.8), 0.16 * sin(t * 0.9), 0.03 * sin(t * 1.3)) }
        each("hem") { i, n in n.position.y = Float(0.34 + 0.06 * sin(t * 3.4 + Double(i) * 1.4)) }
        each("lava") { i, n in n.opacity = CGFloat(0.75 + 0.25 * sin(t * 3 + Double(i))) }
        each("tail") { i, n in n.eulerAngles = SCNVector3(i == 0 ? 0.18 : -0.1, 0.24 * sin(t * 2.2 - Double(i) * 0.7), 0) }
    }
}
