import SwiftUI

struct HomeView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @Binding var page: Page

    var body: some View {
        let records = library.records, settings = library.settings
        VStack(alignment: .leading, spacing: px(14)) {
            VStack(alignment: .leading, spacing: 0) {
                Text(Date().formatted(.dateTime.month(.wide).day().weekday(.wide).locale(Locale(identifier: "ko_KR"))))
                    .text(14).foregroundStyle(theme.quiet)
                Text("오늘").text(32, .bold).accessibilityAddTraits(.isHeader)
            }
            let hero = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: px(14))) : AnyLayout(HStackLayout(spacing: px(20)))
            hero {
                ProgressRing(part: Double(records.today) / Double(settings.dailyGoal), size: 112) {
                    VStack(spacing: 0) {
                        Text("\(records.today)").text(42, .semibold).monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                        Text("/\(settings.dailyGoal)개").text(14).foregroundStyle(theme.quiet)
                    }
                    .padding(px(10))
                }
                VStack(alignment: .leading, spacing: px(10)) {
                    fact("\(records.streak)일", "연속으로 했습니다") { page = .stats }
                    fact("레벨 \(records.level.number)", records.level.left.map { "경험치 \(grouped($0)) 더 모으면 다음" } ?? "가장 높은 레벨입니다") { page = .level }
                }
            }
            .padding(.horizontal, px(4))
            SkiCard(page: $page, height: 104)
            next
            Button { page = .stats } label: {
                VStack(spacing: px(10)) {
                    HStack {
                        Text("최근 18주").text(16, .bold)
                        Spacer()
                        Text("\(records.daily.filter { $0 > 0 }.count)일 · \(grouped(records.daily.reduce(0, +)))개")
                            .text(14).foregroundStyle(theme.quiet)
                    }
                    HeatMap(daily: records.daily)
                }
                .card()
            }
            .buttonStyle(Springy())
            Button { page = .medals } label: {
                HStack(spacing: px(4)) {
                    Text("메달").text(16, .bold)
                    Spacer()
                    let earned = records.medals.filter(\.isEarned)
                    if earned.isEmpty { Text("첫 스쿼트를 하면 받습니다").text(14).foregroundStyle(theme.quiet) }
                    ForEach(earned.suffix(4)) { Badge(medal: $0, size: 42) }
                }
                .frame(minHeight: px(42))
                .card(18, 11)
            }
            .buttonStyle(Springy())
            Spacer(minLength: 0)
        }
    }

    private func fact(_ value: String, _ note: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text(value).text(30, .semibold).monospacedDigit()
                Text(note).text(14).foregroundStyle(theme.quiet)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .buttonStyle(Springy())
    }

    private var next: some View {
        let settings = library.settings, program = Program.all.first { $0.id == settings.program } ?? Program.all[0]
        let index = settings.steps[program.id] ?? 0
        return HStack {
            Button { page = .days(program.id) } label: {
                VStack(alignment: .leading, spacing: px(2)) {
                    Text(program.name).text(18, .bold)
                    Text(program.days.indices.contains(index) ? "이어서 할 \(index + 1)단계 · \(program.days[index].label)" : "모두 완료했습니다")
                        .text(14).foregroundStyle(theme.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(Springy())
            Button {
                if let plan = program.plan(index, settings: settings) { live.start(plan) } else { page = .days(program.id) }
            } label: {
                Text(program.days.indices.contains(index) ? "시작" : "보기")
                    .text(16, .bold)
                    .fixedSize()
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, px(18))
                    .frame(minHeight: max(44, px(44)))
                    .background(theme.accent, in: Capsule())
            }
            .buttonStyle(Springy())
        }
        .card(18, 11)
    }
}

/// 하루를 한 칸으로. 많이 한 날일수록 밝다.
private struct HeatMap: View {
    @Environment(\.theme) private var theme
    let daily: [Int]

    var body: some View {
        HStack(spacing: px(4)) {
            ForEach(0..<daily.count / 7, id: \.self) { week in
                VStack(spacing: px(4)) {
                    ForEach(0..<7, id: \.self) { day in
                        let reps = daily[week * 7 + day]
                        RoundedRectangle(cornerRadius: px(3.5))
                            .fill(reps == 0 ? .white.opacity(0.08) : theme.accent.opacity(reps < 25 ? 0.38 : reps < 40 ? 0.68 : 1))
                            .frame(maxWidth: .infinity)
                            .frame(height: px(7.5))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct SquatView: View {
    @Binding var page: Page
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme

    var body: some View {
        let settings = $library.settings
        VStack(spacing: px(14)) {
            HStack {
                Text("스쿼트").text(32, .bold).accessibilityAddTraits(.isHeader)
                Spacer()
                watch
            }
            press
            Segments(choices: [(.reps, "개수"), (.interval, "인터벌"), (.time, "시간"), (.free, "자유")], value: settings.mode)
            Spacer(minLength: 0)
            SquattingPerson(theme: theme).frame(height: px(170))
            Group {
                switch library.settings.mode {
                case .reps:
                    VStack(spacing: 0) {
                        StepRow(title: "한 세트", value: settings.reps, step: 5, range: 5...50) { "\($0)개" }
                        RowLine()
                        StepRow(title: "세트 수", value: settings.sets, step: 1, range: 1...10) { "\($0)세트" }
                        RowLine()
                        StepRow(title: "휴식", value: settings.rest, step: 15, range: 15...180) { Format.length(Double($0)) }
                    }
                    .card(18, 4)
                case .interval:
                    VStack(spacing: 0) {
                        StepRow(title: "운동", value: settings.work, step: 5, range: 10...180) { Format.length(Double($0)) }
                        RowLine()
                        StepRow(title: "휴식", value: settings.pause, step: 5, range: 5...120) { Format.length(Double($0)) }
                        RowLine()
                        StepRow(title: "반복", value: settings.rounds, step: 1, range: 2...20) { "\($0)번" }
                    }
                    .card(18, 4)
                case .time:
                    VStack(spacing: px(8)) {
                        HStack(spacing: px(22)) {
                            RoundButton(symbol: "minus", label: "시간 줄이기") { library.settings.minutes = max(1, library.settings.minutes - 1) }
                            HStack(alignment: .firstTextBaseline, spacing: px(4)) {
                                Text("\(library.settings.minutes)").text(64, .semibold).monospacedDigit()
                                Text("분").text(24, .semibold)
                            }
                            .frame(minWidth: px(130))
                            RoundButton(symbol: "plus", label: "시간 늘리기") { library.settings.minutes = min(30, library.settings.minutes + 1) }
                        }
                        Text("시간이 끝날 때까지 편한 속도로 합니다").text(14).foregroundStyle(theme.quiet)
                    }
                case .free:
                    Text("정한 목표 없이 하고 싶은 만큼 하고,\n멈추고 싶을 때 끝냅니다.")
                        .text(16).multilineTextAlignment(.center).foregroundStyle(theme.quiet)
                }
            }
            .frame(minHeight: px(178))
            Spacer(minLength: 0)
            WideButton("시작") { live.start(library.settings.plan) }
        }
    }

    /// 덤벨 운동으로 가는 줄.
    private var press: some View {
        Button { page = .web(Journey.press.program) } label: {
            HStack(spacing: px(12)) {
                Image(systemName: "dumbbell.fill").text(20, .semibold).foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: px(1)) {
                    Text(Journey.press.names[0]).text(17, .bold)
                    Text("덤벨 · 이두와 어깨를 한 번에").text(14).foregroundStyle(theme.quiet)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").text(15, .bold).foregroundStyle(theme.quiet)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .card(18, 10)
        }
        .buttonStyle(Springy())
    }

    private var watch: some View {
        let (text, color): (String, Color) = {
            switch live.watch {
            case .ready: return ("워치 준비됨", Color(0x4cd964))
            case .noApp: return ("워치에 앱이 없습니다", Color(0xffb02e))
            case .noWatch: return ("연결된 워치가 없습니다", Color(0xffb02e))
            }
        }()
        return Text(text).text(14, .semibold).foregroundStyle(color)
    }
}

struct ProgramsView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    @Binding var page: Page

    var body: some View {
        VStack(alignment: .leading, spacing: px(14)) {
            Text("프로그램").text(32, .bold).accessibilityAddTraits(.isHeader)
            group("시간으로", Program.all.filter(\.isTimed))
            group("개수로", Program.all.filter { !$0.isTimed })
            Text("운동한 다음 날은 쉬세요. 무릎이나 허리가 아프면 멈추세요.").text(14).foregroundStyle(theme.quiet)
            Spacer(minLength: 0)
        }
    }

    private func group(_ title: String, _ programs: [Program]) -> some View {
        VStack(alignment: .leading, spacing: px(8)) {
            Text(title).text(18, .bold)
            VStack(spacing: 0) {
                ForEach(programs) { program in
                    if program != programs.first { RowLine() }
                    row(program)
                }
            }
            .card(18, 4)
        }
    }

    private func row(_ program: Program) -> some View {
        let done = library.settings.steps[program.id] ?? 0
        return Button { page = .days(program.id) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(program.name).text(18, .bold)
                    Text(program.summary).text(14).foregroundStyle(theme.quiet)
                    Text(program.length).text(14).foregroundStyle(theme.quiet)
                }
                Spacer()
                ProgressRing(part: Double(done) / Double(program.days.count), size: 52) {
                    Text("\(done)/\(program.days.count)").text(12, .bold).monospacedDigit()
                }
            }
            .frame(minHeight: px(82))
        }
        .buttonStyle(Springy())
    }
}

struct DaysView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    @State private var isResetting = false
    let id: String
    let back: () -> Void

    var body: some View {
        let program = Program.all.first { $0.id == id } ?? Program.all[0], done = library.settings.steps[id] ?? 0
        VStack(alignment: .leading, spacing: px(12)) {
            HStack {
                BackButton(action: back)
                Spacer()
                if done > 0 {
                    Button("1단계부터 다시") { isResetting = true }
                        .text(14, .semibold).foregroundStyle(theme.quiet).frame(minHeight: 44)
                }
            }
            VStack(alignment: .leading, spacing: px(4)) {
                Text(program.name).text(32, .bold).accessibilityAddTraits(.isHeader)
                Text("\(program.summary). \(program.length). " + (program.isTimed ? "힘들면 서서 숨을 골라도 됩니다."
                     : "세트 사이 \(Format.length(program.days[0].rest)) 휴식."))
                    .text(14).foregroundStyle(theme.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: px(8)), count: typeSize.isAccessibilitySize ? 2 : 3), spacing: px(8)) {
                ForEach(program.days.indices, id: \.self) { i in
                    let day = program.days[i]
                    if i == done { Button { start(program, i) } label: { cell(day, i, done) }.buttonStyle(Springy()) } else { cell(day, i, done) }
                }
            }
            Spacer(minLength: 0)
            if done < program.days.count {
                WideButton("\(done + 1)단계 시작") { start(program, done) }
            } else {
                Text("모두 완료했습니다").text(17, .semibold).frame(maxWidth: .infinity)
            }
        }
        .confirmationDialog("1단계부터 다시 할까요?", isPresented: $isResetting, titleVisibility: .visible) {
            Button("다시 시작", role: .destructive) { library.settings.steps[id] = 0 }
        } message: {
            Text("운동 기록은 그대로 남습니다.")
        }
    }

    private func start(_ program: Program, _ index: Int) {
        library.settings.program = program.id
        if let plan = program.plan(index, settings: library.settings) { live.start(plan) }
    }

    private func cell(_ day: Program.Day, _ i: Int, _ done: Int) -> some View {
        let isNow = i == done, isDone = i < done
        return VStack(spacing: px(1)) {
            Text(isDone ? "\(day.label) ✓" : day.label).text(15, .bold).foregroundStyle(isNow ? theme.onAccent : isDone ? theme.accent : .white)
            Text(day.goals.first.map { if case .time = $0, day.rest > 0 { return true } else { return false } } == true
                 ? "휴식 \(Format.length(day.rest))" : "\(i + 1)단계")
                .text(13).foregroundStyle(isNow ? theme.onAccent : theme.quiet)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .frame(minHeight: px(62))
        .background(isNow ? theme.accent : isDone ? theme.accent.opacity(0.24) : theme.card, in: RoundedRectangle(cornerRadius: px(18)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(i + 1)단계 \(day.label)\(isDone ? ", 끝냄" : "")")
    }
}

struct SettingsView: View {
    @EnvironmentObject private var volumes: Volumes
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    @Binding var page: Page

    var body: some View {
        VStack(alignment: .leading, spacing: px(11)) {
            Text("설정").text(32, .bold).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: px(10)) {
                Text("테마").text(16, .bold)
                HStack(spacing: px(8)) {
                    ForEach(Theme.all) { choice in
                        Button { library.settings.theme = choice.id } label: { preview(choice) }
                            .buttonStyle(Springy())
                            .accessibilityAddTraits(choice == theme ? .isSelected : [])
                    }
                }
            }
            .card(15, 13)
            VStack(spacing: 0) {
                StepRow(title: "하루 목표", value: $library.settings.dailyGoal, step: 10, range: 10...500) { "\($0)개" }
                RowLine()
                StepRow(title: "나이", value: $library.settings.age, step: 1, range: 10...90) { "\($0)세" }
            }
            .card(18, 4)
            Text("나이로 최대 심박수를 어림잡습니다. 지금은 \(220 - library.settings.age)입니다. 강도 구분에 씁니다.")
                .text(14).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                Button { volumes.isShown = true } label: {
                    HStack {
                        Text("소리 크기").text(16)
                        Spacer()
                        Text(volumes[.master] == 0 ? "끔" : "\(Int(volumes[.master]))%").text(16).foregroundStyle(theme.quiet).monospacedDigit()
                        Image(systemName: "chevron.right").text(14, .semibold).foregroundStyle(theme.quiet)
                    }
                    .frame(minHeight: px(47))
                    .contentShape(Rectangle())
                }
                .buttonStyle(Springy())
                RowLine()
                toggle("운동 중 화면 켜 두기", $library.settings.staysAwake)
            }
            .card(18, 4)
            Button { page = .tuning } label: {
                HStack {
                    Text("스쿼트 인식 맞추기").text(16)
                    Spacer()
                    Image(systemName: "chevron.right").text(14, .semibold).foregroundStyle(theme.quiet)
                }
                .frame(minHeight: px(46))
                .card(18, 2)
            }
            .buttonStyle(Springy())
            Spacer(minLength: 0)
        }
    }

    private func toggle(_ title: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) { Text(title).text(16) }.tint(theme.accent).frame(minHeight: px(47))
    }

    private func preview(_ choice: Theme) -> some View {
        let isOn = choice == theme, shape = RoundedRectangle(cornerRadius: px(15))
        return VStack(spacing: px(6)) {
            Canvas { context, size in
                var pen = Pen(g: context)
                let z = size.width / 105
                pen.g.scaleBy(x: z, y: z)
                pen.g.translateBy(x: -213, y: -255)
                choice.back(pen, choice.preview, 2.4, 3)
                if choice.floats { choice.bubble(pen, 265, 378, 1, hop: 1) } else { choice.step(pen, 262, 352, 100, 1, 0.3, 1) }
            }
            .frame(height: px(70))
            .clipShape(shape)
            .overlay(shape.stroke(isOn ? theme.accent : .white.opacity(0.18), lineWidth: isOn ? 3 : 1).padding(isOn ? -4 : 0))
            Text(choice.name).text(13, .semibold).foregroundStyle(isOn ? .white : theme.quiet).lineLimit(1).minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 손목 움직임을 기록해 세는 규칙을 맞춘다.
struct TuningView: View {
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var live: LiveWorkout
    @Environment(\.theme) private var theme
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: px(12)) {
            BackTitle(title: "스쿼트 인식 맞추기", back: back)
            Text("하나씩 눌러 정확히 그 개수만큼 하고, 1초쯤 가만히 선 뒤 정지를 누르세요. 화면 숫자가 틀려도 고치지 말고 끝까지 하세요.")
                .text(15).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true)
            ForEach(Recording.Kind.allCases, id: \.self) { kind in
                let count = live.motions[kind] ?? 0
                Button { live.start(.recording(kind, library.settings)) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: px(2)) {
                            Text(kind.name).text(18, .bold)
                            Text(kind.how).text(14).foregroundStyle(theme.quiet).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Text(count == 0 ? "시작" : "\(count)번 기록 ✓").text(15, .bold).foregroundStyle(theme.accent).fixedSize()
                    }
                    .frame(minHeight: px(54))
                    .card(18, 9)
                }
                .buttonStyle(Springy())
            }
            Text("움직임 기록은 워치에서 이 아이폰으로만 옮기고, 인터넷으로 보내지 않습니다.").text(14).foregroundStyle(theme.quiet)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
