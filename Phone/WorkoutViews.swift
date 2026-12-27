import SwiftUI

/// 워치를 여는 동안과 시작 전 3초.
struct ReadyView: View {
    @EnvironmentObject private var live: LiveWorkout

    var body: some View {
        VStack(spacing: px(16)) {
            Spacer()
            if let flow = live.flow {
                Text("자세를 잡으세요").text(20)
                TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                    let left = Int(flow.remaining(live.now).rounded(.up))
                    Text("\(max(1, left))")
                        .text(210, .semibold)
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.spring(duration: 0.4), value: left)
                }
            } else {
                ProgressView().controlSize(.large).tint(.white)
                Text("워치를 여는 중").text(24, .bold)
                Text("워치를 차고 잠금을 풀어 주세요.").text(16)
            }
            Spacer()
            WideButton("취소", .plain) { live.cancel() }
        }
    }
}

struct LiveView: View {
    @EnvironmentObject private var live: LiveWorkout
    let climb: Climb
    @Binding var isAsking: Bool

    var body: some View {
        // 남은 시간은 화면을 0.1초마다 다시 만들어 보여 준다.
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            if let flow = live.flow {
                let now = live.now
                let _ = climb.set(flow, now)
                if flow.plan.hasSets { SetsLive(flow: flow, now: now, isAsking: $isAsking) } else { LongLive(flow: flow, now: now, isAsking: $isAsking) }
            }
        }
    }
}

/// 개수와 인터벌. 세트, 원형 그래프, 심박을 한눈에 보여 준다.
private struct SetsLive: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    let flow: WorkoutFlow
    let now: Date
    @Binding var isAsking: Bool

    var body: some View {
        VStack(spacing: px(12)) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(flow.isPaused ? "일시정지됨" : "\(flow.setNumber)\(flow.plan.unit)").text(38, .semibold)
                if !flow.isPaused {
                    Text(" / 총 \(flow.plan.goals.count)\(flow.plan.isTimed ? "번" : "세트")").text(17, .bold).foregroundStyle(Color(0xe6ecf8))
                }
                Spacer()
                ConnectionLabel()
                SoundButton()
            }
            SetChips(flow: flow, now: now)
            if live.isLost { LostNote() }
            ring
            Color.clear
                .frame(minHeight: px(104), maxHeight: .infinity)
                .overlay { FixButtons().padding(.horizontal, 0) }
                .stageMark()
            LiveHeartCard()
            HStack {
                number(Format.time(flow.elapsed(now)), "전체 시간")
                number("\(flow.total)개", "전체 개수")
                number("\(live.kcal)", "칼로리")
            }
            Controls(isAsking: $isAsking)
        }
    }

    private var ring: some View {
        let size: CGFloat = live.isLost ? 156 : 212
        return ZStack {
            ColorRing(part: flow.part(now), isTimed: flow.plan.isTimed)
            VStack(spacing: px(2)) {
                if flow.plan.isTimed {
                    Text(Format.time(flow.remaining(now).rounded(.up))).text(live.isLost ? 46 : 62, .semibold)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(flow.reps)").text(live.isLost ? 30 : 40, .semibold)
                        Text("개").text(20, .semibold)
                    }
                    .modifier(Pop(value: flow.reps))
                } else {
                    Text("\(flow.reps)").text(live.isLost ? 66 : 100, .semibold).modifier(Pop(value: flow.reps))
                    if case .reps(let goal) = flow.goal { Text("\(goal)개 중").text(live.isLost ? 15 : 19, .semibold).padding(.top, px(-8)) }
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(px(30))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .frame(width: px(size), height: px(size))
    }

    private func number(_ value: String, _ name: String) -> some View { SmallNumber(value: value, name: name) }
}

/// 시간과 자유 운동. 심박 계기판을 크게 보여 준다.
private struct LongLive: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    let flow: WorkoutFlow
    let now: Date
    @Binding var isAsking: Bool

    var body: some View {
        VStack(spacing: px(10)) {
            HStack {
                Text(flow.isPaused ? "일시정지됨" : flow.plan.title).text(18, .bold)
                Spacer()
                ConnectionLabel()
                SoundButton()
            }
            if !flow.plan.isFree {
                GeometryReader { area in
                    Capsule().fill(.white.opacity(0.14))
                    Capsule().fill(.white).frame(width: area.size.width * flow.part(now))
                }
                .frame(height: px(5))
            }
            if live.isLost { LostNote() }
            Gauge(rate: live.isLost ? nil : live.heartRate, age: flow.plan.age).padding(.top, px(4))
            HStack(alignment: .bottom, spacing: 0) {
                HeartTrace(hearts: flow.hearts, age: flow.plan.age, span: 60).frame(width: px(186), height: px(92)).padding(.bottom, px(12))
                Color.clear.frame(minHeight: px(106), maxHeight: .infinity).stageMark()
            }
            HStack {
                RoundButton(symbol: "minus", label: "한 개 빼기", isDark: true) { live.adjust(-1) }
                Spacer()
                VStack(spacing: 0) {
                    if flow.plan.isTimed {
                        Text(Format.time(flow.remaining(now).rounded(.up))).text(80, .semibold)
                        Text("지금까지 \(flow.reps)개").text(17, .semibold).modifier(Pop(value: flow.reps))
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: px(2)) {
                            Text("\(flow.reps)").text(84, .semibold).modifier(Pop(value: flow.reps))
                            Text("개").text(22, .semibold)
                        }
                    }
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Spacer()
                RoundButton(symbol: "plus", label: "한 개 더하기", isDark: true) { live.adjust(1) }
            }
            HStack {
                SmallNumber(value: Format.time(flow.elapsed(now)), name: "시간")
                SmallNumber(value: "\(live.kcal)", name: "칼로리")
                SmallNumber(value: flow.lastPace == nil ? "–" : "\(Format.pace(flow.lastPace))초", name: "한 개당")
            }
            Controls(isAsking: $isAsking)
        }
    }
}

struct RestView: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var isStill
    @Binding var isAsking: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60)) { _ in
            if let flow = live.flow { content(flow, live.now) }
        }
    }

    private func content(_ flow: WorkoutFlow, _ now: Date) -> some View {
        let left = flow.remaining(now), passed = flow.plan.rest - left, plan = flow.plan, next = flow.setNumber + 1
        let isIn = passed.truncatingRemainder(dividingBy: 8) < 4
        return VStack(spacing: px(12)) {
            HStack(alignment: .firstTextBaseline, spacing: px(5)) {
                Text(flow.isPaused ? "일시정지됨" : "휴식").text(38, .semibold)
                Text("\(plan.goals.count)\(plan.isTimed ? "번" : "세트") 중 \(flow.sets.count)\(plan.isTimed ? "번" : "세트") 끝").text(15, .bold).foregroundStyle(theme.quiet)
                Spacer()
                ConnectionLabel()
                SoundButton()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            SetChips(flow: flow, now: now)
            if live.isLost { LostNote() }
            Spacer(minLength: 0)
            RestScene(theme: theme, time: passed, left: left / max(plan.rest, 1), isStill: isStill)
                .frame(width: px(264), height: px(264))
                .overlay(alignment: .top) {
                    VStack(spacing: 0) {
                        Text(Format.time(left.rounded(.up))).text(62, .semibold).monospacedDigit()
                        Text(isStill ? "천천히 숨을 고르세요" : isIn ? "들이쉬세요" : "내쉬세요").text(16, .semibold)
                    }
                    .padding(.top, px(30))
                }
            Text("다음은 \(next == plan.goals.count ? "마지막 " : "")\(next)\(plan.unit), \(goalText(plan, next))").text(16, .bold)
            Spacer(minLength: 0)
            recovery(flow)
            HStack {
                RoundButton(symbol: "minus", label: "한 개 빼기") { live.adjust(-1) }
                Spacer()
                Text("방금 \(flow.sets.last?.reps ?? 0)개").text(16, .bold).monospacedDigit()
                Spacer()
                RoundButton(symbol: "plus", label: "한 개 더하기") { live.adjust(1) }
            }
            .card(18, 5)
            Controls(isAsking: $isAsking, next: { live.skipRest() })
        }
    }

    private func goalText(_ plan: Plan, _ number: Int) -> String {
        guard plan.goals.indices.contains(number - 1) else { return "" }
        switch plan.goals[number - 1] {
        case .reps(let reps): return "\(reps)개"
        case .time(let seconds): return Format.length(seconds)
        case .free: return ""
        }
    }

    private func recovery(_ flow: WorkoutFlow) -> some View {
        let rate = live.isLost ? nil : live.heartRate
        let drop = max(0, (live.restStart ?? 0) - (rate ?? 0)), isReady = Double(rate ?? 999) < Double(220 - flow.plan.age) * 0.7
        return HStack {
            HStack(spacing: px(7)) {
                BeatingHeart(rate: rate, age: flow.plan.age, size: 22)
                Text(rate.map(String.init) ?? "--").text(42, .semibold).monospacedDigit().fixedSize()
            }
            Spacer(minLength: px(6))
            HeartTrace(hearts: flow.hearts, age: flow.plan.age, span: 60).frame(maxWidth: px(96)).frame(height: px(40))
            Spacer(minLength: px(6))
            VStack(alignment: .trailing, spacing: 0) {
                Text(rate == nil ? "심박 재는 중" : drop > 0 ? "\(drop) 내려감" : "회복 시작").text(16, .bold)
                if rate != nil {
                    Text(isReady ? "시작해도 좋아요" : "아직 쉬세요").text(14).foregroundStyle(isReady ? Color(0x4cd964) : theme.quiet)
                }
            }
            .fixedSize()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .card(18, 10)
    }
}

extension Workout {
    /// 덤벨 무게 찾기. 세트마다 무게가 달라 들어 올린 무게를 더하지 않는다.
    var isFinding: Bool { Journey.press.course(plan) == 1 }

    var pressed: String {
        guard !isFinding, let kg = plan?.kg, let lifted else { return title }
        return "한 손 \(kg.formatted())kg, 모두 \(grouped(Int(lifted.rounded())))kg을 들었습니다"
    }
}

struct DoneView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var isStill
    @State private var selected: Int?
    @State private var feel: Int?
    /// 무게 찾기에서 마지막으로 든 무게.
    @State private var base: Double?
    @State private var shown = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let workout = live.result {
            let isGame = Game.stage(workout.plan) != nil, journey = Journey.of(workout.plan)
            let chosen = min(selected ?? workout.sets.count - 1, workout.sets.count - 1), unit = workout.plan?.unit ?? "세트"
            VStack(spacing: px(12)) {
                Color.clear.frame(height: px(workout.plan?.move == nil ? 172 : 96))
                    .background(GeometryReader { area in
                        let frame = area.frame(in: .global)
                        Color.clear.preference(key: CelebrationKey.self, value: CGPoint(x: frame.midX, y: frame.midY))
                    })
                VStack(spacing: px(2)) {
                    Text(isGame ? workout.passes ? "스테이지 클리어!" : "여기까지! 다시 도전해요" : journey == .press ? "수고했어요!" : journey != nil ? workout.passes ? "\(workout.title) 완주!" : "오늘은 여기까지!" : "잘하셨습니다").lineLimit(1).minimumScaleFactor(0.7).text(32, .bold).accessibilityAddTraits(.isHeader)
                    Text(summary(workout) + (isGame ? "" : journey == nil && workout.plan?.step != nil && !workout.passes ? " · 다음에 이 단계를 다시 합니다" : gained(workout)))
                        .text(14).foregroundStyle(theme.quiet)
                }
                HStack {
                    big("\(shown)", "개").contentTransition(.numericText())
                    big(Format.time(workout.duration), "시간")
                    big("\(Int(workout.energy.rounded()))", "칼로리")
                }
                Spacer(minLength: 0)
                if let kg = workout.plan?.kg { feeling(workout.isFinding ? base ?? library.settings.kg : kg, isFound: workout.isFinding && !workout.passes) }
                if isGame { GameReward(workout: workout) } else if !workout.hearts.isEmpty { hearts(workout) }
                VStack(spacing: px(9)) {
                    HStack {
                        RoundButton(symbol: "minus", label: "\(chosen + 1)\(unit) 한 개 빼기") { change(chosen, -1) }
                        Spacer()
                        Text("\(chosen + 1)\(unit) \(workout.sets[chosen].reps)개").text(16, .bold).monospacedDigit()
                        Spacer()
                        RoundButton(symbol: "plus", label: "\(chosen + 1)\(unit) 한 개 더하기") { change(chosen, 1) }
                    }
                    if workout.sets.count > 1 { picker(workout, chosen, unit) }
                }
                .card(14, 10)
                Spacer(minLength: 0)
                HStack(spacing: px(12)) {
                    WideButton("뒤로가기", .plain) { live.skip() }.accessibilityHint("저장하지 않고 넘어갑니다")
                    WideButton("저장", .white) { live.save() }
                }
            }
            .onAppear { withAnimation(isStill ? nil : .easeOut(duration: 1.2).delay(0.3)) { shown = workout.reps } }
            .onChange(of: workout.reps) { shown = workout.reps }
        }
    }

    private func summary(_ workout: Workout) -> String {
        switch Journey.of(workout.plan) {
        case .ski?: return "\(grouped(workout.reps * 10))m 내려왔습니다"
        case .run?: return "장애물 \(workout.reps)개를 넘었습니다"
        case .sky?, .tour?: return "\(grouped(Journey.climbed(workout)))m 날아올랐습니다"
        case .press?: return workout.pressed
        default: return workout.title
        }
    }

    /// 덤벨 무게가 어땠는지 물어 다음 무게를 정한다. 고른 것을 바꾸면 처음 무게에서 다시 정한다.
    private func feeling(_ kg: Double, isFound: Bool) -> some View {
        let step = library.settings.kgStep, next = [min(40, kg + step), kg, max(step, kg - step)]
        return VStack(spacing: px(9)) {
            HStack {
                Text(isFound ? "시작 무게는 한 손 \(kg.formatted())kg" : "한 손 \(kg.formatted())kg, 어땠나요?").text(16, .bold)
                Spacer()
                if !isFound { Text(feel.map { $0 == 1 ? "다음에도 \(kg.formatted())kg" : "다음에는 \(next[$0].formatted())kg" } ?? "다음 무게를 정해요").text(14, .semibold).foregroundStyle(feel == nil ? theme.quiet : theme.accent) }
            }
            .monospacedDigit()
            if !isFound { Segments(choices: [(0, "가벼웠어요"), (1, "딱 좋아요"), (2, "무거웠어요")], value: Binding(get: { feel ?? -1 }, set: {
                base = kg
                feel = $0
                library.settings.kg = next[$0]
            })) }
        }
        .card(14, 10)
    }

    private func gained(_ workout: Workout) -> String {
        let old = library.records.level.number, new = library.records(with: workout).level.number
        return " · 경험치 +\(Game.xp(workout))" + (new > old ? " · 레벨 \(new) 달성!" : "")
    }

    private func change(_ index: Int, _ step: Int) {
        guard let reps = live.result?.sets[index].reps else { return }
        live.result?.sets[index].reps = max(0, reps + step)
    }

    private func big(_ value: String, _ name: String) -> some View {
        VStack(spacing: 0) {
            Text(value).text(44, .semibold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            Text(name).text(14).foregroundStyle(theme.quiet)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func hearts(_ workout: Workout) -> some View {
        let times = workout.zoneTimes, rates = workout.hearts.map(\.rate), sum = max(times.reduce(0, +), 1)
        let top = times.indices.filter { times[$0] >= 1 }.sorted { times[$0] > times[$1] }.prefix(3)
        return VStack(spacing: px(8)) {
            HStack {
                Text("심박수").text(16, .bold)
                Spacer()
                Text("평균 \(workout.heartRate ?? 0) · 최고 \(Int(rates.max() ?? 0))").text(14).foregroundStyle(theme.quiet).monospacedDigit()
            }
            HeartTrace(hearts: workout.hearts, age: workout.plan?.age ?? 40, span: nil)
                .frame(height: px(workout.sets.count > 10 ? 28 : 52))
            GeometryReader { area in
                HStack(spacing: px(3)) {
                    ForEach(times.indices.filter { times[$0] > 0 }, id: \.self) { i in
                        Capsule().fill(Color.zones[i]).frame(width: max(px(4), (area.size.width - px(12)) * times[i] / sum))
                    }
                }
            }
            .frame(height: px(9))
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                ForEach(top, id: \.self) { i in
                    HStack(spacing: px(4)) {
                        Circle().fill(Color.zones[i]).frame(width: px(8), height: px(8))
                        Text("\(HeartZones.names[i]) \(Format.time(times[i]))").text(13).monospacedDigit()
                    }
                    if i != top.last, !typeSize.isAccessibilitySize { Spacer() }
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .card(18, 11)
    }

    private func picker(_ workout: Workout, _ chosen: Int, _ unit: String) -> some View {
        let count = workout.sets.count, isTwo = count > 10, columns = isTwo ? (count + 1) / 2 : count
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: px(5)), count: columns), spacing: px(5)) {
            ForEach(workout.sets.indices, id: \.self) { i in
                Button { selected = i } label: {
                    Text("\(workout.sets[i].reps)")
                        .text(isTwo ? 14 : 15, .semibold)
                        .monospacedDigit()
                        .foregroundStyle(i == chosen ? .black : Color(0xcfd0d6))
                        .frame(maxWidth: .infinity)
                        .frame(height: max(28, px(isTwo ? 30 : 38)))
                        .background(i == chosen ? .white : theme.control, in: RoundedRectangle(cornerRadius: px(isTwo ? 9 : 12)))
                }
                .buttonStyle(Springy())
                .accessibilityLabel("\(i + 1)\(unit) \(workout.sets[i].reps)개")
                .accessibilityAddTraits(i == chosen ? .isSelected : [])
            }
        }
    }
}

/// 끝내기 전에 한 번 묻는다.
struct EndSheet: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Binding var isShown: Bool
    @State private var isUp = false
    @State private var drop: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(isUp ? 0.66 : 0).ignoresSafeArea().onTapGesture { isShown = false }
            if isUp, let flow = live.flow {
                VStack(spacing: px(4)) {
                    Text("여기까지 할까요?").text(23, .bold)
                    Text("지금까지 \(flow.total)개, \(Format.time(flow.elapsed(live.now)))").text(16).foregroundStyle(theme.quiet).monospacedDigit()
                    HStack(spacing: px(12)) {
                        WideButton("계속하기", .plain) { isShown = false }
                        WideButton("끝내기", .white) {
                            isShown = false
                            live.stop()
                        }
                    }
                    .padding(.top, px(14))
                }
                .padding(.horizontal, px(20))
                .padding(.top, px(24))
                .padding(.bottom, px(12))
                .frame(maxWidth: .infinity)
                .background {
                    UnevenRoundedRectangle(topLeadingRadius: px(34), topTrailingRadius: px(34))
                        .fill(theme.base)
                        .overlay { UnevenRoundedRectangle(topLeadingRadius: px(34), topTrailingRadius: px(34)).fill(theme.control.opacity(0.55)) }
                        .ignoresSafeArea()
                }
                .offset(y: drop)
                .gesture(DragGesture()
                    .onChanged { drop = max(0, $0.translation.height) }
                    .onEnded { drag in
                        if drag.translation.height > 80 { isShown = false } else { withAnimation(.spring) { drop = 0 } }
                    })
                .transition(.move(edge: .bottom))
            }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { isShown = false }
        .onAppear { withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) { isUp = true } }
    }
}

// MARK: 조각

extension LiveWorkout {
    var kcal: Int { Int((calories ?? Double(flow?.total ?? 0) * 0.35).rounded()) }
}

extension View {
    /// 사람이 설 자리를 풍경에 알린다.
    func stageMark() -> some View {
        background(GeometryReader { Color.clear.preference(key: StageKey.self, value: $0.frame(in: .global)) })
    }
}

/// 숫자가 바뀔 때 통 튄다.
struct Pop: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let value: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: value) { [isStill] view, scale in
            view.scaleEffect(isStill ? 1 : scale)
        } keyframes: { _ in
            CubicKeyframe(value > 0 && value % 10 == 0 ? 1.4 : 1.18, duration: 0.12)
            SpringKeyframe(1, duration: 0.4, spring: .bouncy)
        }
    }
}

private struct FixButtons: View {
    @EnvironmentObject private var live: LiveWorkout

    var body: some View {
        HStack {
            RoundButton(symbol: "minus", label: "한 개 빼기", isDark: true) { live.adjust(-1) }
            Spacer()
            RoundButton(symbol: "plus", label: "한 개 더하기", isDark: true) { live.adjust(1) }
        }
    }
}

struct ConnectionLabel: View {
    @EnvironmentObject private var live: LiveWorkout

    var body: some View {
        Text(live.isLost ? "워치 연결 끊김" : "워치 연결됨")
            .text(14, .bold)
            .foregroundStyle(live.isLost ? Color(0xffb02e) : Color(0xe6ecf8))
            .fixedSize()
    }
}

struct LostNote: View {
    var body: some View {
        Text("워치가 세는 중, 연결되면 맞춥니다")
            .text(14)
            .foregroundStyle(Color(0xffd08a))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, px(13))
            .padding(.vertical, px(9))
            .background(Color(0x3d2a08), in: RoundedRectangle(cornerRadius: px(16)))
    }
}

/// 세트마다 한 칸. 끝낸 칸, 지금 칸, 남은 칸이 다르게 보인다.
private struct SetChips: View {
    @Environment(\.theme) private var theme
    let flow: WorkoutFlow
    let now: Date

    var body: some View {
        let goals = flow.plan.goals, isSmall = goals.count > 6
        HStack(spacing: px(isSmall ? 4 : 6)) {
            ForEach(goals.indices, id: \.self) { i in
                let isDone = i < flow.sets.count, isNow = !flow.isResting && i == flow.sets.count
                let isNext = flow.isResting && i == flow.sets.count
                if isSmall {
                    Capsule().fill(isDone ? .white : .black.opacity(0.44))
                        .overlay { if isNow { part(.white, .white.opacity(0.31)).clipShape(Capsule()) } }
                        .overlay { if isNext { Capsule().strokeBorder(.white, lineWidth: px(1.5)) } }
                        .overlay { if flow.isResting, !isDone, !isNext { Capsule().fill(.white.opacity(0.14)) } }
                        .frame(height: px(9))
                } else {
                    let shape = RoundedRectangle(cornerRadius: px(16))
                    VStack(spacing: 0) {
                        Text("\(i + 1)\(flow.plan.unit)").text(13)
                        Text(label(i, isDone, isNow)).text(18, .bold).monospacedDigit()
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(isNow ? .black : isDone || isNext ? .white : .white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .frame(height: px(56))
                    .background { if isNow { part(.white, Color(0xb9b9bf)).clipShape(shape) } else { shape.fill(isDone ? theme.control : theme.card) } }
                    .overlay { if isNext { shape.strokeBorder(.white, lineWidth: px(2)) } }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func part(_ full: Color, _ empty: Color) -> some View {
        GeometryReader { area in
            empty
            full.frame(width: area.size.width * flow.part(now))
        }
    }

    private func label(_ i: Int, _ isDone: Bool, _ isNow: Bool) -> String {
        if isDone { return "\(flow.sets[i].reps)개 ✓" }
        switch flow.plan.goals[i] {
        case .reps(let reps): return isNow ? "\(flow.reps)/\(reps)" : "\(reps)개"
        case .time(let seconds): return isNow ? Format.time(flow.remaining(now).rounded(.up)) : Format.length(seconds)
        case .free: return ""
        }
    }
}

/// 흰색에서 시작해 빨간색까지 차오르는 원.
private struct ColorRing: View {
    @Environment(\.theme) private var theme
    let part: Double
    let isTimed: Bool

    var body: some View {
        GeometryReader { area in
            let size = area.size.width, width = size * 27 / 212
            Arc(part: part, theme: theme, width: width)
                .background { Circle().fill(theme.base.opacity(0.76)) }
                .animation(isTimed ? .linear(duration: 0.12) : .spring(response: 0.6, dampingFraction: 0.85), value: part)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private struct Arc: View, Animatable {
        var part: Double
        let theme: Theme
        let width: CGFloat

        var animatableData: Double {
            get { part }
            set { part = newValue }
        }

        var body: some View {
            let p = unit(part), colors = AngularGradient(gradient: theme.ringGradient, center: .center)
            ZStack {
                Circle().strokeBorder(colors, lineWidth: width).opacity(0.27)
                if p > 0 {
                    Circle().inset(by: width / 2).trim(from: 0, to: p).stroke(colors, lineWidth: width)
                    bead(.white, 0)
                    bead(theme.ringColor(p), p)
                        .shadow(color: theme.ringColor(p), radius: width * 0.4)
                        .overlay { bead(theme.ringColor(p), p, rim: true) }
                }
            }
            .rotationEffect(.degrees(-90))
        }

        private func bead(_ color: Color, _ at: Double, rim: Bool = false) -> some View {
            GeometryReader { area in
                let r = area.size.width / 2 - width / 2, a = at * 2 * .pi, size = rim ? width * 1.2 : width
                Circle().fill(color)
                    .overlay { if rim { Circle().strokeBorder(.white, lineWidth: width * 0.12) } }
                    .frame(width: size, height: size)
                    .position(x: area.size.width / 2 + r * cos(a), y: area.size.height / 2 + r * sin(a))
            }
        }
    }
}

struct BeatingHeart: View {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let rate: Int?
    let age: Int
    let size: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill || rate == nil)) { timeline in
            let beat = 60 / Double(max(rate ?? 60, 40))
            let part = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: beat) / beat
            Image(systemName: "heart.fill")
                .text(size)
                .foregroundStyle(rate.map { Color.zones[HeartZones(age: age).index(Double($0))] } ?? .white.opacity(0.4))
                .scaleEffect(isStill || rate == nil ? 1 : 1 + 0.22 * pow(max(0, 1 - part / 0.6), 2))
        }
        .accessibilityLabel("심박수")
    }
}

struct LiveHeartCard: View {
    @EnvironmentObject private var live: LiveWorkout

    var body: some View {
        let age = live.flow?.plan.age ?? 40, rate = live.isLost ? nil : live.heartRate
        let zone = rate.map { HeartZones(age: age).index(Double($0)) }
        VStack(spacing: px(10)) {
            HStack {
                BeatingHeart(rate: rate, age: age, size: 22)
                Text(rate.map(String.init) ?? "--").text(38, .semibold).monospacedDigit()
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(zone.map { HeartZones.names[$0] } ?? "심박 기다리는 중").text(16, .bold)
                        .foregroundStyle(zone.map { Color.zones[$0] } ?? .white)
                    if let zone { Text(HeartZones.advice[zone]).text(14).foregroundStyle(Color(0xe6ecf8)) }
                }
            }
            GeometryReader { area in
                HStack(spacing: px(3)) {
                    ForEach(Color.zones.indices, id: \.self) { i in
                        Capsule().fill(Color.zones[i].opacity(i == zone ? 1 : 0.3))
                    }
                }
                .frame(height: px(8))
                if let rate {
                    Circle().fill(.white).overlay { Circle().strokeBorder(.black, lineWidth: px(3)) }
                        .frame(width: px(16), height: px(16))
                        .position(x: area.size.width * min(0.98, max(0.02, (Double(rate) / Double(220 - age) - 0.5) * 2)), y: px(4))
                }
            }
            .frame(height: px(8))
        }
        .card(18, 13)
    }
}

/// 반원 모양 심박 계기판.
private struct Gauge: View {
    let rate: Int?
    let age: Int

    var body: some View {
        let zone = rate.map { HeartZones(age: age).index(Double($0)) }
        Canvas { context, size in
            var pen = Pen(g: context)
            pen.g.scaleBy(x: size.width / 320, y: size.width / 320)
            func arc(_ from: Double, _ to: Double) -> Path {
                var path = Path()
                path.addArc(center: CGPoint(x: 160, y: 158), radius: 138, startAngle: .degrees(180 + 180 * from),
                            endAngle: .degrees(180 + 180 * to), clockwise: false)
                return path
            }
            for i in 0..<5 {
                pen.stroke(arc(Double(i) * 0.2 + 0.012, Double(i) * 0.2 + 0.188), 15, Color.zones[i].opacity(i == zone ? 1 : 0.27), butt: true)
            }
            if let rate {
                let a = Double.pi * (1 + min(0.985, max(0.015, (Double(rate) / Double(220 - age) - 0.5) * 2)))
                pen.oval(160 + 138 * cos(a), 158 + 138 * sin(a), 15.5, 15.5, .black)
                pen.oval(160 + 138 * cos(a), 158 + 138 * sin(a), 10.5, 10.5, .white)
            }
        }
        .aspectRatio(320 / 172, contentMode: .fit)
        .overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                Text(rate.map(String.init) ?? "--").text(92, .semibold).monospacedDigit()
                HStack(spacing: px(6)) {
                    BeatingHeart(rate: rate, age: age, size: 18)
                    Text(zone.map { HeartZones.names[$0] } ?? "심박 기다리는 중").text(19, .bold).foregroundStyle(zone.map { Color.zones[$0] } ?? .white)
                }
                Text(zone.map { HeartZones.advice[$0] } ?? " ").text(15)
            }
            .accessibilityElement(children: .combine)
            .offset(y: px(44))
        }
        .padding(.bottom, px(44))
    }
}

/// 심박 선. 높을수록 붉은 구간 색을 쓴다. `span`이 있으면 최근 그만큼만 오른쪽에 붙여 그린다.
struct HeartTrace: View {
    let hearts: [Workout.Heart]
    let age: Int
    let span: Double?

    var body: some View {
        Canvas { context, size in
            let end = hearts.last?.time ?? 0, start = span.map { end - $0 } ?? (hearts.first?.time ?? 0)
            let points = hearts.filter { $0.time >= start }
            guard points.count > 1, end > start else { return }
            let width = size.width - (span == nil ? 0 : 6), top = 4.0, bottom = size.height - 4
            func y(_ rate: Double) -> Double { bottom - (min(180, max(90, rate)) - 90) / 90 * (bottom - top) }
            let line = points.map { CGPoint(x: ($0.time - start) / (end - start) * width, y: y($0.rate)) }
            var path = Path()
            path.addLines(line)
            var area = path
            area.addLine(to: CGPoint(x: line.last!.x, y: size.height))
            area.addLine(to: CGPoint(x: line[0].x, y: size.height))
            let from = CGPoint(x: 0, y: top), to = CGPoint(x: 0, y: bottom)
            context.fill(area, with: .linearGradient(Gradient(colors: [.white.opacity(0.13), .white.opacity(0)]), startPoint: from, endPoint: to))
            let stops = Color.zones.indices.reversed().map { i in
                Gradient.Stop(color: Color.zones[i], location: 1 - unit((Double(220 - age) * (0.55 + Double(i) * 0.1) - 90) / 90))
            }
            context.stroke(path, with: .linearGradient(Gradient(stops: stops), startPoint: from, endPoint: to),
                           style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            if span != nil, let last = line.last {
                context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(.white))
            }
        }
        .accessibilityLabel("심박 그래프")
    }
}

struct SmallNumber: View {
    let value: String
    let name: String

    var body: some View {
        VStack(spacing: 0) {
            Text(value).text(23, .semibold).monospacedDigit()
            Text(name).text(14).foregroundStyle(Color(0xe6ecf8))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// 종료와 일시정지. 휴식 중에는 바로 시작이 붙는다.
struct Controls: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Binding var isAsking: Bool
    var next: (() -> Void)?

    var body: some View {
        let isPaused = live.flow?.isPaused == true, height = px(next == nil ? 66 : 58)
        HStack(spacing: px(next == nil ? 12 : 9)) {
            Button { isAsking = true } label: {
                Image(systemName: "stop.fill")
                    .text(22)
                    .foregroundStyle(Color(0xff6b61))
                    .frame(width: height, height: height)
                    .background(Color(0x3b1513), in: Circle())
            }
            .buttonStyle(Springy())
            .accessibilityLabel("종료")
            Button { live.togglePause() } label: {
                HStack(spacing: px(8)) {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                    Text(isPaused ? "계속하기" : "일시정지")
                }
                .text(next == nil ? 19 : 16, next == nil ? .bold : .semibold)
                .foregroundStyle(next == nil ? .black : .white)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(next == nil ? .white : theme.control, in: Capsule())
            }
            .buttonStyle(Springy())
            if let next {
                Button(action: next) {
                    Text("바로 시작")
                        .text(16, .bold)
                        .foregroundStyle(theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .background(theme.accent, in: Capsule())
                }
                .buttonStyle(Springy())
            }
        }
    }
}

/// 화면 한가운데에 띄우는 카운트다운.
enum Cue: Hashable { case seconds(Int), reps(Int), go }

struct CueView: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var isStill
    let isTV: Bool
    private var unit: CGFloat { isTV ? u(1.2) : px(0.7) }
    private var isBattle: Bool { Game.stage(live.plan) != nil }

    /// 개수와 남은 시간을 가리지 않는 빈자리.
    private var place: CGSize {
        let isResting = live.flow?.isResting == true, isWeb = Journey.of(live.plan) != nil
        if isTV {
            if isWeb { return CGSize(width: u(230), height: u(200)) }
            return isBattle && !isResting ? CGSize(width: u(-385), height: u(85)) : CGSize(width: u(-70), height: u(-100))
        }
        if isWeb { return CGSize(width: 0, height: px(isResting ? -60 : 165)) }
        if isResting { return CGSize(width: 0, height: px(-28)) }
        return isBattle ? CGSize(width: px(-16), height: px(-46)) : CGSize(width: 0, height: px(62))
    }

    /// 처음 시작할 때는 준비 화면이 이미 크게 센다.
    private var cue: Cue? {
        guard live.stage == .running, let flow = live.flow, !flow.isPaused else { return nil }
        if case .ready = flow.phase { return nil }
        return live.cue
    }

    var body: some View {
        ZStack {
            if let cue {
                sign(cue)
                    .id(cue)
                    .transition(isStill ? .opacity : .asymmetric(insertion: .scale(scale: 1.35).combined(with: .opacity), removal: .opacity))
            }
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.68), value: cue)
        .offset(place)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func sign(_ cue: Cue) -> some View {
        switch cue {
        case .seconds(let left):
            Text("\(left)").font(.system(size: 150 * unit, weight: .bold)).monospacedDigit()
                .frame(width: 216 * unit, height: 216 * unit)
                .background(Color(0x0a1530).opacity(0.88), in: Circle())
                .overlay(Circle().strokeBorder(theme.accent, lineWidth: 9 * unit))
        case .reps(let left): pill(left == 1 ? "마지막 하나!" : "\(left)개 남았어요")
        case .go: pill("시작!")
        }
    }

    private func pill(_ text: String) -> some View {
        Text(text).font(.system(size: (isBattle && !isTV ? 29 : 38) * unit, weight: .heavy)).foregroundStyle(theme.onAccent)
            .padding(.horizontal, 30 * unit).padding(.vertical, 15 * unit)
            .background(theme.accent, in: Capsule())
    }
}
