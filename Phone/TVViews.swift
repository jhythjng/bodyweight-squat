import SwiftUI

// 티비에 나오는 화면들. 누를 것은 없고, 모두 아이폰에서 누른다.

private extension View {
    /// 가장자리 안쪽 자리.
    func safe() -> some View { padding(.horizontal, u(60)).padding(.vertical, u(44)) }

    func board(_ theme: Theme, _ h: CGFloat = 24, _ v: CGFloat = 16) -> some View {
        padding(.horizontal, u(h)).padding(.vertical, u(v)).background(theme.card, in: RoundedRectangle(cornerRadius: u(26)))
    }
}

private struct Bar: View {
    let part: Double
    let color: Color
    var height: CGFloat = 12

    var body: some View {
        GeometryReader { area in
            Capsule().fill(.white.opacity(0.18))
            Capsule().fill(color).frame(width: area.size.width * min(1, max(0, part)))
        }
        .frame(height: u(height))
    }
}

/// 운동하지 않을 때. 다음에 할 게임을 보여 준다.
struct TVHome: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme

    var body: some View {
        let records = library.records, level = records.level
        ZStack {
            TVScene(theme: Theme.of(library.settings.theme), cast: .none, veil: 0.35)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("맨몸스쿼트").big(28, .bold)
                    Spacer()
                    VStack(alignment: .trailing, spacing: u(8)) {
                        Text("레벨 \(level.number)  \(level.title)").big(24, .bold).monospacedDigit()
                        Bar(part: level.part, color: theme.accent, height: 10).frame(width: u(260))
                    }
                }
                Spacer()
                Text("아이폰에서 운동을 고르세요").big(54, .bold)
                Text("오늘 \(records.today)개 했어요 · 하루 목표 \(library.settings.dailyGoal)개").big(26).monospacedDigit().padding(.top, u(8))
                Spacer()
                HStack(spacing: u(24)) {
                    ForEach(LobbyView.games(records).prefix(3)) { card($0, level.number) }
                }
            }
            .safe()
        }
    }

    private func card(_ game: GameEntry, _ level: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GamePicture(picture: game.picture, level: level).frame(height: u(196))
            VStack(alignment: .leading, spacing: u(4)) {
                Text(game.name).big(28, .bold)
                Text(game.next.map { "다음은 \($0)" } ?? "모두 끝냈어요").big(21, .medium).foregroundStyle(theme.quiet).monospacedDigit()
                HStack(spacing: u(6)) {
                    ForEach(game.parts.indices, id: \.self) { Bar(part: game.parts[$0], color: theme.accent, height: 9) }
                }
                .padding(.top, u(8))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, u(20))
            .padding(.top, u(12))
            .padding(.bottom, u(20))
        }
        .background(theme.card)
        .clipShape(RoundedRectangle(cornerRadius: u(28)))
    }
}

/// 몬스터 대결의 스테이지를 고르는 동안. 아이폰에서 고른 것을 따라간다.
struct TVStages: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    let stage: Game.Stage

    var body: some View {
        let theme = Theme.of(stage.world.id), records = library.records, world = stage.id / Game.size
        ZStack(alignment: .leading) {
            Color.clear
                .onAppear { live.duel.show(stage, level: records.level.number, isLineup: true) }
                .onChange(of: stage.id) { live.duel.show(stage, level: records.level.number, isLineup: true) }
            VStack(alignment: .leading, spacing: 0) {
                Text("어디로 떠날까요?").big(28, .bold)
                HStack(alignment: .firstTextBaseline, spacing: u(16)) {
                    Text(stage.world.name).big(76, .bold)
                    Text(StagesView.grades[world]).big(28, .bold).foregroundStyle(theme.accent)
                }
                .padding(.top, u(12))
                HStack(spacing: u(8)) {
                    ForEach(world * Game.size..<(world + 1) * Game.size, id: \.self) { i in chip(i, records, theme) }
                }
                .padding(.top, u(12))
                Spacer(minLength: u(16))
                Text("상대 \(stage.monsters.count)명, 모두 \(stage.reps)개").big(32, .bold)
                VStack(spacing: u(6)) {
                    ForEach(stage.monsters.indices, id: \.self) { i in
                        HStack {
                            Text(stage.monsters[i].name)
                            Spacer()
                            Text("\(stage.monsters[i].reps)개").fontWeight(.bold)
                        }
                        .big(25, .medium)
                    }
                }
                .padding(.top, u(10))
                Text("사이마다 \(Int(stage.rest))초씩 쉬어요").big(22, .medium).foregroundStyle(theme.quiet).padding(.top, u(8))
                Spacer(minLength: u(16))
                Text("아이폰에서 고르고 출발을 누르세요").big(24)
            }
            .monospacedDigit()
            .frame(width: u(410), alignment: .leading)
            .safe()
        }
    }

    private func chip(_ i: Int, _ records: Records, _ theme: Theme) -> some View {
        let isOn = i == stage.id, stars = records.stars[i]
        return VStack(spacing: 0) {
            Text(Game.stages[i].isBoss ? "대장" : "\(i % Game.size + 1)").big(26, .bold)
            HStack(spacing: u(1)) {
                ForEach(0..<3, id: \.self) { s in
                    Image(systemName: s < stars ?? 0 ? "star.fill" : "star").font(.system(size: u(13), weight: .bold))
                }
            }
            .foregroundStyle(isOn ? Color(0x8a5200) : stars == nil ? theme.quiet : theme.accent)
        }
        .foregroundStyle(isOn ? Color(0x10244f) : .white)
        .frame(maxWidth: .infinity, minHeight: u(68))
        .background(isOn ? .white : theme.card, in: RoundedRectangle(cornerRadius: u(18)))
    }
}

/// 워치를 여는 동안과 시작 전 3초.
struct TVReady: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            if Game.stage(live.plan) == nil { TVScene(theme: theme, cast: .none, veil: 0.5) }
            if let flow = live.flow {
                TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                    let left = Int(flow.remaining(live.now).rounded(.up))
                    VStack(spacing: 0) {
                        Text("자세를 잡으세요").big(42, .bold)
                        Text("\(max(1, left))").big(340)
                            .contentTransition(.numericText(countsDown: true))
                            .animation(.spring(duration: 0.4), value: left)
                        Text(flow.plan.title).big(30)
                    }
                }
            } else {
                VStack(spacing: u(18)) {
                    ProgressView().controlSize(.extraLarge).tint(.white)
                    Text("워치를 여는 중").big(52, .bold)
                    Text("워치를 차고 잠금을 풀어 주세요").big(30)
                }
            }
        }
    }
}

/// 지금 세트의 큰 숫자와 그 아래 설명. 모든 운동에서 같은 자리다.
private struct Count: View {
    let title: String
    let value: String
    let note: String
    var pop = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).big(32, .bold)
            Text(value).big(value.count > 3 ? 160 : 220).modifier(Pop(value: pop))
                .padding(.vertical, u(value.count > 3 ? 0 : -22))
            Text(note).big(36, .bold)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .monospacedDigit()
        .frame(width: u(470), alignment: .leading)
    }
}

/// 심박. 쉬는 동안에는 얼마나 내려갔는지 보여 준다.
private struct HeartBoard: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    let flow: WorkoutFlow

    var body: some View {
        let age = flow.plan.age, rate = live.isLost ? nil : live.heartRate, zones = HeartZones(age: age)
        let zone = rate.map { zones.index(Double($0)) }, drop = max(0, (live.restStart ?? 0) - (rate ?? 0))
        let isReady = Double(rate ?? 999) < Double(220 - age) * 0.7
        VStack(spacing: u(12)) {
            HStack(spacing: u(12)) {
                BeatingHeart(rate: rate, age: age, size: u(34) / screenScale)
                Text(rate.map(String.init) ?? "--").big(64).monospacedDigit()
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    if let zone {
                        Text(!flow.isResting ? HeartZones.names[zone] : drop > 0 ? "\(drop) 내려감" : "회복 시작").big(26, .bold)
                            .foregroundStyle(flow.isResting ? .white : Color.zones[zone])
                        Text(!flow.isResting ? HeartZones.advice[zone] : isReady ? "시작해도 좋아요" : "아직 쉬세요").big(21, .medium)
                            .foregroundStyle(flow.isResting && isReady ? Color(0x4cd964) : .white)
                    } else {
                        Text("심박 기다리는 중").big(24, .bold)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            GeometryReader { area in
                HStack(spacing: u(4)) {
                    ForEach(Color.zones.indices, id: \.self) { Capsule().fill(Color.zones[$0].opacity($0 == zone ? 1 : 0.3)) }
                }
                if let rate {
                    Circle().fill(.white).overlay { Circle().strokeBorder(.black, lineWidth: u(4)) }.frame(width: u(22), height: u(22))
                        .position(x: area.size.width * min(0.98, max(0.02, (Double(rate) / Double(220 - age) - 0.5) * 2)), y: u(6))
                }
            }
            .frame(height: u(12))
        }
        .board(theme)
        .frame(width: u(440))
    }
}

private struct Stats: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    let flow: WorkoutFlow
    let now: Date

    var body: some View {
        HStack(spacing: u(30)) {
            number(Format.time(flow.elapsed(now)), "전체 시간")
            number("\(flow.total)개", "전체 개수")
            number("\(live.kcal)", "칼로리")
        }
        .board(theme, 28, 12)
    }

    private func number(_ value: String, _ name: String) -> some View {
        VStack(spacing: 0) {
            Text(value).big(36).monospacedDigit()
            Text(name).big(20, .medium).foregroundStyle(theme.quiet)
        }
        .fixedSize()
    }
}

/// 세트마다 한 칸. 많으면 여러 줄로 놓는다.
private struct Sets: View {
    @Environment(\.theme) private var theme
    let flow: WorkoutFlow

    var body: some View {
        let goals = flow.plan.goals, columns = goals.count > 12 ? 6 : goals.count > 5 ? 4 : goals.count, width: CGFloat = columns > 4 ? 78 : 104
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(u(width)), spacing: u(8)), count: columns), alignment: .trailing, spacing: u(8)) {
            ForEach(goals.indices, id: \.self) { i in
                let isDone = i < flow.sets.count, isNow = i == flow.sets.count, shape = RoundedRectangle(cornerRadius: u(18))
                VStack(spacing: 0) {
                    if columns < 6 { Text("\(i + 1)\(flow.plan.unit)").big(20, .medium) }
                    HStack(spacing: u(5)) {
                        Text(label(i, isDone))
                        if isDone { Image(systemName: "checkmark") }
                    }
                    .big(24, .bold)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isNow && !flow.isResting ? .black : isDone || isNow ? .white : theme.quiet)
                .frame(width: u(width), height: u(columns < 6 ? 70 : 48))
                .background(isNow && !flow.isResting ? .white : isDone ? theme.control : theme.card, in: shape)
                .overlay { if isNow, flow.isResting { shape.strokeBorder(.white, lineWidth: u(3)) } }
            }
        }
        .fixedSize()
        .monospacedDigit()
    }

    private func label(_ i: Int, _ isDone: Bool) -> String {
        if isDone { return "\(flow.sets[i].reps)개" }
        switch flow.plan.goals[i] {
        case .reps(let reps): return "\(reps)개"
        case .time(let seconds): return Format.time(seconds)
        case .free: return ""
        }
    }
}

/// 게임이 아닌 운동. 한 개마다 한 칸 올라간다.
struct TVLive: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @State private var climb = Climb()

    var body: some View {
        ZStack {
            TVScene(theme: theme, cast: .climb(climb), isPaused: live.flow?.isPaused == true)
            TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                if let flow = live.flow {
                    let now = live.now
                    let _ = climb.set(flow, now)
                    content(flow, now)
                }
            }
        }
    }

    private func content(_ flow: WorkoutFlow, _ now: Date) -> some View {
        let plan = flow.plan
        return ZStack {
            VStack(alignment: .leading, spacing: 0) {
                if plan.isTimed {
                    Count(title: title(flow), value: Format.time(flow.remaining(now).rounded(.up)), note: "\(flow.reps)개 했어요")
                } else {
                    Count(title: title(flow), value: "\(flow.reps)", note: note(flow), pop: flow.reps)
                }
                if !plan.isFree { Bar(part: flow.part(now), color: theme.accent).frame(width: u(440)).padding(.top, u(16)) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            HeartBoard(flow: flow).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            if plan.hasSets { Sets(flow: flow).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing) }
            Stats(flow: flow, now: now).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .safe()
    }

    private func title(_ flow: WorkoutFlow) -> String {
        flow.plan.hasSets ? "\(flow.setNumber)\(flow.plan.unit) / 총 \(flow.plan.goals.count)\(flow.plan.isTimed ? "번" : "세트")" : flow.plan.title
    }

    private func note(_ flow: WorkoutFlow) -> String {
        guard case .reps(let goal) = flow.goal else { return flow.lastPace.map { "한 개에 \(Format.pace($0))초" } ?? "편하게 하세요" }
        let left = goal - flow.reps
        return left == 1 ? "마지막 한 개!" : "\(max(0, left))개 남았어요"
    }
}

struct TVRest: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60)) { _ in
            if let flow = live.flow { content(flow, live.now) }
        }
    }

    private func content(_ flow: WorkoutFlow, _ now: Date) -> some View {
        let plan = flow.plan, left = flow.remaining(now), whole = max(plan.rest(after: flow.setNumber), left, 1), passed = whole - left
        let next = flow.setNumber + 1
        return ZStack {
            LinearGradient(colors: [theme.control, theme.base], startPoint: .topTrailing, endPoint: .bottomLeading)
            RestScene(theme: theme, time: passed, left: left / whole, isStill: isStill)
                .frame(width: u(470), height: u(470))
                .padding(.trailing, u(92)).padding(.top, u(20))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .grayscale(flow.isPaused ? 1 : 0)
            ZStack {
                VStack(alignment: .leading, spacing: u(14)) {
                    Count(title: "휴식", value: Format.time(left.rounded(.up)),
                          note: isStill ? "천천히 숨을 고르세요" : passed.truncatingRemainder(dividingBy: 8) < 4 ? "들이쉬세요" : "내쉬세요")
                    Text("방금 \(flow.sets.last?.reps ?? 0)개 했어요").big(28)
                    Text("다음은 \(next == plan.goals.count ? "마지막 " : "")\(next)\(plan.unit), \(goal(plan, next))").big(28)
                }
                .monospacedDigit()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                HeartBoard(flow: flow).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                Stats(flow: flow, now: now).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
            .safe()
        }
    }

    private func goal(_ plan: Plan, _ number: Int) -> String {
        guard plan.goals.indices.contains(number - 1) else { return "" }
        switch plan.goals[number - 1] {
        case .reps(let reps): return "\(reps)개"
        case .time(let seconds): return Format.length(seconds)
        case .free: return ""
        }
    }
}

/// 몬스터 대결의 장면. 고를 때부터 끝날 때까지 하나를 계속 써서 화면이 바뀔 때 깜박이지 않는다.
/// 입체 장면에 티비의 글자가 읽히게 왼쪽을 어둡게 덮는다.
struct TVDuel: View {
    let theme: Theme
    let duel: Duel
    var veil = 0.0
    var isLineup = false

    var body: some View {
        DuelView(duel: duel, place: .init(center: u(isLineup ? 762 : 800), ground: u(isLineup ? 590 : 566), meter: u(isLineup ? 130 : 150)), isTV: true)
            .overlay {
                LinearGradient(stops: [.init(color: theme.base.opacity(0.8), location: 0), .init(color: theme.base.opacity(0.6), location: 0.2), .init(color: theme.base.opacity(0), location: 0.4)],
                               startPoint: .leading, endPoint: .trailing)
                if veil > 0 { theme.base.opacity(veil) }
            }
    }
}

/// 몬스터 대결과 그 사이 휴식의 글자.
struct TVBattle: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            if let flow = live.flow, let stage = Game.stage(flow.plan) { content(flow, stage, live.now) }
        }
    }

    private func content(_ flow: WorkoutFlow, _ stage: Game.Stage, _ now: Date) -> some View {
        let index = min(flow.sets.count, stage.monsters.count - 1), monster = stage.monsters[index], isRest = flow.isResting
        let left = isRest ? monster.reps : max(0, monster.reps - flow.reps)
        return ZStack {
            VStack(alignment: .leading, spacing: u(12)) {
                if isRest {
                    Count(title: "\(stage.name) · 휴식", value: Format.time(flow.remaining(now).rounded(.up)), note: "숨을 고르세요")
                    Text("방금 \(flow.sets.last?.reps ?? 0)개 했어요").big(28).monospacedDigit()
                } else {
                    Count(title: stage.name, value: "\(flow.reps)", note: left == 1 ? "마지막 한 방!" : "\(left)개 남았어요", pop: flow.reps)
                }
            }
            .overlay(alignment: .topTrailing) {
                if !isRest, live.duel.combo > 1 {
                    Text("콤보 \(live.duel.combo)").big(30, .heavy).monospacedDigit().foregroundStyle(theme.accent)
                        .padding(.horizontal, u(20)).padding(.vertical, u(7)).background(.black.opacity(0.5), in: Capsule())
                        .padding(.trailing, u(80))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            VStack(spacing: u(10)) {
                HStack(alignment: .firstTextBaseline) {
                    Text(isRest ? "다음 상대 · \(monster.name)" : monster.name).big(30, .bold)
                    Spacer()
                    Text("\(index + 1)/\(stage.monsters.count)번째").big(24).foregroundStyle(theme.quiet).monospacedDigit()
                }
                Health(left: left, whole: monster.reps, height: u(24))
            }
            .board(theme, 24, 14)
            .frame(width: u(620))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            HeartBoard(flow: flow).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            Stats(flow: flow, now: now).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .safe()
    }
}

/// 끝난 뒤. 저장은 아이폰에서 한다.
struct TVDone: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { area in
            let isGame = Game.stage(live.plan) != nil
            // 대결은 싸우던 장면 위에 그대로 얹는다.
            if !isGame { LinearGradient(colors: [theme.control, theme.base], startPoint: .topTrailing, endPoint: .bottomLeading) }
            if let workout = live.result {
                let records = library.records(with: workout)
                if !isGame { Celebration(theme: theme, level: 1, center: CGPoint(x: area.size.width * 0.75, y: area.size.height * 0.5)) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(title(workout)).big(58, .bold).lineLimit(1).minimumScaleFactor(0.6)
                    Text(detail(workout)).big(28, .medium).foregroundStyle(theme.quiet).padding(.top, u(6))
                    HStack(alignment: .firstTextBaseline, spacing: u(12)) {
                        Text("\(workout.reps)").big(200)
                        Text("개").big(50, .bold)
                    }
                    if isGame { stars(Game.stars(workout)).padding(.bottom, u(18)) }
                    HStack(spacing: u(44)) {
                        number(Format.time(workout.duration), "시간")
                        number("\(Int(workout.energy.rounded()))", "칼로리")
                        if let rate = workout.heartRate { number("\(rate)", "평균 심박") }
                    }
                    Spacer(minLength: 0)
                    level(library.records.level, records.level, workout)
                    Text("아이폰에서 저장을 눌러 주세요").big(26, .bold).padding(.top, u(18))
                }
                .monospacedDigit()
                .frame(width: u(isGame ? 440 : 620), alignment: .leading)
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .safe()
            }
        }
    }

    private func title(_ workout: Workout) -> String {
        if Game.stage(workout.plan) != nil { return workout.passes ? "스테이지 클리어!" : "여기까지! 다시 도전해요" }
        if let journey = Journey.of(workout.plan) { return !journey.isGame ? "수고했어요!" : workout.passes ? "\(workout.title) 완주!" : "오늘은 여기까지!" }
        return "잘하셨습니다"
    }

    private func detail(_ workout: Workout) -> String {
        switch Journey.of(workout.plan) {
        case .ski?: return "\(grouped(workout.reps * 10))m 내려왔습니다"
        case .run?: return "장애물 \(workout.reps)개를 넘었습니다"
        case .sky?, .tour?: return "\(grouped(Journey.climbed(workout)))m 날아올랐습니다"
        case .press?: return workout.pressed
        default: return workout.title
        }
    }

    private func stars(_ stars: [Bool]) -> some View {
        HStack(spacing: u(14)) {
            ForEach(stars.indices, id: \.self) { i in
                Image(systemName: stars[i] ? "star.fill" : "star").big(52).foregroundStyle(stars[i] ? Color(0xffd23f) : .white.opacity(0.4))
            }
        }
    }

    private func number(_ value: String, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).big(46)
            Text(name).big(22, .medium).foregroundStyle(theme.quiet)
        }
    }

    private func level(_ old: Level, _ new: Level, _ workout: Workout) -> some View {
        let isUp = new.number > old.number
        return VStack(spacing: u(10)) {
            HStack {
                Text(isUp ? "레벨 업! \(old.number) → \(new.number)" : "레벨 \(new.number)").big(26, .bold).foregroundStyle(isUp ? theme.accent : .white)
                Spacer()
                Text("경험치 +\(Game.xp(workout))").big(24, .bold)
            }
            Bar(part: new.part, color: theme.accent)
        }
        .frame(width: u(520))
    }
}
