import Foundation

/// 선수 모드: 연봉 지갑. 경기마다 받은 연봉이 쌓이고, 여기서 쓴다.
/// 토큰으로 버는 훈련 포인트와는 따로 셈한다: 훈련 포인트로는 살 수 없고, 연봉으로는 훈련할 수 없다.
public enum CareerPurchase: String, CaseIterable, Codable, Sendable {
    /// 전담 물리치료사: 이번 시즌 동안 부상 확률이 절반이 된다.
    case physio
    /// 전담 영양사: 이번 시즌 동안 컨디션이 "최악"으로 떨어지지 않고, "나쁨"도 덜 나온다.
    case nutritionist
    /// 장비 한 단계 올리기: 경기에서 능력 +1%씩, 세 단계까지. 한 번 사면 계속 쓴다.
    case gear
    /// 팀 훈련 캠프 후원: 동료 모두의 능력치가 오른다. 시즌에 두 번까지, 할 때마다 비싸진다.
    case teamCamp
}

/// 선수 모드: 부상을 빨리 낫게 하는 치료. 연봉으로 산다. 경기와 경기 사이에 하나.
public enum CareerTreatment: String, CaseIterable, Codable, Sendable {
    /// 물리치료: 쉬어야 할 경기가 하나 준다.
    case therapy
    /// 재활 프로그램: 세 경기 준다.
    case rehab
    /// 집중 치료: 바로 낫는다.
    case intensive

    /// 줄어드는 경기 수. nil이면 바로 낫는다.
    public var matches: Int? {
        switch self {
        case .therapy: 1
        case .rehab: 3
        case .intensive: nil
        }
    }
}

extension Game {
    // MARK: 지갑

    /// 지금 쓸 수 있는 연봉: 받은 연봉과 유니폼 인센티브의 합에서 쓴 만큼을 뺀 값.
    public var careerCash: Int {
        guard let career else { return 0 }
        return max(0, career.earnings + (career.incentives ?? 0) - (career.salarySpent ?? 0))
    }

    /// 값을 매기는 기준: 내 연봉의 한 경기 몫. 연봉이 오르면 값도 오른다.
    var careerPayPerMatch: Int {
        let salary = myPlayer?.contract.salary ?? 0
        return max(Balance.careerWalletMinPay, salary / max(1, roundsPerSeason))
    }

    /// 연봉이 모자라면 그 이유. 넉넉하면 nil.
    func insufficientCashReason(_ cost: Int) -> String? {
        careerCash >= cost ? nil : String(localized: "연봉이 모자랍니다.")
    }

    mutating func spendCash(_ amount: Int) {
        let spent = career?.salarySpent ?? 0
        career?.salarySpent = spent + amount
    }

    // MARK: 전담 스태프와 장비

    /// 지금 장비 단계 (0~3).
    public var careerGearLevel: Int { career?.gearLevel ?? 0 }

    /// 장비가 경기 능력에 주는 변화 (0.01 = +1%).
    public var careerGearBonus: Double { Double(careerGearLevel) * Balance.careerGearStep }

    /// 이번 시즌에 이 스태프를 쓰고 있는지.
    public func careerHasStaff(_ purchase: CareerPurchase) -> Bool {
        switch purchase {
        case .physio: career?.physioSeason == season
        case .nutritionist: career?.nutritionistSeason == season
        case .gear, .teamCamp: false
        }
    }

    /// 이번 시즌에 팀 훈련 캠프를 후원한 횟수.
    public var careerTeamCampsThisSeason: Int {
        career?.teamCampSeason == season ? (career?.teamCampCount ?? 0) : 0
    }

    /// 우리 팀의 전력과 리그 안에서의 자리: 리그 평균, 순위(1이 가장 강하다), 팀 수.
    public var careerTeamStrength: (mine: Double, leagueAverage: Double, rank: Int, teams: Int)? {
        guard isCareer, myPlayer?.teamID != nil else { return nil }
        let league = teams(in: userTier).map { (id: $0.id, value: strength(of: $0.id)) }
        guard let mine = league.first(where: { $0.id == userTeamID })?.value, !league.isEmpty else { return nil }
        let average = league.reduce(0) { $0 + $1.value } / Double(league.count)
        let rank = league.filter { $0.value > mine }.count + 1
        return (mine, average, rank, league.count)
    }

    public func careerPurchaseCost(_ purchase: CareerPurchase) -> Int {
        let multiple: Double = switch purchase {
        case .physio: Balance.careerPhysioCost
        case .nutritionist: Balance.careerNutritionistCost
        case .gear: Balance.careerGearCost[min(careerGearLevel, Balance.careerGearCost.count - 1)]
        case .teamCamp: Balance.careerTeamCampCost * pow(Balance.careerTeamCampCostGrowth, Double(careerTeamCampsThisSeason))
        }
        return Int((Double(careerPayPerMatch) * multiple / 1_000).rounded()) * 1_000
    }

    /// 지금 살 수 없는 이유. 살 수 있으면 nil.
    public func careerPurchaseBlockedReason(_ purchase: CareerPurchase) -> String? {
        guard let career, !career.retired, players[career.playerID] != nil else { return String(localized: "선수가 없습니다.") }
        switch purchase {
        case .physio, .nutritionist:
            if careerHasStaff(purchase) { return String(localized: "이번 시즌에는 이미 함께하고 있습니다.") }
        case .gear:
            if careerGearLevel >= Balance.careerGearCost.count { return String(localized: "장비가 이미 최고 단계입니다.") }
        case .teamCamp:
            if career.isFreeAgent { return String(localized: "소속 구단이 있어야 합니다.") }
            if isMatchLive { return String(localized: "진행 중인 경기가 끝난 뒤에 할 수 있습니다.") }
            if careerTeamCampsThisSeason >= Balance.careerTeamCampPerSeason {
                return String(localized: "팀 훈련 캠프는 시즌에 두 번까지 후원할 수 있습니다.")
            }
        }
        return insufficientCashReason(careerPurchaseCost(purchase))
    }

    /// 연봉으로 스태프를 쓰거나 장비를 산다.
    public mutating func buyCareerPurchase(_ purchase: CareerPurchase) throws {
        if let reason = careerPurchaseBlockedReason(purchase) { throw GameError(reason) }
        spendCash(careerPurchaseCost(purchase))
        switch purchase {
        case .physio: career?.physioSeason = season
        case .nutritionist: career?.nutritionistSeason = season
        case .gear:
            let level = careerGearLevel
            career?.gearLevel = level + 1
        case .teamCamp:
            let count = careerTeamCampsThisSeason
            career?.teamCampSeason = season
            career?.teamCampCount = count + 1
            boostCareerTeammates()
        }
    }

    // MARK: 치료

    public func careerTreatmentCost(_ treatment: CareerTreatment) -> Int {
        let multiple: Double = switch treatment {
        case .therapy: Balance.careerTherapyCost
        case .rehab: Balance.careerRehabCost
        case .intensive: Balance.careerIntensiveCost
        }
        return Int((Double(careerPayPerMatch) * multiple / 1_000).rounded()) * 1_000
    }

    /// 지금 이 치료를 받을 수 없는 이유. 받을 수 있으면 nil.
    public func careerTreatmentBlockedReason(_ treatment: CareerTreatment) -> String? {
        guard let career, !career.retired, players[career.playerID] != nil else { return String(localized: "선수가 없습니다.") }
        guard career.injury != nil else { return String(localized: "다친 곳이 없습니다.") }
        if isMatchLive { return String(localized: "진행 중인 경기가 끝난 뒤에 받을 수 있습니다.") }
        if career.treatmentUsed == true {
            return String(localized: "치료는 경기 사이에 한 번만 받을 수 있습니다. 다음 경기를 치르면 다시 받을 수 있습니다.")
        }
        return insufficientCashReason(careerTreatmentCost(treatment))
    }

    /// 연봉으로 치료를 받는다: 쉬어야 할 경기가 줄거나 바로 낫는다.
    public mutating func treatCareerInjury(_ treatment: CareerTreatment) throws {
        if let reason = careerTreatmentBlockedReason(treatment) { throw GameError(reason) }
        spendCash(careerTreatmentCost(treatment))
        guard var career, let injury = career.injury else { return }
        let left = treatment.matches.map { injury.matchesLeft - $0 } ?? 0
        career.injury = left > 0 ? CareerInjury(part: injury.part, matchesLeft: left, total: injury.total) : nil
        career.treatmentUsed = true
        self.career = career
    }

    /// 팀 훈련 캠프: 내 선수를 뺀 동료 모두의 세부 능력치가 오른다 (99까지, 내려가지는 않는다).
    mutating func boostCareerTeammates() {
        guard let me = career?.playerID else { return }
        let before = strength(of: userTeamID)
        for id in teams[userTeamID].roster where id != me {
            guard var player = players[id] else { continue }
            for key in Attributes.Key.all(for: player.position.sport) {
                let value = player.attributes[key]
                player.attributes[key] = max(value, min(99, value + Balance.careerTeamCampBoost))
            }
            players[id] = player
        }
        let after = strength(of: userTeamID)
        post("팀 훈련 캠프를 후원했습니다. 팀 전력 \(Int(before)) → \(Int(after)).")
    }
}
