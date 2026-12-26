import SwiftUI

/// 에어플레이나 케이블로 이은 티비. 티비에는 넓은 화면을 따로 그리고, 아이폰은 리모컨이 된다.
/// 개수와 휴식은 그대로 `LiveWorkout`이 갖고 있어서, 운동하다가 잇거나 끊어도 이어진다.
final class TV: ObservableObject {
    /// 티비 화면의 크기. 이어져 있지 않으면 없다.
    @Published private(set) var size: CGSize?
    @Published private(set) var scale: CGFloat = 1
    /// 아이폰에서 고르고 있는 몬스터 대결의 스테이지.
    @Published var stage: Int?
    /// 끄면 아이폰 화면이 그대로 티비에 비친다.
    @Published var isWanted: Bool { didSet { UserDefaults.standard.set(!isWanted, forKey: "plainTV") } }

    var isOn: Bool { size != nil }

    /// 티비가 실제로 보여 주는 점의 수.
    var dots: CGSize? { size.map { CGSize(width: $0.width * scale, height: $0.height * scale) } }

    /// 다시 이을 때 새 화면이 먼저 생기고 옛 화면이 나중에 사라지기도 한다. 마지막으로 생긴 화면만 믿는다.
    private var screen: UUID?

    init() { isWanted = !UserDefaults.standard.bool(forKey: "plainTV") }

    func attach(_ screen: UUID, _ size: CGSize, _ scale: CGFloat) {
        guard size.width > 0 else { return }
        self.screen = screen
        if self.scale != scale { self.scale = scale }
        if self.size != size { self.size = size }
    }

    func detach(_ screen: UUID) {
        guard self.screen == screen else { return }
        self.screen = nil
        // 무선으로 이으면 잠깐 끊겼다 바로 돌아오기도 한다. 그때마다 화면을 다시 만들면 깜박이므로 조금 기다린다.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self, self.screen == nil else { return }
            size = nil
        }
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
        .background(Probe())
        .ignoresSafeArea()
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(.large)
        // 아이폰의 화면 읽기가 티비의 글자까지 읽지 않게 한다. 같은 내용이 리모컨에 있다.
        .accessibilityHidden(true)
    }
}

/// 티비가 낼 수 있는 가장 선명한 크기로 바꾸고, 화면이 얼마나 매끄러운지 적어 둔다.
private struct Probe: UIViewRepresentable {
    final class Eye: UIView {
        private var link: CADisplayLink?
        /// 한 번 되돌렸으면 다시 바꾸지 않는다. 바꿨다 되돌리기를 되풀이하면 화면이 깜박인다.
        private static var isRefused = false
        private var last = 0.0, since = 0.0, count = 0, late = 0

        override func didMoveToWindow() {
            super.didMoveToWindow()
            link?.invalidate()
            link = nil
            guard let screen = window?.windowScene?.screen, screen != UIScreen.main else { return }
            sharpen(screen)
            TV.speed = screen.maximumFramesPerSecond > 0 ? screen.maximumFramesPerSecond : 60
            link = screen.displayLink(withTarget: self, selector: #selector(tick))
            link?.add(to: .main, forMode: .common)
        }

        /// 4K 티비여도 처음에는 작은 크기로 이어지기도 한다.
        private func sharpen(_ screen: UIScreen) {
            // 가장자리를 줄여 맞추면 흐려진다. 글자는 이미 가장자리에서 떨어져 있다.
            screen.overscanCompensation = .none
            let old = screen.currentMode
            guard !Self.isRefused, let best = screen.availableModes.filter({ $0.size.width <= 3840 }).max(by: { $0.size.width < $1.size.width }),
                  best.size.width > old?.size.width ?? 0 else { return }
            screen.currentMode = best
            // 선명해도 움직임이 끊기는 크기면 되돌린다.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                guard screen.maximumFramesPerSecond < 50, let old else { return }
                Self.isRefused = true
                screen.currentMode = old
            }
        }

        /// 10초마다 티비의 크기와 1초에 바뀐 횟수를 최근 것만 남긴다. 끊긴다고 할 때 꺼내 본다.
        @objc private func tick(_ link: CADisplayLink) {
            let now = CACurrentMediaTime()
            if last == 0, let screen = window?.windowScene?.screen { TV.meet(screen, link.duration) }
            if last > 0, now - last > 0.034 { late += 1 }
            last = now
            count += 1
            if since == 0 { since = now; count = 0; late = 0 }
            guard now - since > 10, let screen = window?.windowScene?.screen else { return }
            let size = screen.currentMode?.size ?? .zero
            let power = ProcessInfo.processInfo
            TV.note("\(Int(size.width))x\(Int(size.height)) \(screen.scale) \(Int((Double(count) / (now - since)).rounded()))/\(screen.maximumFramesPerSecond) late \(late) heat \(power.thermalState.rawValue)\(power.isLowPowerModeEnabled ? " low" : "")")
            since = now; count = 0; late = 0
        }
    }

    func makeUIView(context: Context) -> Eye {
        let eye = Eye()
        eye.isUserInteractionEnabled = false
        return eye
    }

    func updateUIView(_ view: Eye, context: Context) {}
    static func dismantleUIView(_ view: Eye, coordinator: ()) { view.removeFromSuperview() }
}

extension TV {
    /// 티비가 1초에 바뀌는 횟수.
    fileprivate(set) static var speed = 60
    /// 1초에 60번 바뀌면서 120번이라고 알려 주는 티비인지.
    static var isUneven = false
    private static var name = ""

    /// 전에 이은 티비면 그때 매끄러웠던 방식을 쓰고, 처음이면 알려 준 값으로 짐작한다.
    fileprivate static func meet(_ screen: UIScreen, _ duration: Double) {
        let size = screen.currentMode?.size ?? .zero
        name = "tvUneven \(Int(size.width))x\(Int(size.height)) \(screen.maximumFramesPerSecond) \(Int((duration * 1000).rounded()))"
        isUneven = UserDefaults.standard.object(forKey: name) as? Bool ?? (duration > 0 && duration < 0.011 && screen.maximumFramesPerSecond <= 60)
        note("meet \(name) \(isUneven)")
    }

    static func remember(_ isFollowing: Bool) {
        isUneven = isFollowing
        if !name.isEmpty { UserDefaults.standard.set(isFollowing, forKey: name) }
    }

    static func note(_ line: String) {
        let old = UserDefaults.standard.stringArray(forKey: "tvPace") ?? []
        let all: [String] = old.suffix(119) + ["\(Date().formatted(.iso8601)) \(line)"]
        UserDefaults.standard.set(all, forKey: "tvPace")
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
                if let stage = duelling {
                    TVDuel(theme: Theme.of(stage.world.id), duel: live.duel, veil: isReady ? 0.45 : live.stage == .done ? 0.2 : live.flow?.isPaused == true ? 0.35 : 0, isLineup: live.stage == .none)
                }
                screen
                if live.stage == .running, let flow = live.flow, flow.isActive || flow.isResting { notes(flow) }
            }
            CueView(isTV: true)
        }
    }

    /// 몬스터 대결을 고르거나 하는 동안의 스테이지.
    private var duelling: Game.Stage? {
        switch live.stage {
        case .none: return tv.stage.map { Game.stages[$0] }
        case .connecting, .running, .done: return Game.stage(live.plan)
        }
    }

    private var isReady: Bool {
        guard live.stage == .running, let flow = live.flow else { return live.stage == .connecting }
        if case .ready = flow.phase { return true }
        return false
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
                case .finished: if duelling == nil { ProgressView().controlSize(.extraLarge).tint(.white) }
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
