import SwiftUI
import UIKit

/// 시안은 352×800 화면에 그렸다. 어느 아이폰에서도 한 화면에 들어가게 같은 비율로 키우거나 줄인다.
let screenScale: CGFloat = {
    let size = UIScreen.main.bounds.size
    return min(size.width / 352, size.height / 800)
}()

func px(_ value: CGFloat) -> CGFloat { value * screenScale }

private struct ThemeKey: EnvironmentKey { static let defaultValue = Theme.all[0] }

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension View {
    func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        font(.system(size: px(size), weight: weight))
    }

    func card(_ horizontal: CGFloat = 18, _ vertical: CGFloat = 17) -> some View { modifier(CardLook(h: horizontal, v: vertical)) }
}

private struct CardLook: ViewModifier {
    @Environment(\.theme) private var theme
    let h, v: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, px(h))
            .padding(.vertical, px(v))
            .frame(maxWidth: .infinity)
            .background(theme.card, in: RoundedRectangle(cornerRadius: px(26)))
    }
}

/// 누르면 살짝 줄었다가 통통 돌아온다.
struct Springy: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var isStill

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !isStill ? 0.92 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.45), value: configuration.isPressed)
    }
}

/// 화면 아래의 넓은 버튼.
struct WideButton: View {
    enum Kind { case accent, plain, white }

    @Environment(\.theme) private var theme
    let title: String
    var kind = Kind.accent
    let action: () -> Void

    init(_ title: String, _ kind: Kind = .accent, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .text(19, kind == .plain ? .semibold : .bold)
                .foregroundStyle(kind == .accent ? theme.onAccent : kind == .plain ? .white : .black)
                .frame(maxWidth: .infinity)
                .frame(height: px(62))
                .background(kind == .accent ? theme.accent : kind == .plain ? theme.control : .white, in: Capsule())
        }
        .buttonStyle(Springy())
    }
}

struct RoundButton: View {
    @Environment(\.theme) private var theme
    let symbol: String
    let label: String
    var isDark = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .text(17, .semibold)
                .frame(width: px(44), height: px(44))
                .background(isDark ? .black.opacity(0.42) : theme.control, in: Circle())
        }
        .buttonStyle(Springy())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

/// 이름, −, 값, + 한 줄.
struct StepRow: View {
    let title: String
    @Binding var value: Int
    let step: Int
    let range: ClosedRange<Int>
    let show: (Int) -> String

    var body: some View {
        HStack(spacing: px(4)) {
            Text(title).text(16)
            Spacer()
            RoundButton(symbol: "minus", label: "\(title) 줄이기") { value = max(range.lowerBound, value - step) }
            Text(show(value)).text(16, .semibold).monospacedDigit().frame(minWidth: px(72))
            RoundButton(symbol: "plus", label: "\(title) 늘리기") { value = min(range.upperBound, value + step) }
        }
        .frame(height: px(56))
    }
}

struct RowLine: View {
    var body: some View { Rectangle().fill(.white.opacity(0.09)).frame(height: 1) }
}

/// 여러 개 중 하나를 고르는 막대.
struct Segments<Value: Hashable>: View {
    @Environment(\.theme) private var theme
    let choices: [(Value, String)]
    @Binding var value: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.0) { choice, name in
                Button { value = choice } label: {
                    Text(name)
                        .text(15, .semibold)
                        .foregroundStyle(choice == value ? .black : theme.quiet)
                        .frame(maxWidth: .infinity)
                        .frame(height: px(44))
                        .background(choice == value ? .white : .clear, in: Capsule())
                }
                .buttonStyle(Springy())
                .accessibilityAddTraits(choice == value ? .isSelected : [])
            }
        }
        .padding(px(3))
        .background(theme.card, in: Capsule())
    }
}

/// 가운데 글자가 있는 둥근 진행 표시.
struct ProgressRing<Content: View>: View {
    @Environment(\.theme) private var theme
    let part: Double
    let size: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        let width = px(size) * 0.09
        ZStack {
            Circle().stroke(.white.opacity(0.12), lineWidth: width)
            if part > 0 {
                Circle().trim(from: 0, to: min(1, part))
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: width, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            content()
        }
        .padding(width / 2 + px(size) * 0.015)
        .frame(width: px(size), height: px(size))
    }
}

struct BackTitle: View {
    @Environment(\.theme) private var theme
    let title: String
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackButton(action: back)
            Text(title).text(32, .bold).accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct BackButton: View {
    @Environment(\.theme) private var theme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: px(4)) {
                Image(systemName: "chevron.left")
                Text("뒤로")
            }
            .text(15, .semibold)
            .foregroundStyle(theme.accent)
            .frame(height: px(40))
        }
        .buttonStyle(Springy())
    }
}

func grouped(_ number: Int) -> String { number.formatted(.number.locale(Locale(identifier: "ko_KR"))) }
