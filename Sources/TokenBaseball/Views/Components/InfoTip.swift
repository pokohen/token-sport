import SwiftUI

/// 제목 옆의 ⓘ. 마우스를 올리면(또는 누르면) 설명이 말풍선으로 뜬다.
/// 규칙을 풀어 쓴 긴 설명은 화면에 늘 펼쳐 두지 않고 여기에 둔다.
struct InfoTip: View {
    let text: String
    @State private var hovering = false
    @State private var pinned = false

    init(_ text: String) { self.text = text }

    var body: some View {
        Image(systemName: "info.circle")
            .font(.caption)
            .foregroundStyle(hovering || pinned ? Color.accentColor : Color.secondary)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .onTapGesture { pinned.toggle() }
            .popover(isPresented: Binding(get: { hovering || pinned }, set: { if !$0 { hovering = false; pinned = false } }),
                     arrowEdge: .bottom) {
                Text(text)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: 280, alignment: .leading)
                    .padding(12)
            }
            .accessibilityElement()
            .accessibilityLabel(Text("설명"))
            .accessibilityValue(Text(text))
            .accessibilityAddTraits(.isButton)
    }
}
