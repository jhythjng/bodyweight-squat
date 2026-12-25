import SwiftUI

/// 워치 화면은 보기만 한다. 조작은 모두 아이폰에서 한다.
struct RootView: View {
    @EnvironmentObject private var trainer: Trainer
    @EnvironmentObject private var link: PhoneLink
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
                if let coach = trainer.coach {
                    LiveView(coach: coach, now: timeline.date)
                } else {
                    idle
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: scenePhase) { link.sendFiles() }
        .alert("확인해 주세요", isPresented: hasProblem) {
            Button("확인") {}
        } message: {
            Text(trainer.problem ?? link.problem ?? "")
        }
    }

    private var idle: some View {
        VStack(spacing: 6) {
            if trainer.isOpening {
                ProgressView()
            } else {
                SquatIcon(size: 34, color: .accent("sky"))
                Text("아이폰에서\n시작하세요")
                    .font(.system(size: 17, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize()
                Button { trainer.nextStrength() } label: {
                    VStack(spacing: 0) {
                        Text("진동 \(trainer.strength.name)").font(.system(size: 17, weight: .semibold))
                        Text("눌러서 바꾸기").font(.system(size: 13)).foregroundStyle(.white.opacity(0.85))
                    }
                }
            }
        }
        .clockRow { TopLabel(text: "스쿼트", color: .accent("sky")) }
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

private struct TopLabel: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(color)
            .fixedSize()
    }
}

private struct LiveView: View {
    let coach: Coach
    let now: Date

    private var flow: WorkoutFlow { coach.flow }
    private var clock: String { Format.time(flow.remaining(now).rounded(.up)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer(minLength: 0)
            switch flow.phase {
            case .ready:
                number("\(Int(flow.remaining(now).rounded(.up)))", 104).frame(maxWidth: .infinity)
            case .resting:
                number(clock, 60)
            case .finished:
                number("\(flow.total)", 72, " 개")
            case .active:
                switch flow.goal {
                case .reps(let goal): number("\(flow.reps)", 88, " /\(goal)")
                case .time: number(clock, 60, " \(flow.reps)개")
                case .free: number("\(flow.reps)", 88)
                }
            }
            Spacer(minLength: 0)
            if flow.phase != .finished, let rate = coach.heartRate {
                HStack(spacing: 6) {
                    Image(systemName: "heart.fill").font(.system(size: 22 * Layout.scale))
                        .accessibilityLabel("심박수")
                    Text("\(rate)").font(.system(size: 36 * Layout.scale, weight: .semibold)).monospacedDigit()
                }
                .foregroundStyle(Color.zones[HeartZones(age: flow.plan.age).index(Double(rate))])
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .clockRow { TopLabel(text: title, color: .accent(flow.plan.theme)) }
    }

    private var title: String {
        if flow.phase == .finished { return "운동 완료" }
        if flow.isPaused { return "일시정지" }
        if flow.isResting { return "휴식" }
        return flow.plan.hasSets ? "\(flow.setNumber)/\(flow.plan.goals.count)\(flow.plan.unit)" : flow.plan.title
    }

    private func number(_ text: String, _ size: CGFloat, _ unit: String = "") -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(tight(text, -2)).font(.system(size: size * Layout.scale, weight: .semibold)).monospacedDigit()
            Text(unit).font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.quiet)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .accessibilityElement(children: .combine)
    }
}
