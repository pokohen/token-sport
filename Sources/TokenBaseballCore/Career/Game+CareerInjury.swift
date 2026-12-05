import Foundation

/// 선수 모드: 다친 곳.
public enum CareerInjuryPart: String, Codable, CaseIterable, Sendable {
    case hamstring, ankle, knee, wrist, elbow, shoulder, back

    public var label: String {
        switch self {
        case .hamstring: String(localized: "햄스트링")
        case .ankle: String(localized: "발목")
        case .knee: String(localized: "무릎")
        case .wrist: String(localized: "손목")
        case .elbow: String(localized: "팔꿈치")
        case .shoulder: String(localized: "어깨", table: "Injury")
        case .back: String(localized: "허리")
        }
    }

    /// 종목과 포지션에 따라 다칠 수 있는 곳.
    static func candidates(for position: Position) -> [CareerInjuryPart] {
        switch position.sport {
        case .baseball: position.isPitcher ? [.elbow, .shoulder, .back] : [.hamstring, .wrist, .ankle, .back]
        case .football: [.hamstring, .ankle, .knee]
        case .basketball: [.ankle, .knee, .back]
        case .duel: [.wrist, .back, .shoulder]
        }
    }
}

/// 선수 모드: 지금 입은 부상. 남은 경기 수만큼 경기에 나서지 못한다.
public struct CareerInjury: Codable, Equatable, Sendable {
    public var part: CareerInjuryPart
    /// 앞으로 쉬어야 하는 경기 수.
    public var matchesLeft: Int
    /// 처음 다쳤을 때 쉬어야 했던 경기 수.
    public var total: Int

    public init(part: CareerInjuryPart, matchesLeft: Int, total: Int) {
        self.part = part
        self.matchesLeft = matchesLeft
        self.total = total
    }

    /// 경상·중상·큰 부상.
    public var severityLabel: String {
        if total >= Balance.careerInjurySevere.lowerBound { return String(localized: "큰 부상") }
        if total >= Balance.careerInjuryMedium.lowerBound { return String(localized: "중상") }
        return String(localized: "경상")
    }
}

extension Game {
    /// 지금 다쳐 있는지.
    public var careerInjury: CareerInjury? { career?.retired == false ? career?.injury : nil }
    public var careerInjured: Bool { careerInjury != nil }

    /// 한 경기에 나섰을 때 다칠 확률.
    public var careerInjuryChance: Double {
        guard let career, let me = players[career.playerID] else { return 0 }
        var chance = Balance.careerInjuryChance
        if me.position == .starter { chance *= Balance.careerInjuryStarterFactor }
        if me.position.sport == .duel { chance *= Balance.careerInjuryDuelFactor }
        switch careerCondition {
        case .poor: chance *= 1.3
        case .worst: chance *= 1.6
        default: break
        }
        if me.age > 29 { chance *= 1 + Double(me.age - 29) * 0.05 }
        if careerHasStaff(.physio) { chance *= Balance.careerPhysioInjuryFactor }
        return chance
    }

    /// 경기를 치른 뒤: 다쳐서 쉰 경기면 남은 경기를 하나 줄이고, 뛴 경기면 다칠지 굴린다.
    /// 선수 모드에서 내 선수가 나선 경기에만 굴리므로 구단 모드의 결과는 바뀌지 않는다.
    mutating func updateCareerInjury(_ career: inout Career, me: Player, played: Bool, kind: MatchKind) -> [String] {
        if let injury = career.injury {
            let left = injury.matchesLeft - 1
            if left <= 0 {
                career.injury = nil
                return ["부상에서 돌아왔습니다. 다음 경기부터 나설 수 있습니다."]
            }
            career.injury?.matchesLeft = left
            return ["\(injury.part.label) 부상으로 쉬는 중: \(left)경기 남았습니다."]
        }
        guard played else { return [] }
        let chance = careerInjuryChance * (kind == .friendly ? Balance.careerInjuryFriendlyFactor : 1)
        guard rng.chance(chance) else { return [] }
        let roll = rng.double(0...1)
        let range = roll < 0.6 ? Balance.careerInjuryLight : roll < 0.9 ? Balance.careerInjuryMedium : Balance.careerInjurySevere
        let matches = rng.int(range)
        let parts = CareerInjuryPart.candidates(for: me.position)
        let part = parts[rng.int(0...(parts.count - 1))]
        let injury = CareerInjury(part: part, matchesLeft: matches, total: matches)
        career.injury = injury
        post("\(me.name)이(가) \(part.label)을(를) 다쳤습니다 (\(injury.severityLabel)). \(matches)경기 쉬어야 합니다.")
        return ["\(part.label) 부상 (\(injury.severityLabel)): \(matches)경기 결장"]
    }

    /// 경기를 시작할 때 다친 내 선수를 로스터에서 잠시 뺀다. 사람이 모자라면 구단이 대체 선수를 불러오고,
    /// 그래도 경기를 치를 수 없으면 그대로 둔다 (다친 채로 뛴다).
    /// 돌려놓을 자리를 돌려준다. 경기 엔진에 넘길 선수 명단을 만든 뒤 `returnSidelinedCareerPlayer`로 되돌린다.
    mutating func sidelineInjuredCareerPlayer() -> Int? {
        guard isCareer, careerInjured, let id = career?.playerID,
              let index = teams[userTeamID].roster.firstIndex(of: id)
        else { return nil }
        teams[userTeamID].roster.remove(at: index)
        // 야구 로스터는 야수가 딱 맞게 짜여 있어서, 모자라면 구단이 대체 선수를 불러온다.
        if !canField(teams[userTeamID]) { ensurePlayable(userTeamID) }
        if canField(teams[userTeamID]) { return index }
        teams[userTeamID].roster.insert(id, at: index)
        return nil
    }

    mutating func returnSidelinedCareerPlayer(at index: Int?) {
        guard let index, let id = career?.playerID, !teams[userTeamID].roster.contains(id) else { return }
        teams[userTeamID].roster.insert(id, at: min(index, teams[userTeamID].roster.count))
    }

    /// 화면 확인용: 내 선수를 다치게 하고, 받은 연봉 몇 경기 몫과 장비 1단계, 팬(야구·축구·농구)을 쥐여 준다.
    public mutating func generateDemoCareerInjury() {
        guard var career, let me = players[career.playerID] else { return }
        let part = CareerInjuryPart.candidates(for: me.position)[0]
        career.injury = CareerInjury(part: part, matchesLeft: 3, total: 4)
        career.earnings += me.contract.salary / 2
        career.gearLevel = max(1, career.gearLevel ?? 0)
        if career.fans == nil { career.supporters = max(career.supporters ?? 0, 3_200) }
        self.career = career
    }
}
