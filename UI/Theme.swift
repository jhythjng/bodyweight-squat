import SwiftUI

extension Color {
    static let squat = Color(red: 0.39, green: 0.82, blue: 1)
    static let action = Color(red: 0.18, green: 0.36, blue: 1)
    static let clock = Color(red: 1, green: 0.84, blue: 0.04)
    static let heart = Color(red: 1, green: 0.27, blue: 0.23)
    static let card = Color(red: 0.11, green: 0.11, blue: 0.118)
    /// 카드 위 그림의 동그라미
    static let badge = Color(red: 0.08, green: 0.157, blue: 0.227)
    static let track = Color(red: 0.09, green: 0.208, blue: 0.29)
    static let quiet = Color(red: 0.6, green: 0.6, blue: 0.62)

    static let zones = [
        Color(red: 0.29, green: 0.64, blue: 1),
        Color(red: 0.25, green: 0.78, blue: 0.88),
        Color(red: 0.19, green: 0.82, blue: 0.35),
        Color(red: 1, green: 0.62, blue: 0.04),
        Color(red: 1, green: 0.22, blue: 0.37),
    ]
}

/// 앉은 사람 그림. 24×24 칸에 그린 선이다.
struct SquatIcon: View {
    var size: CGFloat
    var color = Color.squat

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
