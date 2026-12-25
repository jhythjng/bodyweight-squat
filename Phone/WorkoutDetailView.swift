import Charts
import SwiftUI

struct WorkoutDetailView: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    let id: UUID

    var body: some View {
        if let workout = library.workouts.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    title(workout)
                    numbers(workout)
                    section("세트") { SetTable(sets: workout.sets, unit: workout.plan?.unit ?? "세트") }
                    if !workout.hearts.isEmpty {
                        section("심박수") { HeartCard(workout: workout) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(theme.base)
            .navigationTitle(DayName.full(workout.start))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("편집") { isEditing = true } }
            .sheet(isPresented: $isEditing) {
                EditView(workout: workout) {
                    library.update($0)
                } delete: {
                    dismiss()
                    library.delete(workout)
                }
            }
        }
    }

    private func title(_ workout: Workout) -> some View {
        HStack(spacing: 14) {
            SquatIcon(size: 38, color: theme.accent)
                .frame(width: 60, height: 60)
                .background(theme.control, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.title).font(.title2.bold())
                Text(DayName.hours(workout.start, workout.end))
                    .font(.subheadline)
                    .foregroundStyle(theme.quiet)
            }
        }
    }

    private func numbers(_ workout: Workout) -> some View {
        Grid(horizontalSpacing: 18, verticalSpacing: 14) {
            GridRow {
                number("개수", "\(workout.reps)", "개", .white)
                number("시간", Format.time(workout.duration), "", .white)
            }
            Divider()
            GridRow {
                number("평균 심박", workout.heartRate.map(String.init) ?? "–", "", .white)
                number("평균 속도", Format.pace(workout.pace), "초/개", .white)
            }
        }
        .padding(18)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 22))
    }

    private func number(_ title: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(.system(size: 30, weight: .medium)).monospacedDigit()
                Text(unit).font(.system(size: 18, weight: .medium))
            }
            .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.bold())
            content()
                .padding(18)
                .background(theme.card, in: RoundedRectangle(cornerRadius: 22))
        }
    }
}

private struct SetTable: View {
    @Environment(\.theme) private var theme
    let sets: [Workout.Set]
    let unit: String

    var body: some View {
        Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 11) {
            GridRow {
                Text("").frame(maxWidth: .infinity, alignment: .leading)
                ForEach(["개수", "속도", "심박"], id: \.self) { Text($0).frame(maxWidth: .infinity, alignment: .trailing) }
            }
            .font(.footnote)
            .foregroundStyle(theme.quiet)
            ForEach(sets.indices, id: \.self) { i in
                Divider()
                GridRow {
                    Text("\(i + 1)\(unit)").gridColumnAlignment(.leading)
                    Text("\(sets[i].reps)개")
                    Text(sets[i].pace == nil ? "–" : "\(Format.pace(sets[i].pace))초")
                    Text(sets[i].heartRate.map(String.init) ?? "–")
                }
                .monospacedDigit()
            }
        }
    }
}

private struct HeartCard: View {
    @Environment(\.theme) private var theme
    let workout: Workout

    var body: some View {
        let rates = workout.hearts.map(\.rate)
        // 가운데 눈금도 20 단위가 되도록 폭을 40의 배수로 잡는다.
        let low = ((rates.min() ?? 80) / 20).rounded(.down) * 20
        let high = low + max(1, (((rates.max() ?? 160) - low) / 40).rounded(.up)) * 40
        let times = workout.zoneTimes
        let longest = max(times.max() ?? 1, 1)

        VStack(spacing: 16) {
            Chart(workout.hearts, id: \.time) { heart in
                LineMark(x: .value("시간", heart.time), y: .value("심박수", heart.rate))
                    .foregroundStyle(Color.zones[4])
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            .chartXScale(domain: 0...max(workout.duration, 1))
            .chartYScale(domain: low...high)
            .chartXAxis(.hidden)
            .chartYAxis { AxisMarks(position: .trailing, values: [low, (low + high) / 2, high]) }
            .frame(height: 130)
            .accessibilityLabel("심박 그래프. 최저 \(Int(rates.min() ?? 0)), 최고 \(Int(rates.max() ?? 0))")

            Grid(horizontalSpacing: 10, verticalSpacing: 8) {
                ForEach(times.indices.reversed(), id: \.self) { i in
                    GridRow {
                        Text(HeartZones.names[i]).gridColumnAlignment(.leading)
                        GeometryReader { area in
                            Capsule()
                                .fill(times[i] > 0 ? Color.zones[i] : Color(white: 0.22))
                                .frame(width: max(10, area.size.width * times[i] / longest))
                        }
                        .frame(height: 10)
                        Text(Format.time(times[i])).gridColumnAlignment(.trailing)
                    }
                }
            }
            .font(.subheadline)
            .monospacedDigit()
        }
    }
}

private struct EditView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Workout
    @State private var isDeleting = false
    private let save: (Workout) -> Void
    private let delete: () -> Void

    init(workout: Workout, save: @escaping (Workout) -> Void, delete: @escaping () -> Void) {
        _draft = State(initialValue: workout)
        self.save = save
        self.delete = delete
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("실제로 한 개수") {
                    ForEach(draft.sets.indices, id: \.self) { i in
                        Stepper("\(i + 1)\(draft.plan?.unit ?? "세트") \(draft.sets[i].reps)개", value: $draft.sets[i].reps, in: 0...300)
                            .monospacedDigit()
                    }
                }
                Section {
                    Button("운동 삭제", role: .destructive) { isDeleting = true }
                } footer: {
                    Text("이 앱의 기록만 바뀝니다. 애플 건강에 저장된 운동은 그대로 남습니다.")
                }
            }
            .navigationTitle("편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        save(draft)
                        dismiss()
                    }
                }
            }
            .confirmationDialog("이 운동을 삭제할까요?", isPresented: $isDeleting, titleVisibility: .visible) {
                Button("삭제", role: .destructive) {
                    dismiss()
                    delete()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
