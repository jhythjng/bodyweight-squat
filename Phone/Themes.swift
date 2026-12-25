import SwiftUI

/// 한 테마의 색과 그림. 메뉴, 운동, 휴식이 모두 이것만 보고 그린다.
struct Theme: Identifiable, Equatable {
    var id: String
    var name: String
    /// 강조 색 위의 글자.
    var onAccent: Color
    var card: Color
    var control: Color
    var base: Color
    var quiet: Color
    var tab: Color
    var shirt: Color
    var sleeve: Color
    var puff: Color
    var star: Color
    /// 메뉴 뒤에 깔리는 풍경의 진행 정도.
    var menu: Double
    /// 설정의 미리보기 풍경.
    var preview: Double
    /// 원형 그래프의 색. 흰색에서 시작해 빨강으로 끝난다.
    var ring: [(Double, UInt32)]
    /// 진행에 따라 바뀌는 하늘 색. 위, 가운데, 아래.
    var sky: [[UInt32]]
    var restSky: [(Double, UInt32)]

    var accent: Color { .accent(id) }

    static func == (a: Theme, b: Theme) -> Bool { a.id == b.id }

    static func of(_ id: String) -> Theme { (all + [fire, game]).first { $0.id == id } ?? all[0] }

    var ringGradient: Gradient { Gradient(stops: ring.map { .init(color: Color($0.1), location: $0.0) }) }

    func ringColor(_ p: Double) -> Color {
        let i = max(1, ring.firstIndex { $0.0 >= p } ?? ring.count - 1), a = ring[i - 1], b = ring[i]
        return Self.mix(a.1, b.1, unit((p - a.0) / (b.0 - a.0)))
    }

    /// 물은 차오르고, 나머지는 발판을 딛고 올라간다.
    var floats: Bool { id == "water" }

    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func part(_ shift: UInt32) -> Double {
            let x = Double(a >> shift & 255), y = Double(b >> shift & 255)
            return (x + (y - x) * t) / 255
        }
        return Color(red: part(16), green: part(8), blue: part(0))
    }

    /// 손쉬운 사용에서 대비 증가나 투명도 줄이기를 켰을 때의 색.
    func adapted(strong: Bool, solid: Bool) -> Theme {
        var theme = self
        if strong { theme.quiet = .white }
        if strong || solid {
            theme.card = Color(cardHex)
            theme.tab = Color(tabHex)
        }
        return theme
    }

    private var cardHex: UInt32 { ["water": 0x05303f, "wood": 0x0f2a1f, "city": 0x1a1140, "fire": 0x35151b][id] ?? 0x10234a }
    private var tabHex: UInt32 { ["water": 0x08394a, "wood": 0x143526, "city": 0x22174f, "fire": 0x421c22][id] ?? 0x132850 }

    /// 게임의 마지막 세계. 설정에서는 고르지 않는다.
    static let fire: Theme = {
        var theme = all[0]
        theme.id = "fire"
        theme.name = "화산"
        theme.onAccent = Color(0x2a0e00)
        theme.card = Color(0x35151b, 0.92)
        theme.control = Color(0x5c2a2e)
        theme.base = Color(0x16070a)
        theme.quiet = Color(0xdcb4a8)
        theme.tab = Color(0x421c22, 0.95)
        theme.star = Color(0xffe066)
        theme.menu = 0.5
        theme.sky = [[0x1c0a14, 0x5a1c22, 0xb0402a], [0x1c0a14, 0x5a1c22, 0xb0402a]]
        return theme
    }()

    /// 게임을 고르는 화면. 스키 화면과 같은 남색에 노란 단추다.
    static let game: Theme = {
        var theme = all[0]
        theme.id = "game"
        theme.name = "게임"
        theme.card = Color(0x1b3161)
        theme.control = Color(0x2a4580)
        theme.base = Color(0x0e2148)
        theme.quiet = Color(0xb9c8e6)
        theme.tab = Color(0x1d3a72, 0.95)
        return theme
    }()

    static let all = [
        Theme(id: "sky", name: "하늘", onAccent: Color(0x241500), card: Color(0x10234a, 0.91), control: Color(0x1f3a6e),
              base: Color(0x081228), quiet: Color(0xa9b8d6), tab: Color(0x132850, 0.95), shirt: Color(0xff7f32),
              sleeve: Color(0xe96a1f), puff: .white, star: Color(0xffe066), menu: 0.34, preview: 0.6,
              ring: [(0, 0xffffff), (0.06, 0xe8f7ff), (0.16, 0x60cdff), (0.28, 0x2878ff), (0.4, 0x12c8c8), (0.51, 0x30d260),
                     (0.62, 0xaae434), (0.71, 0xffdc1e), (0.81, 0xff921c), (0.91, 0xf6342e), (1, 0xde103e)],
              sky: [[0x1b60b2, 0x3e8fd9, 0x86c4ee], [0x164296, 0x3074ce, 0x80b2e8], [0x262468, 0x86468c, 0xf0885c], [0x040514, 0x11113a, 0x3e2a74]],
              restSky: [(0, 0x0e1740), (0.42, 0x3a4488), (0.74, 0x9a72b4), (1, 0xffb9a2)]),
        Theme(id: "water", name: "물", onAccent: Color(0x00221f), card: Color(0x05303f, 0.92), control: Color(0x0d4d60),
              base: Color(0x03161f), quiet: Color(0x9cc4cc), tab: Color(0x08394a, 0.95), shirt: Color(0xff7d66),
              sleeve: Color(0xe5604a), puff: Color(0xc9f6ff), star: Color(0x8ffcf0), menu: 0.6, preview: 0.42,
              ring: [(0, 0xffffff), (0.07, 0xdffcff), (0.18, 0x78e8f0), (0.31, 0x18c8d6), (0.44, 0x1e86f2), (0.56, 0x5860f6),
                     (0.68, 0xa05cf0), (0.79, 0xf268be), (0.9, 0xff5c74), (1, 0xec1e3a)],
              sky: [[0x061834, 0x0a3c60, 0x1e7a96], [0x082244, 0x0e547a, 0x3896ac], [0x0a2a56, 0x14648e, 0x60bac4], [0x0c3264, 0x1c7ca6, 0x82d2d4]],
              restSky: [(0, 0x141d3d), (0.45, 0x3d4677), (0.75, 0xa86f8c), (1, 0xffb491)]),
        Theme(id: "wood", name: "숲", onAccent: Color(0x132200), card: Color(0x0f2a1f, 0.92), control: Color(0x1f4836),
              base: Color(0x06130d), quiet: Color(0xa6c4b2), tab: Color(0x143526, 0.95), shirt: Color(0xff6f4a),
              sleeve: Color(0xe0532f), puff: Color(0xd6f5b0), star: Color(0xf4ff9a), menu: 0.2, preview: 0.12,
              ring: [(0, 0xffffff), (0.07, 0xf4ffdc), (0.18, 0xccf270), (0.31, 0x68d454), (0.44, 0x12a868), (0.55, 0x80c840),
                     (0.65, 0xe8da36), (0.75, 0xffbe2c), (0.84, 0xff8628), (0.92, 0xf0462c), (1, 0xd01a38)],
              sky: [[0x12423e, 0x347c5c, 0x96c48a], [0x0e3a30, 0x246c48, 0x70a85c], [0x3a2c28, 0x9e6234, 0xeeb25c], [0x050c1c, 0x0c222e, 0x1a443e]],
              restSky: [(0, 0x06181c), (0.42, 0x12403c), (0.76, 0x4d8450), (1, 0xe8c06c)]),
        Theme(id: "city", name: "네온 도시", onAccent: Color(0x2a0020), card: Color(0x1a1140, 0.92), control: Color(0x33246a),
              base: Color(0x0a0520), quiet: Color(0xb9aede), tab: Color(0x22174f, 0.95), shirt: Color(0x2fd8f5),
              sleeve: Color(0x1fb0d0), puff: Color(0x7ef0ff), star: Color(0xff9ae4), menu: 0.14, preview: 0.1,
              ring: [(0, 0xffffff), (0.07, 0xe2f8ff), (0.18, 0x4ce4ff), (0.31, 0x2e80ff), (0.44, 0x6850ff), (0.56, 0xae4cff),
                     (0.68, 0xfa50dc), (0.79, 0xff5496), (0.9, 0xff3a52), (1, 0xe40e30)],
              sky: [[0x221454, 0x7c3088, 0xff7e78], [0x120c3a, 0x461e7c, 0xce469c], [0x080a28, 0x1c1c68, 0x5c3cbe], [0x030514, 0x08183a, 0x12546e]],
              restSky: [(0, 0x080622), (0.42, 0x25145e), (0.76, 0x7c2f98), (1, 0xff74b4)]),
    ]
}
