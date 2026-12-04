import Foundation

/// 선수 모드: 포지션 변경. 시즌에 한 번, 경기와 경기 사이에 바꿀 수 있다.
///
/// - 바꿀 수 있는 곳: 야구 타자는 다른 수비 위치와 지명타자, 투수는 선발과 불펜 사이.
///   축구 필드 선수는 수비수·미드필더·공격수 사이 (골키퍼는 오가지 못한다). 농구는 다섯 포지션 모두, e스포츠는 세 종족 모두.
/// - 세부 능력치는 그대로이고, 능력(CA)은 새 포지션의 비중으로 다시 계산된다. 새 자리에 맞지 않으면 능력이 떨어진다.
/// - 감독이 새 자리에서 다시 지켜본다: 감독 신뢰 −5 (e스포츠는 감독 신뢰가 없다).
/// - 시즌 목표의 종류가 달라지면 남은 경기만큼 새 목표를 받는다.
extension Game {
    /// 지금 바꿀 수 있는 포지션 (지금 포지션은 빼고).
    public var careerPositionChoices: [Position] {
        guard let me = myPlayer else { return [] }
        let group: [Position] = switch me.position.sport {
        case .baseball: me.isPitcher ? CareerSetup.pitcherPositions : CareerSetup.batterPositions
        case .football: me.position == .goalkeeper ? [] : [.defender, .midfielder, .forward]
        case .basketball: CareerSetup.basketballPositions
        case .duel: Position.duel
        }
        return group.filter { $0 != me.position }
    }

    /// 그 포지션으로 바꾸면 될 능력(CA). 세부 능력치는 그대로다.
    public func careerAbility(at position: Position) -> Double {
        guard let me = myPlayer else { return 0 }
        return Attributes.weights(for: position).reduce(0) { $0 + me.attributes[$1.0] * $1.1 }
    }

    /// 지금 포지션을 바꿀 수 없는 이유. 바꿀 수 있으면 nil.
    public func careerPositionChangeBlockedReason(_ position: Position? = nil) -> String? {
        guard let career, !career.retired, let me = players[career.playerID] else { return String(localized: "선수가 없습니다.") }
        if careerPositionChoices.isEmpty { return String(localized: "골키퍼는 다른 포지션으로 바꿀 수 없습니다.") }
        if isMatchLive { return String(localized: "진행 중인 경기가 끝난 뒤에 바꿀 수 있습니다.") }
        if career.positionChangedSeason == season { return String(localized: "포지션은 시즌에 한 번만 바꿀 수 있습니다. 다음 시즌에 다시 바꿀 수 있습니다.") }
        if let position, position == me.position || !careerPositionChoices.contains(position) {
            return String(localized: "그 포지션으로는 바꿀 수 없습니다.")
        }
        return nil
    }

    /// 포지션을 바꾼다.
    public mutating func changeCareerPosition(to position: Position) throws {
        if let reason = careerPositionChangeBlockedReason(position) { throw GameError(reason) }
        guard var career, var me = players[career.playerID] else { return }
        let old = me.position
        let before = me.ability
        let oldGoalKind = career.goal?.kind
        me.position = position
        let after = me.ability
        // 한계(잠재력)는 타고난 재능이라 그대로다. 새 자리에서 바로 한계를 넘으면 그만큼까지는 인정한다.
        me.potential = min(Balance.careerTranscendMax, max(me.potential, after))
        // "시즌 시작 때보다"가 포지션 변경으로 튀지 않게 같은 만큼 옮긴다.
        me.abilityAtSeasonStart += after - before
        players[me.id] = me

        career.positionChangedSeason = season
        career.peakAbility = max(career.peakAbility, after)
        let duel = position.sport == .duel
        if !duel, !career.isFreeAgent { career.trust = max(0, career.trust - Balance.careerPositionChangeTrust) }
        self.career = career

        var line = "포지션을 \(old.label)에서 \(position.label)(으)로 바꿨습니다. 능력 \(String(format: "%.1f", before)) → \(String(format: "%.1f", after))."
        if !duel, !career.isFreeAgent { line += " 감독이 새 자리에서 다시 지켜봅니다 (감독 신뢰 −\(Int(Balance.careerPositionChangeTrust)))." }
        post(line)

        // 시즌 목표: 종류가 달라졌으면 남은 경기만큼 새로 받는다. 이미 끝난 시즌의 목표는 그대로 둔다.
        if !career.isFreeAgent, phase == .regular, !career.seasonClosed, career.goal?.achieved == nil {
            assignCareerGoal(announce: false, remaining: remainingSeasonShare)
            if let goal = self.career?.goal, goal.kind != oldGoalKind {
                post("새 자리에 맞춰 시즌 목표가 바뀌었습니다: \(goal.label).")
            } else if let oldGoal = career.goal {
                self.career?.goal = oldGoal
            }
        }
        // 라이벌은 같은 포지션(역할)에서 고른다.
        if let rivalLine = refreshCareerRival() { post(rivalLine) }
    }
}
