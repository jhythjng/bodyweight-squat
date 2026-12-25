import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    @State private var span = 7
    @State private var isListing = false
    let back: () -> Void

    var body: some View {
        let daily = Array(library.records.daily.suffix(span)), sum = daily.reduce(0, +)
        let active = daily.filter { $0 > 0 }.count
        let bars = span < 126 ? daily : (0..<18).map { daily[$0 * 7..<$0 * 7 + 7].reduce(0, +) }
        VStack(alignment: .leading, spacing: px(14)) {
            HStack(alignment: .top) {
                BackTitle(title: "운동 기록", back: back)
                Button("하나씩 보기") { isListing = true }
                    .text(15, .semibold).foregroundStyle(theme.accent).fixedSize().frame(minHeight: 44)
            }
            Segments(choices: [(7, "7일"), (30, "30일"), (126, "18주")], value: $span)
            HStack(alignment: .firstTextBaseline, spacing: px(4)) {
                Text(grouped(sum)).text(54, .semibold).monospacedDigit()
                Text("개").text(16)
            }
            VStack(spacing: px(6)) {
                HStack(alignment: .bottom, spacing: px(4)) {
                    ForEach(bars.indices, id: \.self) { i in
                        RoundedRectangle(cornerRadius: px(4))
                            .fill(i == bars.count - 1 ? theme.accent : .white.opacity(0.28))
                            .frame(height: max(px(3), px(128) * CGFloat(bars[i]) / CGFloat(max(bars.max() ?? 1, 1))))
                    }
                }
                .frame(height: px(128), alignment: .bottom)
                .accessibilityElement()
                .accessibilityLabel("기간별 개수 그래프")
                .accessibilityValue("오늘 \(daily.last ?? 0)개, 가장 많은 날 \(daily.max() ?? 0)개")
                HStack {
                    Text(span == 126 ? "18주 전" : "\(span - 1)일 전")
                    Spacer()
                    Text(span == 126 ? "이번 주" : "오늘")
                }
                .text(14).foregroundStyle(theme.quiet)
            }
            VStack(spacing: 0) {
                row("운동한 날", "\(active)일")
                RowLine()
                row("운동한 날 평균", "\(active == 0 ? 0 : Int((Double(sum) / Double(active)).rounded()))개")
                RowLine()
                row("가장 많이 한 날", "\(daily.max() ?? 0)개")
                RowLine()
                row("칼로리", "\(grouped(Int(library.records.energy.suffix(span).reduce(0, +).rounded())))kcal")
            }
            .card(18, 4)
            Spacer(minLength: 0)
        }
        .sheet(isPresented: $isListing) { HistoryView().environment(\.theme, theme) }
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).text(16).foregroundStyle(theme.quiet)
            Spacer()
            Text(value).text(16, .bold).monospacedDigit()
        }
        .frame(minHeight: px(46))
        .accessibilityElement(children: .combine)
    }
}

struct LevelView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    let back: () -> Void

    var body: some View {
        let level = library.records.level
        VStack(alignment: .leading, spacing: px(12)) {
            BackTitle(title: "레벨 \(level.number)", back: back)
            HStack(spacing: px(14)) {
                HeroPicture(theme: theme, level: level.number).frame(width: px(104), height: px(118))
                VStack(alignment: .leading, spacing: px(6)) {
                    Text(level.title).text(22, .bold)
                    LevelBar(part: level.part)
                    Text(level.left.map { "경험치 \(grouped($0)) 더 모으면 레벨 \(level.number + 1)" } ?? "가장 높은 레벨입니다")
                        .text(14).foregroundStyle(theme.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: 0) {
                ForEach(Level.rewards, id: \.level) { reward in
                    if reward.level != Level.rewards[0].level { RowLine() }
                    let isMine = level.number >= reward.level
                    HStack {
                        Text(reward.name).text(16, .bold).foregroundStyle(isMine ? theme.accent : .white)
                        Spacer()
                        Text(isMine ? "받았습니다" : "레벨 \(reward.level)").text(16).monospacedDigit()
                    }
                    .frame(minHeight: px(34))
                    .accessibilityElement(children: .combine)
                }
            }
            .card(18, 4)
            Text("스쿼트 한 개에 경험치 10. 프로그램 단계나 게임 스테이지를 끝까지 하면 더 받습니다.")
                .text(14).foregroundStyle(theme.quiet).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

struct MedalsView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var chosen: String?
    let back: () -> Void

    var body: some View {
        let medals = library.records.medals, shown = medals.first { $0.name == chosen } ?? medals.first { !$0.isEarned } ?? medals[0]
        VStack(spacing: px(12)) {
            BackTitle(title: "메달 \(medals.filter(\.isEarned).count)/\(medals.count)", back: back)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: px(8)), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: px(8)) {
                ForEach(medals) { medal in
                    Button { chosen = medal.name } label: {
                        VStack(spacing: px(2)) {
                            Badge(medal: medal, size: 56)
                            Text(medal.name).text(13, .semibold)
                            Text(medal.isEarned ? "받음" : "\(grouped(medal.now))/\(grouped(medal.goal))").text(13).foregroundStyle(theme.quiet).monospacedDigit()
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .card(4, 8)
                        .overlay { if medal == shown { RoundedRectangle(cornerRadius: px(22)).strokeBorder(theme.accent, lineWidth: 2) } }
                    }
                    .buttonStyle(Springy())
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(medal.how)
                }
            }
            VStack(spacing: px(7)) {
                Text(shown.how).text(17, .bold)
                LevelBar(part: min(1, Double(shown.now) / Double(shown.goal)))
                Text(shown.isEarned ? "받았습니다" : "\(grouped(shown.goal - shown.now)) 남았습니다").text(14).foregroundStyle(theme.quiet)
            }
            .card(18, 12)
            Spacer(minLength: 0)
        }
    }
}

struct Badge: View {
    @Environment(\.theme) private var theme
    let medal: Records.Medal
    let size: CGFloat

    var body: some View {
        Canvas { context, area in
            var pen = Pen(g: context)
            pen.g.scaleBy(x: area.width / 80, y: area.width / 80)
            func shape(_ points: [(Double, Double)]) -> Path {
                var path = Path()
                path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
                path.closeSubpath()
                return path
            }
            pen.fill(shape([(40, 4), (71, 22), (71, 58), (40, 76), (9, 58), (9, 22)]), medal.isEarned ? theme.accent : .white.opacity(0.12))
            pen.fill(shape([(40, 4), (71, 22), (40, 40), (9, 22)]), .white.opacity(medal.isEarned ? 0.22 : 0.05))
            pen.fill(shape([(40, 12), (64, 26), (64, 54), (40, 68), (16, 54), (16, 26)]), theme.base)
            pen.g.draw(Text(medal.mark).font(.system(size: medal.mark.count > 2 ? 18 : 23, weight: .bold))
                .foregroundStyle(medal.isEarned ? theme.accent : .white.opacity(0.5)), at: CGPoint(x: 40, y: 40))
        }
        .frame(width: px(size), height: px(size))
        .accessibilityLabel(medal.name)
    }
}

/// 저장한 운동을 하나씩 보고 고치거나 지운다.
private struct HistoryView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationStack {
            ScrollView {
                if library.workouts.isEmpty {
                    Text("아직 저장한 운동이 없습니다.").foregroundStyle(theme.quiet).padding(.top, 40)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(library.workouts) { workout in
                            NavigationLink(value: workout.id) { WorkoutRow(workout: workout) }.buttonStyle(.plain)
                            if workout.id != library.workouts.last?.id { Divider() }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 4)
                    .background(theme.card, in: RoundedRectangle(cornerRadius: 22))
                    .padding(20)
                }
            }
            .frame(maxWidth: .infinity)
            .background(theme.base)
            .navigationTitle("하나씩 보기")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: UUID.self) { WorkoutDetailView(id: $0) }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("닫기") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}

private struct WorkoutRow: View {
    @Environment(\.theme) private var theme
    let workout: Workout

    var body: some View {
        HStack(spacing: 14) {
            SquatIcon(size: 28, color: theme.accent)
                .frame(width: 44, height: 44)
                .background(theme.control, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text("\(workout.reps)개")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(theme.accent)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(theme.quiet)
            }
            Spacer()
            Text(DayName.text(workout.start))
                .font(.subheadline)
                .foregroundStyle(theme.quiet)
        }
        .monospacedDigit()
        .frame(minHeight: 68)
        .contentShape(Rectangle())
    }

    private var detail: String { "\(workout.title) · \(Format.time(workout.duration))" }
}

enum DayName {
    private static let korean = Locale(identifier: "ko_KR")

    static func text(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "오늘" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        if days == 1 { return "어제" }
        if (2...6).contains(days) { return date.formatted(.dateTime.weekday(.wide).locale(korean)) }
        return date.formatted(.dateTime.month().day().locale(korean))
    }

    static func full(_ date: Date) -> String {
        date.formatted(.dateTime.month().day().weekday(.wide).locale(korean))
    }

    static func hour(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(korean))
    }

    /// 오전과 오후가 같으면 한 번만 쓴다.
    static func hours(_ start: Date, _ end: Date) -> String {
        let from = hour(start), to = hour(end)
        let half = from.prefix { $0 != " " }
        return from + "–" + (to.hasPrefix(half + " ") ? String(to.dropFirst(half.count + 1)) : to)
    }
}
