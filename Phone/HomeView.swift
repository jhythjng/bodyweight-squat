import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var library: Library
    @State private var path: Screen?

    private enum Screen: Hashable { case settings, workout(UUID) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("요약")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { path = .settings } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 20))
                            .frame(width: 44, height: 44)
                            .background(Color.card, in: Circle())
                    }
                    .accessibilityLabel("설정")
                }
                TimelineView(.everyMinute) { timeline in
                    TodayCard(reps: library.today(timeline.date), goal: library.settings.dailyGoal)
                }
                Text("운동")
                    .font(.title2.bold())
                    .padding(.top, 8)
                if library.workouts.isEmpty {
                    Text("애플워치에서 맨몸스쿼트를 열고 시작을 누르세요. 끝난 운동이 여기에 쌓입니다.")
                        .foregroundStyle(Color.quiet)
                } else {
                    list
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.black)
        .navigationTitle("요약")
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $path) { screen in
            switch screen {
            case .settings: SettingsView()
            case .workout(let id): WorkoutDetailView(id: id)
            }
        }
        .alert("확인해 주세요", isPresented: hasProblem) {
            Button("확인") {}
        } message: {
            Text(library.problem ?? "")
        }
        #if targetEnvironment(simulator)
        .onAppear {
            switch UserDefaults.standard.string(forKey: "screen") {
            case "settings": path = .settings
            case "detail": path = library.workouts.dropFirst().first.map { .workout($0.id) }
            default: break
            }
        }
        #endif
    }

    private var list: some View {
        LazyVStack(spacing: 0) {
            ForEach(library.workouts) { workout in
                Button { path = .workout(workout.id) } label: { WorkoutRow(workout: workout) }
                    .buttonStyle(.plain)
                if workout.id != library.workouts.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22))
    }

    private var hasProblem: Binding<Bool> {
        Binding(get: { library.problem != nil }, set: { if !$0 { library.problem = nil } })
    }
}

private struct TodayCard: View {
    let reps: Int
    let goal: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("오늘").font(.headline)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(reps)")
                    .font(.system(size: 76, weight: .semibold))
                    .foregroundStyle(Color.squat)
                Text("/\(goal)개")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color.quiet)
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            GeometryReader { area in
                Capsule().fill(Color.track)
                Capsule().fill(Color.squat)
                    .frame(width: reps == 0 ? 0 : max(12, area.size.width * min(1, Double(reps) / Double(goal))))
            }
            .frame(height: 12)
            .accessibilityHidden(true)
        }
        .padding(20)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }
}

private struct WorkoutRow: View {
    let workout: Workout

    var body: some View {
        HStack(spacing: 14) {
            SquatIcon(size: 28)
                .frame(width: 44, height: 44)
                .background(Color.badge, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text("\(workout.reps)개")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.squat)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Color.quiet)
            }
            Spacer()
            Text(DayName.text(workout.start))
                .font(.subheadline)
                .foregroundStyle(Color.quiet)
        }
        .monospacedDigit()
        .frame(minHeight: 68)
        .contentShape(Rectangle())
    }

    private var detail: String {
        let time = Format.time(workout.duration)
        return workout.heartRate.map { "\(time) · 심박 \($0)" } ?? time
    }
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
