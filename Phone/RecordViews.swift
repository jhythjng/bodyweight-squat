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
        let records = library.records
        VStack(alignment: .leading, spacing: px(14)) {
            BackTitle(title: "레벨 \(records.level)", back: back)
            VStack(alignment: .leading, spacing: px(10)) {
                HStack(alignment: .firstTextBaseline, spacing: px(4)) {
                    Text(grouped(records.total)).text(54, .semibold).monospacedDigit()
                    Text("개").text(16)
                }
                GeometryReader { area in
                    Capsule().fill(.white.opacity(0.13))
                    Capsule().fill(theme.accent).frame(width: area.size.width * records.levelPart)
                }
                .frame(height: px(6))
                Text(records.nextLevel.map { "\(grouped($0))개 더 하면 레벨 \(records.level + 1)입니다" } ?? "가장 높은 레벨입니다")
                    .text(14).foregroundStyle(theme.quiet)
            }
            VStack(spacing: 0) {
                ForEach(Records.levels.indices, id: \.self) { i in
                    if i > 0 { RowLine() }
                    HStack {
                        Text("레벨 \(i + 1)").text(16, .bold).foregroundStyle(i == records.level - 1 ? theme.accent : .white)
                        Spacer()
                        Text("\(grouped(Records.levels[i]))개부터").text(16).monospacedDigit()
                    }
                    .frame(minHeight: px(36.5))
                    .accessibilityElement(children: .combine)
                    .opacity(i < records.level ? 1 : 0.65)
                }
            }
            .card(18, 4)
            Spacer(minLength: 0)
        }
    }
}

struct MedalsView: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    let back: () -> Void

    var body: some View {
        VStack(spacing: px(14)) {
            BackTitle(title: "메달", back: back)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: px(12)), count: 2), spacing: px(12)) {
                ForEach(library.records.medals) { medal in
                    VStack(spacing: px(3)) {
                        Badge(medal: medal, size: 78).padding(.bottom, px(5))
                        Text(medal.name).text(16, .bold)
                        Text(medal.isEarned ? "받았습니다" : medal.how).text(14).foregroundStyle(theme.quiet)
                    }
                    .card(8, 15)
                    .accessibilityElement(children: .combine)
                }
            }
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
