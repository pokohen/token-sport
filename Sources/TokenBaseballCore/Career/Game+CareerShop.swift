import Foundation

/// 선수 모드: 컨디션을 올리는 아이템. 훈련 포인트로 사서 바로 쓴다. 경기와 경기 사이에 하나만 쓸 수 있다.
/// 올린 컨디션은 다음 경기 한 번에만 듣는다. 내가 나서지 않은 날(선발 투수가 쉬는 날, 벤치)이면 다음에 나서는 경기까지 이어진다.
public enum CareerItem: String, CaseIterable, Codable, Sendable {
    /// 회복 음료: 한 단계.
    case drink
    /// 스포츠 마사지: 두 단계.
    case massage
    /// 컨디셔닝 캠프: 바로 최상.
    case conditioning

    /// 올라가는 컨디션 단계 수. 컨디션은 다섯 단계라 4면 어디서든 최상이 된다.
    public var steps: Int {
        switch self {
        case .drink: 1
        case .massage: 2
        case .conditioning: 4
        }
    }

    /// 드는 훈련 포인트 (리그 배수와 가격 난이도를 곱하기 전).
    /// 컨디션 한 단계는 그 경기 능력 +3%. 훈련처럼 영구히 남지 않으니 훈련 몇 번 값으로 맞췄다.
    public var cost: Int {
        switch self {
        case .drink: 600_000
        case .massage: 1_500_000
        case .conditioning: 3_000_000
        }
    }
}

extension Game {
    /// 아이템 값: 훈련처럼 윗 리그일수록 비싸다.
    public func careerItemCost(_ item: CareerItem) -> Int {
        price(Int((Double(item.cost) * careerTrainingCostFactor).rounded()))
    }

    /// 지금 이 아이템을 쓰면 될 다음 경기 컨디션.
    public func careerConditionAfter(_ item: CareerItem) -> CareerCondition {
        let all = CareerCondition.allCases
        let index = all.firstIndex(of: careerCondition) ?? all.firstIndex(of: .normal)!
        return all[max(0, index - item.steps)]
    }

    /// 지금 이 아이템을 쓸 수 없는 이유. 쓸 수 있으면 nil.
    public func careerItemBlockedReason(_ item: CareerItem) -> String? {
        guard let career, !career.retired, players[career.playerID] != nil else { return String(localized: "선수가 없습니다.") }
        if career.isFreeAgent { return String(localized: "소속 구단이 있어야 합니다.") }
        if isMatchLive { return String(localized: "진행 중인 경기가 끝난 뒤에 쓸 수 있습니다.") }
        if career.itemUsed == true { return String(localized: "아이템은 경기 사이에 하나만 쓸 수 있습니다. 다음 경기를 치르면 다시 쓸 수 있습니다.") }
        if careerCondition == .best { return String(localized: "컨디션이 이미 최상입니다.") }
        if let reason = insufficientFundsReason(careerItemCost(item)) { return reason }
        return nil
    }

    /// 아이템을 사서 바로 쓴다: 다음 경기 컨디션이 오른다.
    public mutating func useCareerItem(_ item: CareerItem) throws {
        if let reason = careerItemBlockedReason(item) { throw GameError(reason) }
        guard var career else { return }
        let next = careerConditionAfter(item)
        funds.spend(careerItemCost(item), .item)
        career.condition = next
        career.itemUsed = true
        self.career = career
    }
}
