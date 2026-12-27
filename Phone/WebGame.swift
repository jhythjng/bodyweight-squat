import Combine
import SwiftUI
import WebKit

/// 웹으로 그린 게임 화면(Phone/Ski, Phone/Run, Phone/Sky, Phone/Tour, Phone/Press)과 운동을 잇는다. 개수와 휴식은 워치가 정하고, 화면은 그것을 보여 주기만 한다.
/// 화면 파일은 모두 앱 안에 있어 인터넷 없이 돈다.
final class WebGame: NSObject, ObservableObject {
    /// 화면이 할 일을 다 했다. 완료 화면으로 넘어가도 된다.
    @Published private(set) var isOver = false
    @Published private(set) var web: WKWebView?
    /// 티비에 띄웠을 때 화면에서 고른 것. 아이폰 리모컨이 이것을 보여 준다.
    @Published private(set) var menu: Menu?
    var onClose: () -> Void = {}

    struct Menu: Decodable, Equatable {
        var course, level, hero, theme, next: Int
        var rep: String
        var grades, levels, people, themes: [String]
        var plan, time: String
        /// 스쿼트와 덤벨 가운데 고르는 게임에서만 온다.
        var moves: [String]?
        var ex: Int?
        /// 한 손에 드는 무게. 맨몸이면 0이다.
        var kg: Double?
    }

    /// 리모컨에서 누른 것. 누른 것 하나만 채워 보낸다.
    struct Pick: Encodable {
        var course, level, hero, theme, next: Int?
        var rep: String?
        var start: Bool?
        var ex: Int?
        var kg: Double?
    }

    private(set) var journey = Journey.ski
    private let live: LiveWorkout
    private let library: Library
    private var isLoaded = false
    private var isSwitched = false
    /// 지금 열린 페이지가 티비를 따라가는 방식인지.
    private var isFollowing = false
    private var timer: Timer?
    private var watching: Set<AnyCancellable> = []
    private var ended: Date?
    /// 티비의 크기와 선명도. 아이폰에서 볼 때는 없다.
    private var tv: (size: CGSize, scale: CGFloat)?
    /// 저절로 늘린 휴식. 한 번 쉴 때 두 번까지만 늘린다.
    private var extra = (set: 0, times: 0)

    init(live: LiveWorkout, library: Library) {
        self.live = live
        self.library = library
        super.init()
        live.$flow.map { _ in }.merge(with: live.$stage.map { _ in }, live.$heartRate.map { _ in }, live.$isLost.map { _ in })
            // 값이 바뀌기 직전에 알려 오므로 한 박자 뒤에 읽는다.
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.push() }
            .store(in: &watching)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.push() }
            .store(in: &watching)
    }

    func open(_ journey: Journey) {
        if web != nil, journey != self.journey { close() }
        guard web == nil else { return }
        self.journey = journey
        isOver = false
        ended = nil
        let settings = WKWebViewConfiguration()
        isFollowing = tv != nil && TV.isUneven
        if isFollowing { settings.preferences.followDisplay() }
        settings.websiteDataStore = .nonPersistent()
        settings.userContentController.add(Messages(self), name: journey.program)
        if let tv {
            settings.userContentController.addUserScript(WKUserScript(
                source: "window.TV={w:\(tv.size.width),h:\(tv.size.height),px:\(tv.size.width * tv.scale),hz:\(min(60, TV.speed))}",
                injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        let web = WKWebView(frame: tv.map { CGRect(origin: .zero, size: $0.size) } ?? UIScreen.main.bounds, configuration: settings)
        web.navigationDelegate = self
        web.isOpaque = false
        // 티비에 띄우면 화면 읽기는 리모컨만 읽는다.
        web.accessibilityElementsHidden = tv != nil
        web.backgroundColor = UIColor(red: 0.04, green: 0.07, blue: 0.19, alpha: 1)
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        #if DEBUG
        web.isInspectable = true
        #endif
        self.web = web
        load()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
    }

    func close() {
        guard let web else { return }
        timer?.invalidate()
        timer = nil
        web.configuration.userContentController.removeAllScriptMessageHandlers()
        web.stopLoading()
        self.web = nil
        menu = nil
        isLoaded = false
        if live.stage == .none { live.sounds.stop() }
    }

    /// 화면을 티비나 아이폰으로 옮긴다. 가로와 세로는 그리는 법이 달라 새로 연다. 하던 개수는 앱이 알고 있다.
    func move(to size: CGSize?, scale: CGFloat) {
        tv = size.map { ($0, scale) }
        guard web != nil else { return }
        let wasOver = isOver, since = ended
        close()
        open(journey)
        isOver = wasOver
        ended = since
    }

    func pick(_ pick: Pick) { call("remote", pick) }

    /// 마지막 장면을 더 보지 않고 완료 화면으로 간다.
    func finish() { if live.stage == .done { isOver = true } }

    private func load() {
        isLoaded = false
        guard let folder = Bundle.main.resourceURL else { return }
        web?.loadFileURL(folder.appendingPathComponent("\(journey.folder)/index.html"), allowingReadAccessTo: folder)
    }

    // MARK: 화면으로

    private func tick() {
        guard Journey.of(live.plan) == journey, live.stage != .none else { return }
        if live.stage == .done {
            // 화면이 끝났다고 알리지 못해도 기록은 저장할 수 있어야 한다.
            let since = ended ?? Date()
            ended = since
            if live.result?.isComplete != true || Date().timeIntervalSince(since) > 36 { isOver = true }
            return
        }
        stretchRest()
        if live.flow.map({ $0.isResting || !$0.isActive }) == true { push() }
    }

    /// 쉬는 시간이 끝나 가는데 심박이 아직 높으면 15초 더 쉰다. 거꾸로 세기 시작하는 3초 전보다 먼저 정한다.
    private func stretchRest() {
        // 컬아놀드 코스는 정한 시간만 쉬고 저절로 이어진다.
        guard journey != .tour, let flow = live.flow, flow.isResting, !flow.isPaused, !live.isLost, let rate = live.heartRate, let start = live.restStart else { return }
        if extra.set != flow.setNumber { extra = (flow.setNumber, 0) }
        guard extra.times < 2, flow.remaining(live.now) < 4, rate > calm(start) else { return }
        extra.times += 1
        live.extendRest(15)
    }

    private func calm(_ start: Int) -> Int { Journey.calm(from: start, zones: HeartZones(age: library.settings.age)) }

    private struct State: Encodable {
        var phase: String
        var set = 1, rep = 0
        var left = 0.0
        var hr = 0, hr0 = 0, calm = 0
        var paused = false, lost = false, complete = false
        var why = 0, course = 0, level = 0
        /// 지난번에 한 개에 걸린 시간. 처음이면 0.
        var pace = 0.0
        /// 덤벨로 하면 1.
        var ex = 0
        var kg = 0.0
        /// 덤벨을 끝까지 밀지 않아 세지 않은 횟수.
        var half = 0
    }

    private var state: State {
        guard live.stage != .none, let index = live.plan?.step?.index, let course = journey.course(live.plan) else { return State(phase: "none") }
        var state = State(phase: "connect")
        state.course = course
        state.level = index % Journey.levels
        state.pace = journey.lastPace(course, library.workouts) ?? 0
        state.ex = live.plan?.move == nil ? 0 : 1
        state.kg = live.plan?.kg ?? 0
        state.half = live.halves
        guard live.stage != .connecting, let flow = live.flow else { return state }
        switch flow.phase {
        case .ready: state.phase = "ready"
        case .active: state.phase = "ride"
        case .resting: state.phase = "rest"
        case .finished: state.phase = "done"
        }
        state.set = flow.setNumber
        state.rep = flow.reps
        state.left = flow.remaining(live.now)
        state.hr = live.heartRate ?? 0
        state.hr0 = live.restStart ?? 0
        state.calm = live.restStart.map(calm) ?? 0
        state.paused = flow.isPaused
        state.lost = live.isLost
        state.complete = flow.isComplete
        state.why = extra.set == flow.setNumber && extra.times > 0 ? 1 : 0
        return state
    }

    private func push() {
        guard UIApplication.shared.applicationState != .background else { return }
        call("sync", state)
    }

    private func call<Value: Encodable>(_ name: String, _ value: Value) {
        guard isLoaded, let web, let data = try? JSONEncoder().encode(value) else { return }
        web.evaluateJavaScript("\(journey.program).\(name)(\(String(decoding: data, as: UTF8.self)))")
    }

    // MARK: 화면에서

    private struct Prefs: Codable {
        /// 소리의 크기는 앱이 정하므로(Volumes) 화면에는 늘 원래 크기를 건넨다.
        var vol: Int? = 50
        var rep = "mel"
        var theme = 0, hero = 0, course = 0, level = 1
        var zones: [Double]?
        var ex: Int?
        /// 무게는 하늘 주먹과 덤벨 운동이 함께 쓰므로 설정에 둔다.
        var kg, step: Double?
        /// 화면 덜 흔들기.
        var calm: Bool?
    }

    private struct Message: Decodable {
        var ready, over, close, cancel, skip, stop, pause, hear, stuck: Bool?
        var start: Journey.Course?
        var prefs: Prefs?
        var more: Double?
        var sound, data, play, say, song, pace: String?
        var volume, wind: Double?
        var menu: Menu?
    }

    fileprivate func receive(_ body: Any) {
        guard web != nil, JSONSerialization.isValidJSONObject(body), let data = try? JSONSerialization.data(withJSONObject: body),
              let message = try? JSONDecoder().decode(Message.self, from: data) else { return }
        if message.ready == true {
            isLoaded = true
            var prefs = UserDefaults.standard.data(forKey: journey.program).flatMap { try? JSONDecoder().decode(Prefs.self, from: $0) } ?? Prefs()
            // 지난번 코스를 이미 끝냈으면 게임 탭에 적힌 다음 코스를 골라 둔다.
            if library.records.courses(journey).contains(prefs.course), let next = library.records.nextCourse(journey) { prefs.course = next }
            prefs.vol = 50
            prefs.rep = live.volumes.rep
            prefs.zones = HeartZones(age: library.settings.age).starts
            prefs.kg = library.settings.kg
            prefs.step = library.settings.kgStep
            call("prefs", prefs)
            push()
        }
        if let prefs = message.prefs {
            UserDefaults.standard.set(try? JSONEncoder().encode(prefs), forKey: journey.program)
            if let kg = prefs.kg, kg != library.settings.kg { library.settings.kg = kg }
            if let step = prefs.step, step != library.settings.kgStep { library.settings.kgStep = step }
        }
        if let menu = message.menu { self.menu = menu }
        if let course = message.start, let plan = journey.plan(course, library.settings) {
            isOver = false
            ended = nil
            extra = (0, 0)
            live.start(plan)
        }
        if let key = message.sound, let text = message.data, let sound = Data(base64Encoded: text) { live.sounds.learn(key, sound) }
        if let key = message.play { live.sounds.play(key, volume: message.volume ?? 1) }
        if let pace = message.pace { TV.note(pace) }
        // 1초에 30번으로 묶여 있으면 그리는 방식을 바꿔 다시 연다. 한 번만 해 보고, 나아졌을 때만 기억한다.
        if let isStuck = message.stuck, tv != nil {
            TV.note("web \(isStuck ? "stuck" : "smooth") \(isFollowing)")
            if !isStuck {
                TV.remember(isFollowing)
            } else if isSwitched {
                // 둘 다 묶여 있으면 방식 탓이 아니다.
                TV.isUneven = !isFollowing
            } else if live.stage == .none {
                isSwitched = true
                TV.isUneven = !isFollowing
                close()
                open(journey)
            }
        }
        if let words = message.say { live.sounds.say(words, rate: 1.15) }
        if let wind = message.wind {
            live.sounds.blow(wind)
        }
        if let song = message.song { live.sounds.hum(song.isEmpty ? nil : song) }
        if message.hear == true { live.volumes.isShown = true }
        if let isPaused = message.pause { live.setPaused(isPaused) }
        if message.more != nil { live.extendRest(15) }
        if message.skip == true { live.skipRest() }
        if message.stop == true { live.stop() }
        if message.cancel == true { live.cancel() }
        if message.over == true, live.stage == .done { isOver = true }
        if message.close == true { onClose() }
    }

    /// 화면이 이 물건을 붙들고 있지 않게 사이에 둔다.
    private final class Messages: NSObject, WKScriptMessageHandler {
        weak var game: WebGame?
        init(_ game: WebGame) { self.game = game }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            game?.receive(message.body)
        }
    }
}

extension WebGame: WKNavigationDelegate {
    /// 앱 안의 화면 말고는 아무 데도 열지 않는다.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.isFileURL == true ? .allow : .cancel)
    }

    /// 메모리가 모자라 화면이 꺼지면 다시 연다. 하던 개수는 앱이 알고 있다.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }
}

private extension WKPreferences {
    /// 웹 화면은 1초에 60번에 가깝게 그리려고 화면이 알려 준 속도를 나눠 쓴다. 티비가 120번 바뀐다고 알려 놓고 60번만 바뀌면
    /// 한 번씩 건너뛰어 30번만 그린다. 그런 티비에서만 나누지 않게 한다. 60번이라고 바르게 알려 주는 티비에서
    /// 이렇게 하면 거꾸로 30번이 된다. 없어진 설정이면 그대로 둔다.
    func followDisplay() {
        let list = NSSelectorFromString("_features"), set = NSSelectorFromString("_setEnabled:forFeature:")
        guard WKPreferences.responds(to: list), responds(to: set),
              let features = (WKPreferences.self as AnyObject).perform(list)?.takeUnretainedValue() as? [NSObject],
              let near60 = features.first(where: { $0.responds(to: NSSelectorFromString("key")) && $0.value(forKey: "key") as? String == "PreferPageRenderingUpdatesNear60FPSEnabled" }) else { return }
        typealias Set = @convention(c) (AnyObject, Selector, Bool, AnyObject) -> Void
        unsafeBitCast(method(for: set), to: Set.self)(self, set, false, near60)
    }
}

struct WebGameView: UIViewRepresentable {
    @ObservedObject var game: WebGame

    func makeUIView(context: Context) -> UIView { UIView() }

    func updateUIView(_ view: UIView, context: Context) {
        guard let web = game.web, web.superview !== view else { return }
        web.frame = view.bounds
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(web)
    }
}
