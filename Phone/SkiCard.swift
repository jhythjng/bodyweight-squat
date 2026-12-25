import SwiftUI

/// 스키 게임으로 들어가는 그림 카드. 홈과 게임 탭의 맨 위에 둔다.
struct SkiCard: View {
    @EnvironmentObject private var library: Library
    @Environment(\.theme) private var theme
    @Binding var page: Page
    var height: CGFloat = 120

    var body: some View {
        let done = library.records.courses(.ski).count
        Button { page = .web(Journey.ski.program) } label: {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: px(2)) {
                    Text("스쿼트 스키").text(24, .bold)
                    Text(done == 0 ? "한 개에 10m씩 설산을 내려와요" : done == Journey.ski.names.count ? "다섯 산을 모두 내려왔어요" : "내려온 산 \(done)/\(Journey.ski.names.count)").text(15, .semibold)
                }
                Spacer(minLength: px(8))
                Text("출발").text(16, .bold).fixedSize()
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, px(18))
                    .frame(minHeight: max(44, px(44)))
                    .background(theme.accent, in: Capsule())
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
            .padding(px(14))
            .frame(maxWidth: .infinity, minHeight: px(height), alignment: .bottom)
            .background {
                Image("SkiCard").resizable().scaledToFill()
                    .overlay(LinearGradient(colors: [.clear, Color(red: 0.03, green: 0.09, blue: 0.25).opacity(0.85)], startPoint: .init(x: 0.5, y: 0.25), endPoint: .bottom))
                    .overlay(LinearGradient(colors: [Color(red: 0.03, green: 0.09, blue: 0.25).opacity(0.7), .clear], startPoint: .leading, endPoint: .init(x: 0.7, y: 0.5)))
                    .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: px(26)))
            .contentShape(RoundedRectangle(cornerRadius: px(26)))
        }
        .buttonStyle(Springy())
    }
}
