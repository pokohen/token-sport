import SwiftUI
import TokenBaseballCore

/// 커리어 탭: 포지션 변경. 시즌에 한 번. 바꾸면 능력이 어떻게 되는지 미리 보여 주고, 한 번 더 묻는다.
struct CareerPositionCard: View {
    @EnvironmentObject var model: AppModel
    let game: Game
    let me: Player
    @State private var choice: Position?
    @State private var pending: Position?

    var body: some View {
        let blocked = game.careerPositionChangeBlockedReason()
        let choices = game.careerPositionChoices
        Card(String(localized: "포지션 변경"), trailing: me.position.localizedLabel, info: info) {
            if let first = choices.first {
                let selected = choice.flatMap { choices.contains($0) ? $0 : nil } ?? first
                let after = game.careerAbility(at: selected)
                let change = after - me.ability
                HStack(spacing: 8) {
                    Picker("새 포지션", selection: Binding(get: { selected }, set: { choice = $0 })) {
                        ForEach(choices, id: \.self) { Text($0.localizedLabel).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    Text(String(localized: "능력 \(String(format: "%.1f", me.ability)) → \(String(format: "%.1f", after))"))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(change > 0.05 ? Theme.win : change < -0.05 ? Theme.loss : .secondary)
                    Spacer()
                    Button(String(localized: "바꾸기", table: "Actions")) { pending = selected }
                        .disabled(blocked != nil || pending != nil)
                }
                if let blocked { Text(blocked).note() }
                if let pending {
                    InlineConfirm(
                        message: confirmMessage(pending),
                        confirmTitle: String(localized: "바꾸기", table: "Actions"), cancel: { self.pending = nil }
                    ) {
                        self.pending = nil
                        choice = nil
                        model.perform { try $0.changeCareerPosition(to: pending) }
                    }
                }
            } else if let blocked {
                Text(blocked).note()
            }
        }
        .font(.callout)
    }

    private func confirmMessage(_ position: Position) -> String {
        let after = String(format: "%.1f", game.careerAbility(at: position))
        return me.position.sport == .duel
            ? String(localized: "\(position.localizedLabel)(으)로 바꿀까요? 능력이 \(after)이 되고, 이번 시즌에는 다시 바꿀 수 없습니다.")
            : String(localized: "\(position.localizedLabel)(으)로 바꿀까요? 능력이 \(after)이 되고, 감독 신뢰가 \(Int(Balance.careerPositionChangeTrust)) 떨어집니다. 이번 시즌에는 다시 바꿀 수 없습니다.")
    }

    private var info: String {
        String(localized: "시즌에 한 번, 경기와 경기 사이에 포지션을 바꿀 수 있습니다. 세부 능력치는 그대로이고, 능력은 새 포지션에서 중요한 능력치로 다시 계산됩니다. 맞지 않는 자리로 가면 능력이 떨어집니다. 훈련할 수 있는 능력치도 새 포지션에 맞게 바뀝니다. 야구는 타자끼리, 투수끼리만 바꿀 수 있고, 축구 골키퍼는 바꿀 수 없습니다. 감독 신뢰가 \(Int(Balance.careerPositionChangeTrust)) 떨어지고(e스포츠 제외), 시즌 목표의 종류가 달라지면 남은 경기만큼 새 목표를 받습니다.")
    }
}
