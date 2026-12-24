import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var library: Library

    var body: some View {
        Form {
            Section("목표") {
                picker("하루 목표", $library.settings.dailyGoal, Settings.dailyGoals, "개")
            }
            Section("운동") {
                picker("한 세트", $library.settings.reps, Settings.repChoices, "개")
                picker("세트 수", $library.settings.sets, Settings.setChoices, "세트")
                picker("휴식", $library.settings.rest, Settings.restChoices, "초")
            }
            Section {
                Toggle("음성으로 세기", isOn: $library.settings.speaks).tint(.green)
            } header: {
                Text("안내")
            } footer: {
                Text("손목 진동은 한 개마다 항상 울립니다. 바꾼 설정은 다음 운동부터 적용됩니다.")
            }
        }
        .navigationTitle("설정")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func picker(_ title: String, _ value: Binding<Int>, _ choices: [Int], _ unit: String) -> some View {
        Picker(title, selection: value) {
            ForEach(choices, id: \.self) { Text("\($0)\(unit)").tag($0) }
        }
        .tint(Color.quiet)
    }
}
