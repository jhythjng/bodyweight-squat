import SwiftUI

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

/// 아이폰의 대결 장면. 위의 숫자와 아래의 심박 사이에서 싸운다.
struct PhoneDuel: View {
    @Environment(\.theme) private var theme
    let duel: Duel
    let stage: CGRect
    let veil: Double

    var body: some View {
        GeometryReader { area in
            let whole = area.size, box = stage == .zero ? CGRect(x: 0, y: whole.height * 0.4, width: whole.width, height: whole.height * 0.25) : stage
            DuelView(duel: duel, place: .init(center: whole.width / 2 - 6, ground: box.maxY - 14, meter: min(whole.width / 4.7, max(120, box.height + 30) / 2.3)))
        }
        .overlay {
            // 풍경이 밝아도 글자가 읽히게 위와 아래를 어둡게 한다.
            LinearGradient(stops: [.init(color: theme.base.opacity(0.78), location: 0), .init(color: theme.base.opacity(0.55), location: 0.36), .init(color: theme.base.opacity(0), location: 0.5),
                                   .init(color: theme.base.opacity(0), location: 0.62), .init(color: theme.base.opacity(0.6), location: 0.76)], startPoint: .top, endPoint: .bottom)
            if veil > 0 { theme.base.opacity(veil) }
        }
        .accessibilityHidden(true)
    }
}

/// 대결과 휴식. 같은 장면 위에서 이어진다.
struct GameLive: View {
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Binding var isAsking: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            if let flow = live.flow, let stage = Game.stage(flow.plan) {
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
                SoundButton()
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
            VStack(spacing: px(-16)) {
                if isRest {
                    Text(Format.time(flow.remaining(now).rounded(.up))).text(100, .semibold)
                    Text("방금 \(flow.sets.last?.reps ?? 0)개 · 숨을 고르세요").text(20, .semibold)
                } else {
                    Text("\(flow.reps)").text(124, .semibold).modifier(Pop(value: flow.reps))
                    Text(left == 1 ? "마지막 한 방!" : "\(left)개 남음").text(21, .bold)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.updatesFrequently)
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
struct Health: View {
    let left: Int
    let whole: Int
    var height = px(16)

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
        .frame(height: height)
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
