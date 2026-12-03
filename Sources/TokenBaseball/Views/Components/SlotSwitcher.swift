import SwiftUI
import TokenBaseballCore

/// 다른 저장 칸(야구 선수, 축구 선수)으로 옮기는 버튼들.
struct SlotSwitcher: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(model.selectableSlots.filter { $0 != model.slot }, id: \.self) { slot in
                HStack {
                    BallIcon(sport: slot.sport)
                    Text(slot.localizedLabel)
                    Text(model.hasSave(slot: slot) ? "저장되어 있음" : "아직 없음").note()
                    Spacer()
                    Button(model.hasSave(slot: slot) ? "이어서 하기" : "새로 만들기") { model.switchSlot(to: slot) }
                }
            }
        }
        .font(.callout)
    }
}
