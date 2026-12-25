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
        modifier(ScaledText(size: size, weight: weight))
    }

    /// 값이 바뀔 때 손끝에 가볍게 알린다.
    func ticks<Value: Equatable>(_ value: Value) -> some View { sensoryFeedback(.selection, trigger: value) }

    func card(_ horizontal: CGFloat = 18, _ vertical: CGFloat = 17) -> some View { modifier(CardLook(h: horizontal, v: vertical)) }
}

/// 설정 앱에서 고른 글자 크기를 따른다. 이미 큰 숫자는 덜 키우고, 작은 아이폰에서도 12포인트보다 작아지지 않는다.
private struct ScaledText: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    let size: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        let share: CGFloat = size >= 30 ? 0.3 : size >= 20 ? 0.6 : 1
        content.font(.system(size: max(12, px(size)) * (1 + (typeSize.factor - 1) * share), weight: weight))
    }
}

extension DynamicTypeSize {
    /// 기본 크기를 1로 본 본문 글자의 배율.
    var factor: CGFloat {
        switch self {
        case .xSmall: return 0.88
        case .small: return 0.92
        case .medium: return 0.96
        case .large: return 1
        case .xLarge: return 1.12
        case .xxLarge: return 1.24
        case .xxxLarge: return 1.35
        case .accessibility1: return 1.65
        default: return 2
        }
    }
}

/// 기본 글자 크기에서는 한 화면에 그대로 담고, 글자를 키웠을 때만 넘길 수 있게 한다.
struct OnePage<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        if typeSize > .large {
            GeometryReader { area in
                ScrollView {
                    content().frame(minHeight: area.size.height)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        } else {
            content()
        }
    }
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
                .frame(minHeight: px(62))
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
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: px(44), height: px(44))
                .background(isDark ? .black.opacity(0.5) : theme.control, in: Circle())
                // 작은 아이폰에서도 누르는 자리는 44포인트를 지킨다.
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(Springy())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }
}

/// 이름, −, 값, + 한 줄.
struct StepRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    @Binding var value: Int
    let step: Int
    let range: ClosedRange<Int>
    let show: (Int) -> String

    var body: some View {
        let isTall = typeSize.isAccessibilitySize
        let layout = isTall ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: px(4)))
        layout {
            Text(title).text(16)
            if !isTall { Spacer() }
            HStack(spacing: px(4)) {
                RoundButton(symbol: "minus", label: "\(title) 줄이기") { change(-step) }
                Text(show(value)).text(16, .semibold).monospacedDigit().frame(minWidth: px(72))
                RoundButton(symbol: "plus", label: "\(title) 늘리기") { change(step) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: px(56), alignment: .leading)
        .ticks(value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(show(value))
        .accessibilityAdjustableAction { change($0 == .increment ? step : -step) }
    }

    private func change(_ by: Int) { value = min(range.upperBound, max(range.lowerBound, value + by)) }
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
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(choice == value ? .black : theme.quiet)
                        .frame(maxWidth: .infinity)
                        .frame(height: max(44, px(44)))
                        .background(choice == value ? .white : .clear, in: Capsule())
                }
                .buttonStyle(Springy())
                .accessibilityAddTraits(choice == value ? .isSelected : [])
            }
        }
        .padding(px(3))
        .background(theme.card, in: Capsule())
        .ticks(value)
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
            content().dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .accessibilityElement(children: .combine)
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
            .frame(minWidth: 44, minHeight: max(44, px(40)), alignment: .leading)
        }
        .buttonStyle(Springy())
        .accessibilityLabel("뒤로")
    }
}

func grouped(_ number: Int) -> String { number.formatted(.number.locale(Locale(identifier: "ko_KR"))) }
