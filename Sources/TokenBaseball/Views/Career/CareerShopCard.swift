import SwiftUI
import TokenBaseballCore

/// 훈련 탭: 컨디션을 올리는 아이템 상점. 경기 사이에 하나.
struct CareerShopCard: View {
    @EnvironmentObject var model: AppModel
    let game: Game

    var body: some View {
        let condition = game.careerCondition
        Card(String(localized: "아이템 상점"),
             trailing: String(localized: "다음 경기 컨디션 \(condition.localizedLabel)"),
             info: String(localized: "훈련 포인트로 아이템을 사서 다음 경기 컨디션을 올립니다. 컨디션 한 단계는 그 경기에서 능력 3%입니다 (최상 +6%, 최악 −6%). 경기 사이에 하나만 쓸 수 있고, 다음 경기 한 번에만 듣습니다. 내가 나서지 않는 날(선발 투수가 쉬는 날, 벤치)이면 다음에 나서는 경기까지 이어집니다. 윗 리그일수록 비쌉니다.")) {
            ForEach(CareerItem.allCases, id: \.self) { item in
                row(item, from: condition)
            }
            if let reason = sharedBlockedReason {
                Text(reason).note()
            }
        }
    }

    private func row(_ item: CareerItem, from condition: CareerCondition) -> some View {
        let blocked = game.careerItemBlockedReason(item)
        let after = game.careerConditionAfter(item)
        return HStack(spacing: 8) {
            Image(systemName: item.systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.localizedLabel).font(.callout.weight(.medium))
                Text(after == condition
                     ? item.localizedDetail
                     : String(localized: "컨디션 \(condition.localizedLabel) → \(after.localizedLabel)")).note()
            }
            Spacer()
            Button {
                model.perform { try $0.useCareerItem(item) }
            } label: {
                Text("\(Format.tokens(game.careerItemCost(item))) P")
                    .monospacedDigit().lineLimit(1)
                    .frame(minWidth: 72)
            }
            .disabled(blocked != nil)
            .help(blocked ?? item.localizedDetail)
        }
    }

    /// 모든 아이템이 같은 이유로 막혀 있으면(이미 썼다, 경기 중, 이미 최상) 한 번만 보여 준다. 포인트가 모자란 것은 버튼마다 다르니 빼고.
    private var sharedBlockedReason: String? {
        let reasons = CareerItem.allCases.map { game.careerItemBlockedReason($0) }
        guard let first = reasons.first ?? nil, reasons.allSatisfy({ $0 == first }) else { return nil }
        return first
    }
}
