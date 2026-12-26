import SwiftUI

/// 에어플레이나 케이블로 이은 티비. 티비에는 넓은 화면을 따로 그리고, 아이폰은 리모컨이 된다.
/// 개수와 휴식은 그대로 `LiveWorkout`이 갖고 있어서, 운동하다가 잇거나 끊어도 이어진다.
final class TV: ObservableObject {
    /// 티비 화면의 크기. 이어져 있지 않으면 없다.
    @Published private(set) var size: CGSize?
    private(set) var scale: CGFloat = 1
    /// 아이폰에서 고르고 있는 몬스터 대결의 스테이지.
    @Published var stage: Int?
    /// 끄면 아이폰 화면이 그대로 티비에 비친다.
    @Published var isWanted: Bool { didSet { UserDefaults.standard.set(!isWanted, forKey: "plainTV") } }

    var isOn: Bool { size != nil }

    /// 다시 이을 때 새 화면이 먼저 생기고 옛 화면이 나중에 사라지기도 한다. 마지막으로 생긴 화면만 믿는다.
    private var screen: UUID?

    init() { isWanted = !UserDefaults.standard.bool(forKey: "plainTV") }

    func attach(_ screen: UUID, _ size: CGSize, _ scale: CGFloat) {
        guard size.width > 0 else { return }
        self.screen = screen
        self.scale = scale
        if self.size != size { self.size = size }
    }

    func detach(_ screen: UUID) {
        guard self.screen == screen else { return }
        self.screen = nil
        size = nil
    }
}

extension View {
    /// 티비가 이어지면 티비에 `screen`을 그린다. iOS 27보다 낮으면 아이폰 화면이 그대로 비친다.
    @ViewBuilder func onTV<Screen: View>(_ tv: TV, @ViewBuilder screen: @escaping () -> Screen) -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27, *) { modifier(TVOutput(tv: tv, screen: screen)) } else { self }
        #else
        self
        #endif
    }
}

#if compiler(>=6.4)
@available(iOS 27, *)
private struct TVOutput<Screen: View>: ViewModifier {
    @ObservedObject var tv: TV
    let screen: () -> Screen

    func body(content: Content) -> some View {
        content.sceneAccessory { ExternalNonInteractiveAccessory(isEnabled: $tv.isWanted) { screen() } }
    }
}
#endif

/// 티비 화면은 1280×720에 그렸다. 어느 티비에서도 같은 비율로 키운다.
/// 3미터 떨어져 보므로 글자는 20 아래로 쓰지 않고, 가장자리 60과 44 안쪽에만 놓는다.
private var tvUnit: CGFloat = 1.5

func u(_ value: CGFloat) -> CGFloat { value * tvUnit }

extension View {
    func big(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> some View { font(.system(size: u(size), weight: weight)) }
}

struct TVView: View {
    @EnvironmentObject private var tv: TV
    @Environment(\.displayScale) private var scale
    @State private var id = UUID()

    var body: some View {
        GeometryReader { area in
            let width = min(area.size.width, area.size.height * 16 / 9), size = CGSize(width: width, height: width * 9 / 16)
            let _ = tvUnit = max(0.1, width / 1280)
            Themed { TVScreen() }
                .frame(width: size.width, height: size.height)
                .clipped()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear { tv.attach(id, size, scale) }
                .onChange(of: size) { tv.attach(id, size, scale) }
                .onDisappear { tv.detach(id) }
        }
        .background(.black)
        .ignoresSafeArea()
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(.large)
        // 아이폰의 화면 읽기가 티비의 글자까지 읽지 않게 한다. 같은 내용이 리모컨에 있다.
        .accessibilityHidden(true)
    }
}

private struct TVScreen: View {
    @EnvironmentObject private var live: LiveWorkout
    @EnvironmentObject private var web: WebGame
    @EnvironmentObject private var tv: TV
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            theme.base
            if web.web != nil {
                WebGameView(game: web)
            } else {
                screen
                if live.stage == .running, let flow = live.flow, flow.isActive || flow.isResting { notes(flow) }
            }
        }
    }

    @ViewBuilder private var screen: some View {
        switch live.stage {
        case .none: if let stage = tv.stage { TVStages(stage: Game.stages[stage]) } else { TVHome() }
        case .connecting: TVReady()
        case .running:
            if let flow = live.flow {
                switch flow.phase {
                case .ready: TVReady()
                case .active, .resting: if Game.stage(flow.plan) != nil { TVBattle() } else if flow.isResting { TVRest() } else { TVLive() }
                case .finished: ProgressView().controlSize(.extraLarge).tint(.white)
                }
            }
        case .done: TVDone()
        }
    }

    private func notes(_ flow: WorkoutFlow) -> some View {
        ZStack {
            if flow.isPaused {
                Text("잠시 멈췄어요").big(40, .heavy).foregroundStyle(Color(0x10244f))
                    .padding(.horizontal, u(44)).padding(.vertical, u(18))
                    .background(.white, in: RoundedRectangle(cornerRadius: u(30)))
                    .shadow(color: .black.opacity(0.5), radius: u(20), y: u(10))
                    .offset(x: u(180), y: u(-150))
            }
            if live.isLost {
                Text("워치 소식을 기다리는 중이에요").big(24).foregroundStyle(Color(0xffd08a))
                    .padding(.horizontal, u(22)).padding(.vertical, u(12))
                    .background(Color(0x3d2a08), in: RoundedRectangle(cornerRadius: u(20)))
                    .padding(.trailing, u(60)).padding(.bottom, u(150))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
    }
}

// MARK: 풍경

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
    private static let far = 1.6

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: isStill && !isLive)) { timeline in
            Canvas(opaque: true) { context, size in
                var pen = Pen(g: context)
                let k = size.width / 1280
                pen.g.scaleBy(x: k, y: k)
                paint(pen, k, timeline.date)
            }
        }
        .grayscale(isPaused ? 1 : 0)
        .brightness(isPaused ? -0.18 : 0)
        .overlay {
            LinearGradient(stops: [.init(color: theme.base.opacity(0.86), location: 0), .init(color: theme.base.opacity(0.72), location: 0.26), .init(color: theme.base.opacity(0), location: 0.52)],
                           startPoint: .leading, endPoint: .trailing)
            theme.base.opacity(veil)
        }
        .accessibilityHidden(true)
    }

    private var isLive: Bool {
        switch cast {
        case .climb, .battle: return true
        case .none, .lineup: return false
        }
    }

    private func far(_ pen: Pen, _ draw: (Pen) -> Void) {
        var pen = pen
        pen.g.scaleBy(x: Self.far, y: Self.far)
        pen.g.translateBy(x: 260, y: -100)
        pen.tiled(-260...540, draw)
    }

    /// 앞쪽. `left`는 352짜리 그림의 왼쪽 끝이 놓일 자리(1280 기준)다.
    private func near(_ pen: Pen, _ z: Double, _ left: Double, _ draw: (Pen, ClosedRange<Double>) -> Void) {
        var pen = pen
        pen.g.translateBy(x: left, y: 0)
        pen.g.scaleBy(x: z, y: z)
        draw(pen, -left / z...(1280 - left) / z)
    }

    private func paint(_ pen: Pen, _ k: Double, _ now: Date) {
        let t = isStill ? 1 : now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
        switch cast {
        case .none:
            far(pen) { theme.back($0, theme.menu, t, t * 0.12) }
        case .climb(let climb):
            let z = 2.6
            climb.isStill = isStill
            climb.stage = CGRect(x: 0, y: 0, width: Pen.width * z, height: 588)
            climb.advance(now)
            far(pen) { climb.drawFar($0, theme) }
            near(pen, z, 385) { pen, wide in
                climb.drawBack(pen, theme, width: Pen.width * z, wide: wide)
                climb.drawPerson(pen, theme, width: Pen.width * z)
            }
        case .battle(let battle, let level):
            let z = 2.4
            battle.isStill = isStill
            battle.level = level
            battle.stage = CGRect(x: 0, y: 0, width: Pen.width * z, height: 562)
            battle.advance(now)
            far(pen) { theme.back($0, theme.battle, t, t * 0.1) }
            near(pen, z, 400) { battle.draw($0, theme, width: Pen.width * z, wide: $1) }
        case .lineup(let stage, let level):
            far(pen) { theme.back($0, theme.battle, t, 0) }
            let z = stage.monsters.count > 3 ? 1.45 : 1.9, floor = 560 / z
            near(pen, z, 0) { pen, wide in
                pen.tiled(wide) { theme.arena($0, floor + 4, t) }
                let size = 128.0
                pen.moved((stage.monsters.count > 3 ? 545 : 585) / z, floor - size * 0.967 + size / 2) {
                    Figure.draw($0, theme, squat: (1 - cos(t * 2 * .pi / 2.8)) / 2, arms: 0, size: size, raised: true, level: level, time: t)
                }
                let count = stage.monsters.count, step = count > 3 ? 143.0 : count > 2 ? 185 : 235
                for (i, monster) in stage.monsters.enumerated() {
                    pen.moved((1120 - Double(count - 1 - i) * step) / z, floor) { monster.draw($0, theme.id, t + Double(i), scale: monster.isBoss ? 1.3 : 1) }
                }
            }
        }
    }
}
