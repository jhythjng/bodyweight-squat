import SwiftUI

struct RootView: View {
    @EnvironmentObject private var trainer: Trainer
    @EnvironmentObject private var link: PhoneLink

    var body: some View {
        NavigationStack {
            if let flow = trainer.flow {
                WorkoutView(flow: flow)
            } else if let result = trainer.result {
                SummaryView(workout: result)
            } else {
                StartView()
            }
        }
        .tint(.white)
        .alert("확인해 주세요", isPresented: hasProblem) {
            Button("확인") {}
        } message: {
            Text(trainer.problem ?? link.problem ?? "")
        }
    }

    private var hasProblem: Binding<Bool> {
        Binding(
            get: { trainer.problem != nil || link.problem != nil },
            set: { isShown in
                if !isShown {
                    trainer.problem = nil
                    link.problem = nil
                }
            }
        )
    }
}

private struct StartView: View {
    @EnvironmentObject private var trainer: Trainer
    @EnvironmentObject private var link: PhoneLink
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 4) {
            Text("맨몸스쿼트")
                .font(.system(size: 22, weight: .semibold))
            Text("\(link.settings.reps)개 × \(link.settings.sets)세트")
                .font(.system(size: 15))
                .foregroundStyle(Color.quiet)
            Button {
                trainer.start(link.settings)
            } label: {
                ZStack {
                    Circle().fill(Color.action)
                    if trainer.isStarting {
                        ProgressView()
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(.white)
                            .offset(x: 3)
                    }
                }
                .frame(maxWidth: 75, maxHeight: 75)
            }
            .buttonStyle(.plain)
            .disabled(trainer.isStarting)
            .accessibilityLabel("시작")
            .padding(.vertical, 4)
            Text("오늘 \(link.today)/\(link.settings.dailyGoal)개")
                .font(.system(size: 15, weight: .semibold))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .offset(y: -16)
        .ignoresSafeArea(edges: .bottom)
        .clockRow { SquatIcon(size: 19) }
        .onChange(of: scenePhase) { link.refresh() }
        #if targetEnvironment(simulator)
        .onAppear {
            // 화면 검사용: simctl launch … -autostart YES -reps 5 -rest 8
            let defaults = UserDefaults.standard
            guard defaults.bool(forKey: "autostart") else { return }
            var settings = link.settings
            if defaults.integer(forKey: "reps") > 0 { settings.reps = defaults.integer(forKey: "reps") }
            if defaults.integer(forKey: "rest") > 0 { settings.rest = defaults.integer(forKey: "rest") }
            if defaults.integer(forKey: "sets") > 0 { settings.sets = defaults.integer(forKey: "sets") }
            trainer.start(settings)
        }
        #endif
    }
}

private struct SummaryView: View {
    @EnvironmentObject private var trainer: Trainer
    let workout: Workout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(tight("\(workout.reps)", -1))
                        .font(.system(size: 64 * Layout.scale, weight: .semibold))
                    Text("개")
                        .font(.system(size: 20, weight: .semibold))
                }
                .frame(height: 60 * Layout.scale)
                row("시간", Format.time(workout.duration), .clock)
                row("평균 심박", workout.heartRate.map(String.init) ?? "–", .heart)
                row("평균 속도", "\(Format.pace(workout.pace))초", .squat)
                Button { trainer.closeSummary() } label: {
                    WideLabel(text: "완료", color: Color(white: 0.17))
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
            .padding(.horizontal, 10)
            .padding(.top, -8)
        }
        .clockRow {
            Text("운동 완료")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.squat)
        }
    }

    private func row(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(Color.quiet)
            Spacer()
            Text(value)
                .font(.system(size: 18, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(height: 25 * Layout.scale)
    }
}
