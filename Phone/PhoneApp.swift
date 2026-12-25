import SwiftUI

@main
struct PhoneApp: App {
    @StateObject private var library: Library
    @StateObject private var live: LiveWorkout

    init() {
        let library = Library()
        _library = StateObject(wrappedValue: library)
        _live = StateObject(wrappedValue: LiveWorkout(library: library))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(live)
                .environment(\.theme, Theme.of(library.settings.theme))
                .preferredColorScheme(.dark)
                .tint(.white)
        }
    }
}

enum Page: Hashable {
    case home, squat, programs, settings
    case stats, level, medals, days(String)

    /// 아래 탭 가운데 어디에 속하는지.
    var tab: Page {
        switch self {
        case .stats, .level, .medals: return .home
        case .days: return .programs
        default: return self
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var isStill
    @State private var page = Page.home
    @State private var climb = Climb()
    @State private var celebration = CGPoint.zero
    @State private var isAsking = false

    var body: some View {
        ZStack {
            Backdrop(theme: theme, kind: backdrop, climb: climb, isPaused: isLive && live.flow?.isPaused == true)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                content
                    .padding(.horizontal, px(20))
                    .padding(.top, px(12))
                    .padding(.bottom, px(12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if live.stage == .none { TabBar(page: $page) }
            }
            if isLive {
                Climber(theme: theme, climb: climb, isPaused: live.flow?.isPaused == true).ignoresSafeArea()
            }
            if live.stage == .done, celebration != .zero {
                Celebration(theme: theme, center: celebration).ignoresSafeArea()
            }
            if live.undo != nil { undoBar }
            if isAsking, live.stage == .running { EndSheet(isShown: $isAsking) }
        }
        .foregroundStyle(.white)
        .background(theme.base.ignoresSafeArea())
        .onPreferenceChange(StageKey.self) { climb.stage = $0 }
        .onPreferenceChange(CelebrationKey.self) { celebration = $0 }
        .onChange(of: scenePhase) { if scenePhase == .active { library.refresh() } }
        .onChange(of: live.stage) { old, new in
            UIApplication.shared.isIdleTimerDisabled = library.settings.staysAwake && (new == .running || new == .connecting)
            isAsking = false
            if old == .done, new == .none { page = live.plan?.step.map { .days($0.program) } ?? (live.undo == nil ? .home : .squat) }
        }
        .alert("확인해 주세요", isPresented: hasProblem) {
            Button("확인") {}
        } message: {
            Text(live.problem ?? library.problem ?? "")
        }
        #if targetEnvironment(simulator)
        .onAppear(perform: openForCheck)
        #endif
    }

    private var isLive: Bool { live.stage == .running && live.flow?.isActive == true }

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
                case .ready: ReadyView()
                case .active: LiveView(climb: climb, isAsking: $isAsking)
                case .resting: RestView(isAsking: $isAsking)
                case .finished: ProgressView().tint(.white)
                }
            }
        case .done: DoneView()
        case .none:
            menu
                .id(page)
                .transition(isStill ? .opacity : .asymmetric(insertion: .offset(y: 22).combined(with: .opacity), removal: .identity))
                .animation(.spring(response: 0.42, dampingFraction: 0.72), value: page)
        }
    }

    @ViewBuilder private var menu: some View {
        switch page {
        case .home: HomeView(page: $page)
        case .squat: SquatView()
        case .programs: ProgramsView(page: $page)
        case .settings: SettingsView()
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
        .frame(height: px(54))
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
        case "programs": page = .programs
        case "settings": page = .settings
        case "stats": page = .stats
        case "level": page = .level
        case "medals": page = .medals
        case "days": page = .days("five")
        default: break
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

private struct TabBar: View {
    @Environment(\.theme) private var theme
    @Binding var page: Page

    var body: some View {
        HStack(spacing: 0) {
            item(.home, "홈") { Image(systemName: "house").text(20, .medium) }
            item(.squat, "스쿼트") { SquatIcon(size: px(25), color: page.tab == .squat ? theme.accent : theme.quiet) }
            item(.programs, "프로그램") { Image(systemName: "flag").text(20, .medium) }
            item(.settings, "설정") { Image(systemName: "slider.horizontal.3").text(20, .medium) }
        }
        .padding(.horizontal, px(6))
        .padding(.vertical, px(3))
        .background(theme.tab, in: Capsule())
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
