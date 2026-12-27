import SwiftUI

@main
struct PhoneApp: App {
    @StateObject private var library: Library
    @StateObject private var live: LiveWorkout
    @StateObject private var web: WebGame
    @StateObject private var tv = TV()

    init() {
        let library = Library()
        _library = StateObject(wrappedValue: library)
        let live = LiveWorkout(library: library)
        _live = StateObject(wrappedValue: live)
        _web = StateObject(wrappedValue: WebGame(live: live, library: library))
    }

    var body: some Scene {
        WindowGroup {
            Themed { RootView() }
                .onTV(tv) { TVView().environmentObject(library).environmentObject(live).environmentObject(web).environmentObject(tv) }
                .environmentObject(library)
                .environmentObject(live)
                .environmentObject(web)
                .environmentObject(tv)
                .environmentObject(live.volumes)
                .preferredColorScheme(.dark)
                .tint(.white)
        }
    }
}

/// 고른 테마를 손쉬운 사용 설정에 맞춰 화면 전체에 건넨다.
struct Themed<Content: View>: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var isSolid
    @ViewBuilder let content: () -> Content

    /// 게임을 고를 때는 게임 색으로, 대결은 세계마다 정해진 테마로 보여 준다.
    private var shown: String { (live.stage == .none ? library.visiting : live.plan?.theme) ?? library.settings.theme }

    var body: some View {
        content().environment(\.theme, Theme.of(shown).adapted(strong: contrast == .increased, solid: isSolid))
    }
}

enum Page: Hashable {
    case home, squat, game, programs, settings, stages, web(String)
    case stats, level, medals, days(String), tuning, tv

    /// 아래 탭 가운데 어디에 속하는지.
    var tab: Page {
        switch self {
        case .stats, .level, .medals: return .home
        case .days: return .programs
        case .tuning: return .settings
        case .web(Journey.press.program): return .squat
        case .web, .stages, .tv: return .game
        default: return self
        }
    }

    /// 뒤로 갈 곳. 탭의 첫 화면이면 없다.
    var parent: Page? { tab == self ? nil : tab }
}

struct RootView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @EnvironmentObject private var web: WebGame
    @EnvironmentObject private var tv: TV
    @EnvironmentObject private var volumes: Volumes
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var isStill
    @State private var page = Page.home
    @State private var climb = Climb()
    /// 대결 장면이 놓일 자리.
    @State private var duelStage = CGRect.zero
    @State private var celebration = CGPoint.zero
    @State private var isAsking = false
    /// 웹 게임을 열기 전 화면.
    @State private var cameFrom = Page.home

    var body: some View {
        ZStack {
            if tv.isOn, isWeb || isDuel || live.stage == .running {
                theme.base.ignoresSafeArea()
            } else if isWeb {
                WebGameView(game: web).ignoresSafeArea()
            } else if isDuel {
                PhoneDuel(duel: live.duel, stage: duelStage, veil: isBattle ? live.flow?.isPaused == true ? 0.4 : 0 : 0.4).ignoresSafeArea()
            } else if live.stage == .none, page.tab == .game {
                LinearGradient(stops: [.init(color: Color(0x1b4a93), location: 0), .init(color: theme.base, location: 0.38)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            } else {
                Backdrop(theme: theme, kind: backdrop, climb: climb, isPaused: isLive && live.flow?.isPaused == true).ignoresSafeArea()
            }
            if isChoosing {
                StagesView(page: $page).simultaneousGesture(swipeBack).accessibilityAction(.escape) { goBack() }
            } else if !isWeb || tv.isOn { VStack(spacing: 0) {
                content
                    .padding(.horizontal, px(20))
                    .padding(.top, px(12))
                    .padding(.bottom, px(12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if live.stage == .none, !isWeb { TabBar(page: $page) }
            } }
            if isLive, !isBattle, !isWeb, !tv.isOn {
                Climber(theme: theme, climb: climb, isPaused: live.flow?.isPaused == true).ignoresSafeArea()
            }
            if live.stage == .done, !isWeb, celebration != .zero {
                Celebration(theme: theme, level: Game.stage(live.plan) == nil ? 1 : library.records.level.number, center: celebration, scale: live.plan?.move == nil ? 1 : 0.6).ignoresSafeArea()
            }
            if !tv.isOn { CueView(isTV: false) }
            if live.undo != nil { undoBar }
            if isAsking, live.stage == .running, !isWeb || tv.isOn { EndSheet(isShown: $isAsking) }
        }
        .foregroundStyle(.white)
        .background(theme.base.ignoresSafeArea())
        .onPreferenceChange(StageKey.self) {
            climb.stage = $0
            if isBattle, $0 != .zero { duelStage = $0 }
        }
        .onPreferenceChange(CelebrationKey.self) { celebration = $0 }
        .onChange(of: scenePhase) { if scenePhase == .active { library.refresh() } }
        .onChange(of: live.stage) { old, new in
            stayAwake()
            isAsking = false
            if new == .none, live.plan?.recording != nil { page = .tuning } else if old == .done, new == .none { page = live.plan?.step.map { $0.program == Game.program || Journey.of(live.plan)?.isGame == true ? .game : Journey.of(live.plan) != nil ? .squat : .days($0.program) } ?? (live.undo == nil ? .home : .squat) }
        }
        .onChange(of: tv.isOn, initial: true) {
            live.sounds.follow(tv: tv.isOn)
            stayAwake()
            isAsking = false
        }
        .onChange(of: tv.dots) { web.move(to: tv.size, scale: tv.scale) }
        .onChange(of: journey, initial: true) { if let journey { web.open(journey) } else { web.close() } }
        .onAppear { web.onClose = { page = cameFrom } }
        .onChange(of: page, initial: true) { old, new in
            if case .web = new { if case .web = old {} else { cameFrom = old } }
            library.visiting = new.tab == .game ? Theme.game.id : nil
        }
        .sheet(isPresented: $volumes.isShown) { SoundPanel() }
        .alert(live.problem == nil ? "기록을 처리하지 못했습니다" : "워치와 연결하지 못했습니다", isPresented: hasProblem) {
            Button("확인") {}
        } message: {
            Text(live.problem ?? library.problem ?? "")
        }
        #if targetEnvironment(simulator)
        .onAppear(perform: openForCheck)
        #endif
    }

    /// 티비에 띄운 동안 아이폰이 잠기면 티비도 꺼진다.
    private func stayAwake() {
        UIApplication.shared.isIdleTimerDisabled = tv.isOn || library.settings.staysAwake && (live.stage == .running || live.stage == .connecting)
    }

    /// 화면을 모두 쓰는 웹 게임. 코스를 고를 때부터 마지막 장면이 끝날 때까지다.
    private var journey: Journey? {
        if live.stage == .none { return Journey.all.first { page == .web($0.program) } }
        return live.stage == .done && web.isOver ? nil : Journey.of(live.plan)
    }

    private var isWeb: Bool { journey != nil }

    /// 몬스터 대결의 세계를 고르는 때.
    private var isChoosing: Bool { live.stage == .none && page == .stages }

    private var isLive: Bool { live.stage == .running && live.flow?.isActive == true }

    /// 게임의 대결과 휴식.
    private var isBattle: Bool {
        guard live.stage == .running, let flow = live.flow, Game.stage(flow.plan) != nil else { return false }
        return flow.isActive || flow.isResting
    }

    /// 대결은 준비할 때부터 같은 장면을 깔아 둔다.
    private var isDuel: Bool {
        guard Game.stage(live.plan) != nil else { return false }
        return live.stage == .connecting || live.stage == .running
    }

    private var backdrop: Backdrop.Kind {
        switch live.stage {
        case .none: return .menu
        case .connecting: return .ready
        case .running:
            guard let flow = live.flow else { return .ready }
            if case .ready = flow.phase { return .ready }
            return flow.isActive ? .live : .none
        case .done: return .none
        }
    }

    @ViewBuilder private var content: some View {
        switch live.stage {
        case .connecting: ReadyView()
        case .running:
            if let flow = live.flow {
                switch flow.phase {
                case .active where tv.isOn, .resting where tv.isOn: RemoteView(isAsking: $isAsking).dynamicTypeSize(...DynamicTypeSize.xLarge)
                case .active where isBattle, .resting where isBattle:
                    GameLive(isAsking: $isAsking).dynamicTypeSize(...DynamicTypeSize.xLarge)
                case .ready: ReadyView()
                case .active: LiveView(climb: climb, isAsking: $isAsking).dynamicTypeSize(...DynamicTypeSize.xLarge)
                case .resting: RestView(isAsking: $isAsking).dynamicTypeSize(...DynamicTypeSize.xLarge)
                case .finished: if isDuel { Color.clear } else { ProgressView().tint(.white) }
                }
            }
        case .done where isWeb: LastScene()
        case .done: OnePage { DoneView() }.sensoryFeedback(.success, trigger: live.stage == .done, condition: { $1 })
        case .none:
            OnePage { menu }
                .contentShape(Rectangle())
                .simultaneousGesture(swipeBack)
                .accessibilityAction(.escape) { goBack() }
                .id(page)
                .transition(isStill ? .opacity : .asymmetric(insertion: .offset(y: 22).combined(with: .opacity), removal: .identity))
                .animation(.spring(response: 0.42, dampingFraction: 0.72), value: page)
        }
    }

    /// 왼쪽 가장자리에서 밀면 뒤로 간다.
    private var swipeBack: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .global).onEnded { drag in
            if drag.startLocation.x < 32, drag.translation.width > 70, abs(drag.translation.height) < 80 { goBack() }
        }
    }

    private func goBack() { if let parent = page.parent { page = parent } }

    @ViewBuilder private var menu: some View {
        switch page {
        case .stages: EmptyView()
        case .web: if let journey { RemotePick(journey: journey) { page = cameFrom } }
        case .tv: TVGuide { page = .game }
        case .home: HomeView(page: $page)
        case .squat: SquatView(page: $page)
        case .game: LobbyView(page: $page)
        case .programs: ProgramsView(page: $page)
        case .settings: SettingsView(page: $page)
        case .tuning: TuningView { page = .settings }
        case .stats: StatsView { page = .home }
        case .level: LevelView { page = .home }
        case .medals: MedalsView { page = .home }
        case .days(let id): DaysView(id: id) { page = .programs }
        }
    }

    private var undoBar: some View {
        HStack {
            Text("저장하지 않았습니다")
            Spacer()
            Button("되돌리기") { live.takeBack() }
                .fontWeight(.bold)
                .underline()
                .padding(px(10))
        }
        .text(15, .semibold)
        .foregroundStyle(.black)
        .padding(.leading, px(18))
        .padding(.trailing, px(8))
        .frame(minHeight: px(54))
        .background(Color(white: 0.96), in: RoundedRectangle(cornerRadius: px(20)))
        .padding(.horizontal, px(20))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var hasProblem: Binding<Bool> {
        Binding(get: { live.problem != nil || library.problem != nil }, set: { isShown in
            if !isShown {
                live.problem = nil
                library.problem = nil
            }
        })
    }

    #if targetEnvironment(simulator)
    /// 화면 검사용: simctl launch … -fake YES -theme water -page settings, 또는 -run reps
    private func openForCheck() {
        let defaults = UserDefaults.standard
        if let theme = defaults.string(forKey: "theme") { library.settings.theme = theme }
        switch defaults.string(forKey: "page") {
        case "squat": page = .squat
        case "game": page = .game
        case "programs": page = .programs
        case "settings": page = .settings
        case "stats": page = .stats
        case "tuning": page = .tuning
        case "ski", "run", "sky", "tour", "press": page = .web(defaults.string(forKey: "page")!)
        case "stages": page = .stages
        case "tv": page = .tv
        case "level": page = .level
        case "medals": page = .medals
        case "days": page = .days("five")
        default: break
        }
        if defaults.bool(forKey: "sound") { DispatchQueue.main.asyncAfter(deadline: .now() + max(1, defaults.double(forKey: "after"))) { volumes.isShown = true } }
        if defaults.integer(forKey: "stage") > 0 {
            // -page stages -later 4 처럼 고르는 화면을 거쳐 시작한다.
            DispatchQueue.main.asyncAfter(deadline: .now() + defaults.double(forKey: "later")) {
                live.start(Game.stages[defaults.integer(forKey: "stage") - 1].plan(library.settings))
            }
            if defaults.string(forKey: "press") == "stop" {
                DispatchQueue.main.asyncAfter(deadline: .now() + max(1, defaults.double(forKey: "after"))) { live.stop() }
            }
        }
        if let mode = defaults.string(forKey: "run").flatMap(Settings.Mode.init(rawValue:)) {
            library.settings.mode = mode
            for (key, path) in [("reps", \Settings.reps), ("sets", \.sets), ("rest", \.rest), ("work", \.work), ("pause", \.pause), ("rounds", \.rounds)] {
                if defaults.integer(forKey: key) > 0 { library.settings[keyPath: path] = defaults.integer(forKey: key) }
            }
            live.start(library.settings.plan)
            // -press pause -after 9 처럼 버튼을 대신 누른다.
            DispatchQueue.main.asyncAfter(deadline: .now() + max(1, defaults.double(forKey: "after"))) {
                switch defaults.string(forKey: "press") {
                case "pause": live.togglePause()
                case "ask": isAsking = true
                case "stop": live.stop()
                case "lose": live.loseForCheck()
                default: break
                }
            }
        }
    }
    #endif
}

struct StageKey: PreferenceKey {
    static let defaultValue = CGRect.zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

struct CelebrationKey: PreferenceKey {
    static let defaultValue = CGPoint.zero
    static func reduce(value: inout CGPoint, nextValue: () -> CGPoint) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

/// 떠 있는 막대. 새 iOS에서는 시스템의 유리 재질을 쓴다.
private struct FloatingBar: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var isSolid
    let color: Color

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *), !isSolid {
            content.glassEffect(.regular.tint(color.opacity(0.8)), in: Capsule())
        } else {
            content.background(color, in: Capsule())
        }
        #else
        content.background(color, in: Capsule())
        #endif
    }
}

private struct TabBar: View {
    @Environment(\.theme) private var theme
    @Binding var page: Page

    var body: some View {
        HStack(spacing: 0) {
            item(.home, "홈") { Image(systemName: page.tab == .home ? "house.fill" : "house").text(20, .medium) }
            item(.squat, "운동") { SquatIcon(size: px(25), color: page.tab == .squat ? theme.accent : theme.quiet) }
            item(.game, "게임") { Image(systemName: page.tab == .game ? "gamecontroller.fill" : "gamecontroller").text(20, .medium) }
            item(.programs, "프로그램") { Image(systemName: page.tab == .programs ? "flag.fill" : "flag").text(20, .medium) }
            item(.settings, "설정") { Image(systemName: page.tab == .settings ? "gearshape.fill" : "gearshape").text(20, .medium) }
        }
        .padding(.horizontal, px(6))
        .padding(.vertical, px(3))
        .modifier(FloatingBar(color: theme.tab))
        // 탭 이름은 글자를 키워도 자리를 지키고, 내용이 커진다.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .ticks(page.tab)
        .padding(.horizontal, px(14))
        .padding(.bottom, px(4))
    }

    private func item<Icon: View>(_ target: Page, _ name: String, @ViewBuilder icon: () -> Icon) -> some View {
        let isOn = page.tab == target
        return Button { page = target } label: {
            VStack(spacing: px(2)) {
                icon().foregroundStyle(isOn ? theme.accent : theme.quiet).frame(height: px(26))
                Text(name).text(13, isOn ? .semibold : .regular).foregroundStyle(isOn ? .white : theme.quiet)
            }
            .frame(maxWidth: .infinity)
            .frame(height: px(54))
        }
        .buttonStyle(Springy())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
