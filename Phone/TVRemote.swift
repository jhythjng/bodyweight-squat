import SwiftUI

// 티비에 띄운 동안 아이폰에 나오는 화면들.

/// 티비에 잇는 법.
struct TVGuide: View {
    @EnvironmentObject private var tv: TV
    @Environment(\.theme) private var theme
    let back: () -> Void

    var body: some View {
        VStack(spacing: px(14)) {
            BackTitle(title: "티비로 보기", back: back)
            HStack(spacing: px(14)) {
                Image(systemName: tv.isOn ? "tv.fill" : "tv").text(30).foregroundStyle(tv.isOn ? theme.accent : .white)
                VStack(alignment: .leading, spacing: px(2)) {
                    Text(tv.isOn ? "티비에 연결됐어요" : tv.isWanted ? "아직 연결되지 않았어요" : "넓은 화면을 꺼 두었어요").text(19, .bold)
                    Text(tv.isOn ? "이제 아이폰이 리모컨이에요. 운동을 골라 보세요." : tv.isWanted ? "아래 차례대로 연결하면 티비에 넓은 화면이 나와요." : "연결하면 아이폰 화면이 그대로 비쳐요.").text(15).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .card()
            VStack(alignment: .leading, spacing: px(18)) {
                step(1, "제어 센터를 여세요", "아이폰 화면의 오른쪽 위 모서리에서 아래로 쓸어내려요.")
                step(2, "화면 미러링을 누르세요", "네모 두 개가 겹친 그림이에요.")
                step(3, "애플티비를 고르세요", "아이폰과 애플티비가 같은 와이파이에 있어야 보여요. 티비에 숫자가 나오면 아이폰에 적어 주세요.")
            }
            .card()
            Toggle(isOn: $tv.isWanted) {
                VStack(alignment: .leading, spacing: px(2)) {
                    Text("티비에 넓은 화면 그리기").text(17, .semibold)
                    Text("끄면 아이폰 화면이 그대로 비쳐요.").text(14).foregroundStyle(theme.quiet)
                }
            }
            .tint(theme.accent)
            .card(18, 13)
            Text("에어플레이가 되는 티비도 같은 방법으로 연결해요. 소리도 티비에서 나와요. 끝나면 화면 미러링에서 미러링 중단을 누르세요.")
                .text(14).foregroundStyle(theme.quiet).frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }
    }

    private func step(_ number: Int, _ title: String, _ note: String) -> some View {
        HStack(alignment: .top, spacing: px(13)) {
            Text("\(number)").text(17, .bold).foregroundStyle(theme.onAccent).frame(width: px(32), height: px(32)).background(theme.accent, in: Circle())
            VStack(alignment: .leading, spacing: px(3)) {
                Text(title).text(18, .bold)
                Text(note).text(15).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 스키의 산과 달리기의 코스를 고르는 리모컨. 고른 것은 티비에 바로 보인다.
struct RemotePick: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var web: WebGame
    @Environment(\.theme) private var theme
    let journey: Journey
    let close: () -> Void
    @State private var hears = false

    var body: some View {
        VStack(spacing: px(11)) {
            HStack {
                square("xmark", "닫기", close)
                Spacer()
                Label("티비를 보면서 고르세요", systemImage: "tv.fill").text(15, .semibold)
                Spacer()
                square("speaker.wave.2.fill", "소리 설정") { hears = true }
            }
            if let menu = web.menu { choices(menu) } else {
                Spacer()
                ProgressView().controlSize(.large).tint(.white)
                Text("티비에 화면을 만드는 중").text(18, .bold)
                Spacer()
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .sheet(isPresented: $hears) { SoundPanel() }
    }

    private func square(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).text(18, .bold).frame(width: max(44, px(46)), height: max(44, px(46)))
                .background(theme.control, in: RoundedRectangle(cornerRadius: px(16)))
        }
        .buttonStyle(Springy())
        .accessibilityLabel(label)
    }

    @ViewBuilder private func choices(_ menu: WebGame.Menu) -> some View {
        let done = library.records.courses(journey)
        VStack(spacing: px(5)) {
            ForEach(journey.names.indices, id: \.self) { i in
                let isOn = i == menu.course
                Button { web.pick(.init(course: i)) } label: {
                    HStack(spacing: px(8)) {
                        Text(journey.names[i]).text(18, .bold)
                        if menu.grades.indices.contains(i) { Text(menu.grades[i]).text(14).opacity(0.85) }
                        Spacer()
                        if done.contains(i) { Image(systemName: "checkmark.circle.fill").text(16).accessibilityLabel("끝냄") }
                        Text("\(journey.reps[i])개").text(17, .bold).monospacedDigit()
                    }
                    .foregroundStyle(isOn ? theme.onAccent : .white)
                    .padding(.horizontal, px(16))
                    .frame(maxWidth: .infinity, minHeight: max(44, px(47)))
                    .background(isOn ? theme.accent : theme.card, in: RoundedRectangle(cornerRadius: px(16)))
                }
                .buttonStyle(Springy())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(journey.names[i]), 스쿼트 \(journey.reps[i])개\(done.contains(i) ? ", 끝냄" : "")")
                .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            }
        }
        .ticks(menu.course)
        Spacer(minLength: 0)
        row("난이도", menu.levels, menu.level) { .init(level: $0) }
        row("주인공", menu.people, menu.hero) { .init(hero: $0) }
        row("풍경", menu.themes, menu.theme) { .init(theme: $0) }
        Spacer(minLength: 0)
        HStack {
            Text(menu.plan)
            Spacer()
            Text(menu.time)
        }
        .text(16, .bold)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .card(18, 12)
        WideButton("출발") { web.pick(.init(start: true)) }
    }

    private func row(_ name: String, _ names: [String], _ value: Int, _ make: @escaping (Int) -> WebGame.Pick) -> some View {
        VStack(alignment: .leading, spacing: px(4)) {
            Text(name).text(14, .semibold).foregroundStyle(theme.quiet).padding(.leading, px(6))
            Segments(choices: names.enumerated().map { ($0.offset, $0.element) }, value: Binding(get: { value }, set: { web.pick(make($0)) }))
        }
    }
}

/// 게임 소리. 운동을 멈추지 않고 바꾼다.
private struct SoundPanel: View {
    @EnvironmentObject private var web: WebGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: px(16)) {
            Text("소리").text(24, .bold)
            Text("스쿼트할 때").text(16, .bold)
            Segments(choices: [("mel", "멜로디"), ("call", "구호"), ("num", "숫자"), ("off", "끔")],
                     value: Binding(get: { web.menu?.rep ?? "mel" }, set: { web.pick(.init(rep: $0)) }))
            Text("둘레 소리").text(16, .bold)
            VolumeBar()
            WideButton("닫기", .white) { dismiss() }
        }
        .padding(px(22))
        .foregroundStyle(.white)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(theme.base.ignoresSafeArea())
        .presentationDetents([.height(px(370))])
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

/// 바람과 둘레 소리의 크기. 0은 끔, 50은 원래 크기.
private struct VolumeBar: View {
    @EnvironmentObject private var web: WebGame
    @State private var value: Double?

    var body: some View {
        let shown = value ?? Double(web.menu?.vol ?? 50)
        HStack(spacing: px(12)) {
            Image(systemName: shown == 0 ? "speaker.slash.fill" : "speaker.fill").text(16).frame(width: px(24))
            Slider(value: Binding(get: { shown }, set: {
                value = $0
                web.pick(.init(vol: Int($0)))
            }), in: 0...100, step: 5) { isMoving in if !isMoving { value = nil } }
                .accessibilityLabel("둘레 소리 크기")
            Text(shown == 0 ? "끔" : "\(Int(shown))%").text(16, .bold).monospacedDigit().frame(width: px(52), alignment: .trailing)
        }
        .frame(minHeight: 44)
    }
}

/// 운동과 휴식의 리모컨. 모든 운동이 같이 쓴다.
struct RemoteView: View {
    @EnvironmentObject private var live: LiveWorkout
    @EnvironmentObject private var web: WebGame
    @Environment(\.theme) private var theme
    @Binding var isAsking: Bool
    @State private var hears = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            if let flow = live.flow { content(flow, live.now) }
        }
        .sheet(isPresented: $hears) { SoundPanel() }
    }

    private func content(_ flow: WorkoutFlow, _ now: Date) -> some View {
        let isRest = flow.isResting, plan = flow.plan
        // 게임에서는 개수를 고치지 않는다. 끝난 뒤 기록 화면에서 고친다.
        let isGame = web.web != nil || Game.stage(plan) != nil
        return VStack(spacing: px(14)) {
            HStack {
                Label(flow.isPaused ? "일시정지됨" : plan.title, systemImage: "tv.fill").text(18, .bold).lineLimit(1)
                Spacer()
                ConnectionLabel()
                if web.web != nil {
                    Button { hears = true } label: {
                        Image(systemName: "speaker.wave.2.fill").text(17, .bold).frame(width: 44, height: 44).background(theme.control, in: Circle())
                    }
                    .buttonStyle(Springy())
                    .accessibilityLabel("소리 설정")
                }
            }
            .frame(minHeight: 44)
            if live.isLost { LostNote() }
            Spacer(minLength: 0)
            VStack(spacing: px(4)) {
                Text(isRest ? "휴식" : plan.hasSets ? "\(flow.setNumber)\(plan.unit) / 총 \(plan.goals.count)\(plan.isTimed ? "번" : "세트")" : "지금까지")
                    .text(20, .bold).foregroundStyle(theme.quiet)
                HStack {
                    if !isGame {
                        RoundButton(symbol: "minus", label: "한 개 빼기") { live.adjust(-1) }
                        Spacer()
                    }
                    Group {
                        if isRest || plan.isTimed {
                            Text(Format.time(flow.remaining(now).rounded(.up)))
                        } else {
                            Text("\(flow.reps)").modifier(Pop(value: flow.reps))
                        }
                    }
                    .text(isRest || plan.isTimed ? isGame ? 128 : 92 : isGame ? 200 : 150, .semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(height: px(isGame ? 200 : 160))
                    if !isGame {
                        Spacer()
                        RoundButton(symbol: "plus", label: "한 개 더하기") { live.adjust(1) }
                    }
                }
                Text(note(flow)).text(isGame ? 26 : 22, .bold)
            }
            .monospacedDigit()
            .accessibilityElement(children: .contain)
            Spacer(minLength: 0)
            LiveHeartCard()
            if isRest {
                if let menu = web.menu, web.web != nil {
                    VStack(alignment: .leading, spacing: px(4)) {
                        Text("다음 세트 풍경").text(14, .semibold).foregroundStyle(theme.quiet).padding(.leading, px(6))
                        Segments(choices: menu.themes.enumerated().map { ($0.offset, $0.element) },
                                 value: Binding(get: { menu.next }, set: { web.pick(.init(next: $0)) }))
                    }
                }
                WideButton("15초 더 쉬기", .plain) { live.extendRest(15) }
                Controls(isAsking: $isAsking, next: { live.skipRest() })
            } else {
                HStack {
                    SmallNumber(value: Format.time(flow.elapsed(now)), name: "전체 시간")
                    SmallNumber(value: "\(flow.total)개", name: "전체 개수")
                    SmallNumber(value: "\(live.kcal)", name: "칼로리")
                }
                Controls(isAsking: $isAsking)
            }
        }
    }

    private func note(_ flow: WorkoutFlow) -> String {
        if flow.isResting { return "방금 \(flow.sets.last?.reps ?? 0)개 했어요" }
        switch flow.goal {
        case .reps(let goal): return goal - flow.reps == 1 ? "마지막 한 개!" : "\(max(0, goal - flow.reps))개 남았어요"
        case .time: return "\(flow.reps)개 했어요"
        case .free: return "개"
        }
    }
}

/// 게임의 마지막 장면이 티비에 나오는 동안.
struct LastScene: View {
    @EnvironmentObject private var web: WebGame

    var body: some View {
        VStack(spacing: px(12)) {
            Spacer()
            Image(systemName: "tv.fill").text(54)
            Text("티비를 보세요").text(30, .bold)
            Text("마지막 장면이 나오고 있어요.").text(17)
            Spacer()
            WideButton("기록 보기", .white) { web.finish() }
        }
    }
}
