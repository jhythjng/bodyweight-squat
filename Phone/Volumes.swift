import SwiftUI

/// 소리마다 따로 고른 크기. 모든 운동과 게임이 함께 쓰고, 티비로 볼 때도 그대로다.
final class Volumes: ObservableObject {
    enum Kind: String, CaseIterable, Codable {
        case master, melody, effect, voice, wind

        var name: String {
            switch self {
            case .master: return "전체 소리"
            case .melody: return "스쿼트 멜로디"
            case .effect: return "효과음"
            case .voice: return "말소리"
            case .wind: return "바람·둘레"
            }
        }

        /// 막대의 처음 자리. 바람은 50이 처음 만든 크기이고 더 키울 수 있다.
        var usual: Double { self == .wind ? 50 : 100 }
    }

    /// 0부터 100까지.
    @Published private(set) var levels: [Kind: Double]
    /// 게임에서 한 개마다 내는 소리: mel, call, num, off.
    @Published var rep: String { didSet { store.set(rep, forKey: "repSound") } }
    @Published var isShown = false
    var onChange: () -> Void = {}
    private let store: UserDefaults

    init(_ store: UserDefaults = .standard) {
        self.store = store
        var levels: [Kind: Double] = [:]
        if let saved = store.dictionary(forKey: "volumes") as? [String: Double] {
            for kind in Kind.allCases { levels[kind] = saved[kind.rawValue] }
        } else {
            // 소리마다 크기를 고를 수 없던 때의 설정을 옮긴다.
            let old = store.settings
            if !old.chimes { levels[.melody] = 0; levels[.effect] = 0 }
            if !old.speaks { levels[.voice] = 0 }
            levels[.wind] = Self.old("ski", store)["vol"] as? Double ?? Self.old("run", store)["vol"] as? Double
        }
        self.levels = levels
        rep = store.string(forKey: "repSound") ?? Self.old("ski", store)["rep"] as? String ?? "mel"
    }

    private static func old(_ game: String, _ store: UserDefaults) -> [String: Any] {
        store.data(forKey: game).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }

    subscript(kind: Kind) -> Double {
        get { levels[kind] ?? kind.usual }
        set {
            levels[kind] = max(0, min(100, newValue))
            store.set(Dictionary(uniqueKeysWithValues: Kind.allCases.map { ($0.rawValue, self[$0]) }), forKey: "volumes")
            onChange()
        }
    }

    /// 귀에 고르게 들리도록 낮은 쪽을 더 촘촘하게 줄인다. 전체 소리는 곱하지 않은 값.
    func gain(_ kind: Kind) -> Float { Float(pow(self[kind] / kind.usual, 1.5)) }
}

/// 소리 설정을 여는 단추.
struct SoundButton: View {
    @EnvironmentObject private var volumes: Volumes
    @Environment(\.theme) private var theme

    var body: some View {
        Button { volumes.isShown = true } label: {
            Image(systemName: volumes[.master] == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .text(16, .bold).frame(width: px(38), height: px(38)).background(theme.control, in: Circle())
                .padding(max(0, (44 - px(38)) / 2)).contentShape(Circle())
        }
        .buttonStyle(Springy())
        .accessibilityLabel("소리 설정")
        // 줄의 높이는 그대로 둔다.
        .padding(.vertical, px(-10))
    }
}

/// 모든 소리의 크기. 운동을 멈추지 않고 바꾼다. 막대를 움직이면 그 소리를 들려준다.
struct SoundPanel: View {
    @EnvironmentObject private var volumes: Volumes
    @EnvironmentObject private var web: WebGame
    @EnvironmentObject private var live: LiveWorkout
    @EnvironmentObject private var tv: TV
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    private var isGame: Bool { web.web != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: px(10)) {
            Text("소리").text(24, .bold).accessibilityAddTraits(.isHeader)
            if isGame {
                Text("스쿼트할 때").text(16, .bold)
                Segments(choices: [("mel", "멜로디"), ("call", "구호"), ("num", "숫자"), ("off", "끔")],
                         value: Binding(get: { volumes.rep }, set: { volumes.rep = $0; web.pick(.init(rep: $0)) }))
            }
            VStack(spacing: 0) {
                row(.master)
                RowLine()
                ForEach([Volumes.Kind.melody, .effect, .voice, .wind], id: \.self) { row($0) }
            }
            .card(16, 6)
            Text(tv.isOn ? "티비에서 나는 소리도 여기서 바꾼 크기로 나와요." : "티비로 볼 때도 이 크기 그대로 나와요.")
                .text(14).foregroundStyle(theme.quiet)
            WideButton("닫기", .white) { dismiss() }
        }
        .padding(px(22))
        .foregroundStyle(.white)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(theme.base.ignoresSafeArea())
        .presentationDetents([.height(px(isGame ? 505 : 425))])
        .dynamicTypeSize(...DynamicTypeSize.large)
        .onDisappear { if live.stage == .none, web.web == nil { live.sounds.stop() } }
    }

    private func row(_ kind: Volumes.Kind) -> some View {
        let level = volumes[kind]
        return HStack(spacing: px(10)) {
            Text(kind.name).text(16, kind == .master ? .bold : .semibold).lineLimit(1).minimumScaleFactor(0.8).frame(width: px(100), alignment: .leading)
            Slider(value: Binding(get: { level }, set: {
                guard $0 != volumes[kind] else { return }
                volumes[kind] = $0
                if kind == .wind { live.sounds.preview(.wind) }
            }), in: 0...100, step: 5) { isMoving in if !isMoving { live.sounds.preview(kind) } }
                .tint(theme.accent)
                .accessibilityLabel(kind.name)
                .accessibilityValue(level == 0 ? "끔" : "\(Int(level))퍼센트")
            Text(level == 0 ? "끔" : "\(Int(level))%").text(15, .bold).monospacedDigit().lineLimit(1).frame(width: px(48), alignment: .trailing)
        }
        .frame(minHeight: max(44, px(47)))
    }
}
