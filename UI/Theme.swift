import SwiftUI

extension Color {
    init(_ hex: UInt32, _ opacity: Double = 1) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
                  blue: Double(hex & 255) / 255, opacity: opacity)
    }

    static let quiet = Color(red: 0.6, green: 0.6, blue: 0.62)
    static let zones = [Color(0x5b9dff), Color(0x3fd0d4), Color(0x4cd964), Color(0xffb02e), Color(0xff4f5e)]

    /// 테마의 강조 색. 폰과 워치가 같이 쓴다.
    static func accent(_ theme: String) -> Color {
        switch theme {
        case "water": return Color(0x45e6d4)
        case "wood": return Color(0xb9e65c)
        case "city": return Color(0xff7ad6)
        case "fire": return Color(0xffa24a)
        default: return Color(0xffc44d)
        }
    }
}

/// 앉은 사람 그림. 24×24 칸에 그린 선이다.
struct SquatIcon: View {
    var size: CGFloat
    var color = Color.white

    var body: some View {
        Canvas { context, area in
            let k = area.width / 24
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
            var lines = Path()
            lines.addLines([point(10, 9), point(7, 15), point(14, 16.5), point(12, 22), point(15, 22)])
            lines.move(to: point(10, 9.5))
            lines.addLine(to: point(19, 10))
            context.stroke(lines, with: .color(color), style: StrokeStyle(lineWidth: 2.6 * k, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: 8.6 * k, y: 1.6 * k, width: 4.8 * k, height: 4.8 * k)), with: .color(color))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
