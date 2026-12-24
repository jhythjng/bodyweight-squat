import SwiftUI

/// 옆으로 넘기면 조절, 크라운을 돌리면 심박 구간이 나온다.
struct WorkoutView: View {
    private enum Page { case control, main }

    let flow: WorkoutFlow
    @State private var page = Page.main

    var body: some View {
        TabView(selection: $page) {
            ControlView(isPaused: flow.isPaused, setLabel: setLabel).tag(Page.control)
            main.tag(Page.main)
        }
        .tabViewStyle(.page)
        .onChange(of: flow.isPaused) { page = flow.isPaused ? .control : .main }
        #if targetEnvironment(simulator)
        .onAppear { if UserDefaults.standard.string(forKey: "page") == "control" { page = .control } }
        #endif
    }

    @ViewBuilder private var main: some View {
        switch flow.phase {
        case .ready:
            Countdown(flow: flow) { seconds in
                Text("\(Int(seconds.rounded(.up)))")
                    .font(.system(size: 110, weight: .semibold))
                    .foregroundStyle(Color.clock)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        case .active, .finished:
            ActiveView(flow: flow, setLabel: setLabel)
        case .resting:
            RestView(flow: flow)
        }
    }

    private var setLabel: String { "\(flow.setNumber)/\(flow.settings.sets)세트" }
}

/// 남은 시간이 필요한 화면을 1초보다 촘촘히 다시 그린다.
private struct Countdown<Content: View>: View {
    let flow: WorkoutFlow
    @ViewBuilder let content: (Double) -> Content

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { timeline in
            content(flow.remaining(timeline.date))
        }
    }
}

/// 왼쪽 위 이름표. 오른쪽 위에는 시스템 시계가 있다.
private struct TopLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            SquatIcon(size: 18)
            Text(text).font(.system(size: 15, weight: .semibold))
        }
    }
}

private struct ActiveView: View {
    private enum Page { case count, zone }

    @EnvironmentObject private var trainer: Trainer
    let flow: WorkoutFlow
    let setLabel: String
    @State private var page = Page.count

    var body: some View {
        TabView(selection: $page) {
            count.tag(Page.count)
            ZoneView(setLabel: setLabel).tag(Page.zone)
        }
        .tabViewStyle(.verticalPage)
        #if targetEnvironment(simulator)
        .onAppear { if UserDefaults.standard.string(forKey: "page") == "zone" { page = .zone } }
        #endif
    }

    private var count: some View {
        VStack(alignment: .leading, spacing: 0) {
            TopLabel(text: setLabel)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(flow.reps)")
                    .font(.system(size: 96, weight: .semibold))
                    .monospacedDigit()
                    .kerning(-3)
                Text("/\(flow.settings.reps)")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(Color.quiet)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityElement(children: .combine)
            HStack(spacing: 6) {
                Text(trainer.heartRate.map(String.init) ?? "–")
                    .font(.system(size: 32, weight: .medium))
                    .monospacedDigit()
                Image(systemName: "heart.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color.heart)
                    .accessibilityLabel("심박수")
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Format.pace(flow.lastPace))
                    .font(.system(size: 32, weight: .medium))
                    .monospacedDigit()
                Text("초/개")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.quiet)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 8)
    }
}

private struct ZoneView: View {
    @EnvironmentObject private var trainer: Trainer
    let setLabel: String

    var body: some View {
        let zone = trainer.heartRate.map { trainer.zones.index(Double($0)) }
        VStack(alignment: .leading, spacing: 6) {
            TopLabel(text: setLabel)
            HStack(spacing: 8) {
                Text(trainer.heartRate.map(String.init) ?? "–")
                    .font(.system(size: 62, weight: .medium))
                    .monospacedDigit()
                Image(systemName: "heart.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(Color.heart)
                    .accessibilityLabel("심박수")
            }
            .frame(height: 58)
            ZoneBar(zone: zone)
            if let zone {
                Text(HeartZones.names[zone])
                    .font(.system(size: 19, weight: .semibold))
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text("이 구간에서 \(Format.time(trainer.zoneTime))")
                        .font(.system(size: 14))
                        .monospacedDigit()
                        .foregroundStyle(Color.quiet)
                }
            } else {
                Text("심박 재는 중")
                    .font(.system(size: 19, weight: .semibold))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 8)
    }
}

/// 지금 구간만 크게 켜진다.
private struct ZoneBar: View {
    let zone: Int?

    var body: some View {
        HStack(spacing: 3) {
            ForEach(HeartZones.names.indices, id: \.self) { i in
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.zones[i].opacity(i == zone ? 1 : 0.33))
                    if i == zone {
                        Text("\(i + 1)구간")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.black)
                            .fixedSize()
                    }
                }
                .frame(maxWidth: i == zone ? .infinity : 24)
            }
        }
        .frame(height: 36)
        .accessibilityHidden(true)
    }
}

private struct ControlView: View {
    @EnvironmentObject private var trainer: Trainer
    let isPaused: Bool
    let setLabel: String

    var body: some View {
        VStack(alignment: .leading) {
            TopLabel(text: setLabel)
            Spacer()
            HStack(spacing: 10) {
                button("종료", "xmark", .heart) { trainer.stop() }
                button(isPaused ? "계속" : "일시정지", isPaused ? "play.fill" : "pause.fill", .clock) { trainer.togglePause() }
            }
            Spacer()
        }
        .padding(.horizontal, 8)
    }

    private func button(_ title: String, _ icon: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Capsule()
                    .fill(color.opacity(0.27))
                    .frame(height: 58)
                    .overlay {
                        Image(systemName: icon)
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(color)
                    }
                Text(title).font(.system(size: 15, weight: .semibold))
            }
        }
        .buttonStyle(.plain)
    }
}

private struct RestView: View {
    @EnvironmentObject private var trainer: Trainer
    let flow: WorkoutFlow

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                TopLabel(text: "휴식")
                Spacer()
            }
            Countdown(flow: flow) { seconds in
                Text(Format.time(seconds.rounded(.up)))
                    .font(.system(size: 60, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.clock)
                    .frame(height: 58)
            }
            HStack {
                step("한 개 빼기", "minus", -1)
                Spacer()
                Text("\(flow.sets.last?.reps ?? 0)개")
                    .font(.system(size: 23, weight: .semibold))
                    .monospacedDigit()
                Spacer()
                step("한 개 더하기", "plus", 1)
            }
            Button("다음 세트") { trainer.skipRest() }
                .buttonStyle(.borderedProminent)
                .tint(Color.action)
        }
        .padding(.horizontal, 8)
    }

    private func step(_ label: String, _ icon: String, _ change: Int) -> some View {
        Button { trainer.adjust(change) } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .frame(width: 42, height: 42)
                .background(Circle().fill(Color(white: 0.17)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
