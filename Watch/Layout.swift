import SwiftUI
import WatchKit

/// 시안은 46mm 화면(208×248)에 그렸다. 작은 워치에서는 큰 글자를 그만큼 줄인다.
enum Layout {
    static let scale = min(1, WKInterfaceDevice.current().screenBounds.height / 248)
}

extension View {
    /// 시스템 시계와 같은 줄 왼쪽에 놓는다.
    func clockRow<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        // 도구 막대는 시계보다 조금 아래에 놓이므로 그만큼 올린다.
        toolbar { ToolbarItem(placement: .topBarLeading) { label().offset(y: -10) } }
    }
}

/// 글자 사이를 좁힌다. 마지막 글자까지 좁히면 오른쪽 끝이 잘린다.
func tight(_ text: String, _ kern: CGFloat) -> AttributedString {
    var result = AttributedString(text)
    guard !text.isEmpty else { return result }
    let last = result.index(beforeCharacter: result.endIndex)
    result[result.startIndex..<last].kern = kern * Layout.scale
    return result
}

/// 화면 폭을 채우는 버튼 모양.
struct WideLabel: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 17, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 43 * Layout.scale)
            .background(color, in: Capsule())
    }
}
