import SwiftUI

/// 게임 첫 화면. 용사, 세계 지도, 고른 스테이지를 한 화면에 담는다.
struct GameView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var chosen = 0
    @Binding var page: Page

    var body: some View {
        let records = library.records, stage = Game.stages[chosen], isOpen = records.isOpen(chosen)
        VStack(spacing: px(10)) {
            HStack {
                Text("게임").text(32, .bold).accessibilityAddTraits(.isHeader)
                Spacer()
                Label("\(records.stars.values.reduce(0, +))/\(Game.stages.count * 3)", systemImage: "star.fill")
                    .text(16, .bold).monospacedDigit().foregroundStyle(theme.accent)
                    .accessibilityLabel("모은 별 \(records.stars.values.reduce(0, +))개, 모두 \(Game.stages.count * 3)개")
            }
            SkiCard(page: $page, height: 76)
            hero(records.level)
            map(records)
            detail(stage, records, isOpen)
            Spacer(minLength: 0)
            if isOpen {
                WideButton(records.stars[chosen] == nil ? "도전하기" : "다시 도전하기") { live.start(stage.plan(library.settings)) }
            } else {
                Text("앞 스테이지를 먼저 깨면 열립니다").text(16, .semibold).foregroundStyle(theme.quiet).frame(minHeight: px(62))
            }
        }
        .onAppear { choose(records.nextStage) }
        .onDisappear { library.visiting = nil }
        .ticks(chosen)
    }

    private func choose(_ stage: Int) {
        chosen = stage
        library.visiting = Game.stages[stage].world.id
    }

    private func hero(_ level: Level) -> some View {
        Button { page = .level } label: {
            HStack(spacing: px(12)) {
                HeroPicture(theme: theme, level: level.number).frame(width: px(58), height: px(62))
                VStack(alignment: .leading, spacing: px(5)) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("레벨 \(level.number)").text(20, .bold).monospacedDigit()
                        Text(level.title).text(14).foregroundStyle(theme.quiet)
                    }
                    LevelBar(part: level.part)
                    Text(level.next.map { "레벨 \($0.level)이 되면 \($0.name)" } ?? "모든 장비를 모았습니다").text(14).foregroundStyle(theme.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .card(14, 10)
        }
        .buttonStyle(Springy())
    }

    private func map(_ records: Records) -> some View {
        let world = chosen / Game.size, first = world * Game.size
        return VStack(spacing: px(6)) {
            HStack {
                RoundButton(symbol: "chevron.left", label: "앞 세계") { choose((world - 1) * Game.size) }.disabled(world == 0).opacity(world == 0 ? 0.35 : 1)
                Spacer()
                VStack(spacing: 0) {
                    Text(Game.worlds[world].name).text(22, .bold)
                    Text("\(world + 1)/\(Game.worlds.count) 세계").text(14).foregroundStyle(theme.quiet)
                }
                Spacer()
                let isLast = world == Game.worlds.count - 1
                RoundButton(symbol: "chevron.right", label: "다음 세계") { choose((world + 1) * Game.size) }.disabled(isLast).opacity(isLast ? 0.35 : 1)
            }
            HStack(spacing: 0) {
                ForEach(first..<first + Game.size, id: \.self) { i in node(i, records).offset(y: px(i % 2 == 0 ? 9 : -9)) }
            }
            .frame(height: px(100))
            .background {
                Canvas { context, size in
                    let w = size.width / Double(Game.size), up = px(9)
                    var path = Path()
                    path.addLines((0..<Game.size).map { CGPoint(x: w * (Double($0) + 0.5), y: size.height / 2 - px(12) + ($0 % 2 == 0 ? up : -up)) })
                    context.stroke(path, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [1, 10]))
                }
            }
        }
        .card(12, 10)
    }

    private func node(_ i: Int, _ records: Records) -> some View {
        let stage = Game.stages[i], stars = records.stars[i], isOpen = records.isOpen(i), isOn = i == chosen
        return Button { choose(i) } label: {
            VStack(spacing: px(3)) {
                ZStack {
                    Circle().fill(stars != nil ? theme.accent : isOpen ? .white : theme.control)
                    if !isOpen { Image(systemName: "lock.fill").text(17, .bold).foregroundStyle(theme.quiet) }
                    else if stage.isBoss { Image(systemName: "crown.fill").text(20, .bold).foregroundStyle(theme.onAccent) }
                    else { Text("\(i % Game.size + 1)").text(21, .bold).foregroundStyle(theme.onAccent) }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: px(48), height: px(48))
                .overlay { if isOn { Circle().stroke(.white, lineWidth: px(3)).padding(px(-5)) } }
                .padding(.top, px(4))
                HStack(spacing: px(1)) {
                    ForEach(0..<3, id: \.self) { n in
                        Image(systemName: n < stars ?? 0 ? "star.fill" : "star").font(.system(size: px(11)))
                            .foregroundStyle(n < stars ?? 0 ? theme.accent : .white.opacity(0.45))
                    }
                }
                .padding(.top, px(4))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(Springy())
        .accessibilityLabel("\(stage.name)\(stage.isBoss ? ", 대장" : "")")
        .accessibilityValue(isOpen ? "별 \(stars ?? 0)개" : "잠김")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func detail(_ stage: Game.Stage, _ records: Records, _ isOpen: Bool) -> some View {
        VStack(spacing: px(6)) {
            HStack {
                Text(stage.name).text(18, .bold)
                Spacer()
                Text("모두 \(stage.reps)개 · 휴식 \(Format.length(stage.rest))").text(14).foregroundStyle(theme.quiet).monospacedDigit()
            }
            HStack(spacing: px(4)) {
                ForEach(stage.monsters.indices, id: \.self) { i in
                    let monster = stage.monsters[i]
                    VStack(spacing: 0) {
                        MonsterPicture(monster: monster, world: stage.world.id).frame(height: px(60))
                            .brightness(isOpen ? 0 : -0.5).saturation(isOpen ? 1 : 0)
                        Text(monster.name).text(13).foregroundStyle(theme.quiet)
                        Text("체력 \(monster.reps)").text(16, .bold).monospacedDigit()
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .card(16, 12)
    }
}

/// 장비를 갖춘 용사. 천천히 앉았다 일어난다.
struct HeroPicture: View {
    @Environment(\.accessibilityReduceMotion) private var isStill
    let theme: Theme
    let level: Int

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { timeline in
            Canvas { context, size in
                let t = isStill ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
                var pen = Pen(g: context)
                pen.g.translateBy(x: size.width / 2, y: size.height / 2)
                if level >= 30 { pen.oval(0, 0, size.width * 0.46, size.height * 0.46, Color(0xfff0a0, 0.2)) }
                Figure.draw(pen, theme, squat: (1 - cos(t * 2 * .pi / 2.8)) / 2, arms: 0, size: size.height, raised: true, level: level, time: t)
            }
        }
        .accessibilityHidden(true)
    }
}

struct LevelBar: View {
    @Environment(\.theme) private var theme
    let part: Double

    var body: some View {
        GeometryReader { area in
            Capsule().fill(.white.opacity(0.15))
            Capsule().fill(theme.accent).frame(width: max(area.size.height, area.size.width * part))
        }
        .frame(height: px(9))
        .accessibilityHidden(true)
    }
}

/// 대결과 휴식. 같은 장면 위에서 이어진다.
struct GameLive: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    let battle: Battle
    @Binding var isAsking: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            if let flow = live.flow, let stage = Game.stage(flow.plan) {
                let _ = battle.set(flow)
                content(flow, stage, live.now)
            }
        }
    }

    private func content(_ flow: WorkoutFlow, _ stage: Game.Stage, _ now: Date) -> some View {
        let index = min(flow.sets.count, stage.monsters.count - 1), monster = stage.monsters[index], isRest = flow.isResting
        let left = isRest ? monster.reps : max(0, monster.reps - flow.reps)
        return VStack(spacing: px(10)) {
            HStack {
                Text(flow.isPaused ? "일시정지됨" : stage.name).text(18, .bold)
                Spacer()
                ConnectionLabel()
            }
            VStack(spacing: px(7)) {
                HStack(alignment: .firstTextBaseline) {
                    Text(isRest ? "다음 상대 · \(monster.name)" : monster.name).text(18, .bold)
                    Spacer()
                    Text("\(index + 1)/\(stage.monsters.count)번째").text(15, .semibold).foregroundStyle(theme.quiet).monospacedDigit()
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Health(left: left, whole: monster.reps)
            }
            .card(16, 11)
            if live.isLost { LostNote() }
            HStack {
                RoundButton(symbol: "minus", label: "한 개 빼기", isDark: true) { live.adjust(-1) }
                Spacer()
                VStack(spacing: px(-4)) {
                    if isRest {
                        Text(Format.time(flow.remaining(now).rounded(.up))).text(72, .semibold)
                        Text("방금 \(flow.sets.last?.reps ?? 0)개 · 숨을 고르세요").text(16, .semibold)
                    } else {
                        Text("\(flow.reps)").text(92, .semibold).modifier(Pop(value: flow.reps))
                        Text(left == 1 ? "마지막 한 방!" : "\(left)개 남음").text(17, .bold)
                    }
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.updatesFrequently)
                Spacer()
                RoundButton(symbol: "plus", label: "한 개 더하기", isDark: true) { live.adjust(1) }
            }
            Color.clear.frame(minHeight: px(150), maxHeight: .infinity).stageMark()
            LiveHeartCard()
            HStack {
                SmallNumber(value: Format.time(flow.elapsed(now)), name: "전체 시간")
                SmallNumber(value: "\(flow.total)개", name: "전체 개수")
                SmallNumber(value: "\(live.kcal)", name: "칼로리")
            }
            if isRest { Controls(isAsking: $isAsking, next: { live.skipRest() }) } else { Controls(isAsking: $isAsking) }
        }
    }
}

/// 상대의 체력. 한 칸이 스쿼트 한 개다.
private struct Health: View {
    let left: Int
    let whole: Int

    var body: some View {
        let part = Double(left) / Double(max(whole, 1)), color = Color(part > 0.5 ? 0x4cd964 : part > 0.25 ? 0xffb02e : 0xff4f5e)
        GeometryReader { area in
            Capsule().fill(.black.opacity(0.5))
            Capsule().fill(color).frame(width: area.size.width * part)
                .animation(.spring(response: 0.25, dampingFraction: 0.85), value: left)
            Path { path in
                for i in 1..<max(whole, 2) {
                    let x = area.size.width * Double(i) / Double(max(whole, 1))
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: area.size.height))
                }
            }
            .stroke(.black.opacity(0.4), lineWidth: 1.5)
        }
        .clipShape(Capsule())
        .frame(height: px(16))
        .accessibilityElement()
        .accessibilityLabel("상대 체력")
        .accessibilityValue("\(whole) 중 \(left)")
    }
}

/// 완료 화면의 별과 경험치.
struct GameReward: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var isStill
    let workout: Workout
    @State private var shown = 0.0

    var body: some View {
        let old = library.records, new = library.records(with: workout), stars = Game.stars(workout)
        let isUp = new.level.number > old.level.number
        let medals = new.medals.filter { medal in medal.isEarned && !old.medals.contains { $0.name == medal.name && $0.isEarned } }
        let gifts = Level.rewards.filter { $0.level > old.level.number && $0.level <= new.level.number }.map(\.name)
        VStack(spacing: px(9)) {
            HStack(spacing: px(6)) {
                ForEach(0..<3, id: \.self) { i in
                    VStack(spacing: px(2)) {
                        Image(systemName: stars[i] ? "star.fill" : "star").text(32)
                            .foregroundStyle(stars[i] ? Color(0xffd23f) : .white.opacity(0.4))
                            .symbolEffect(.bounce, value: isStill ? 0 : shown)
                        Text(["끝까지", "한 개 4초 안", "고른 속도"][i]).text(13).foregroundStyle(stars[i] ? .white : theme.quiet)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(["끝까지 하기", "한 개당 4초 안", "고른 속도"][i])
                    .accessibilityValue(stars[i] ? "별 받음" : "못 받음")
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(isUp ? "레벨 업! \(old.level.number) → \(new.level.number)" : "레벨 \(new.level.number)").text(18, .bold)
                    .foregroundStyle(isUp ? theme.accent : .white)
                Spacer()
                Text("경험치 +\(Game.xp(workout))").text(16, .bold).monospacedDigit()
            }
            LevelBar(part: shown == 0 ? (isUp ? 0 : old.level.part) : new.level.part)
            Text(note(new, gifts, medals)).text(14).foregroundStyle(theme.quiet).lineLimit(2).multilineTextAlignment(.center)
        }
        .card(18, 11)
        .onAppear { withAnimation(isStill ? nil : .easeOut(duration: 1.1).delay(0.8)) { shown = 1 } }
    }

    private func note(_ new: Records, _ gifts: [String], _ medals: [Records.Medal]) -> String {
        var parts = gifts.map { "새 장비 \($0)" }
        if !medals.isEmpty { parts.append("새 메달 " + medals.map(\.name).joined(separator: ", ")) }
        return parts.isEmpty ? new.level.left.map { "경험치 \(grouped($0)) 더 모으면 다음 레벨" } ?? "가장 높은 레벨입니다" : parts.joined(separator: " · ")
    }
}
