import Foundation

/// 선수 모드: 시즌이 끝날 때 팔린 내 유니폼과 그 인센티브.
public struct CareerJerseySale: Codable, Equatable, Sendable {
    public var season: Int
    /// 팔린 유니폼 수.
    public var units: Int
    /// 연봉 지갑에 들어온 인센티브.
    public var amount: Int

    public init(season: Int, units: Int, amount: Int) {
        self.season = season
        self.units = units
        self.amount = amount
    }
}

/// 선수 모드: 팬 수와 유니폼 판매 인센티브.
/// e스포츠는 원래 팬 수(`Career.fans`)를 쌓고 명성을 거기서 계산한다. 야구·축구·농구는 명성(0~100)은 그대로 두고,
/// 팬 수(`Career.supporters`)를 따로 쌓는다. 두 갈래 모두 시즌이 끝날 때 팬 수만큼 유니폼이 팔려 인센티브가 들어온다.
extension Game {
    /// 내 선수의 팬 수. e스포츠는 원래 팬, 다른 종목은 따로 쌓는 팬. 예전 저장 파일은 명성으로 어림한다.
    public var careerFans: Int? {
        guard let career, !career.retired else { return nil }
        return career.fans ?? career.supporters ?? Self.careerSupportersSeed(fame: career.fame)
    }

    /// 예전 저장 파일(팬 수가 없다)의 처음 팬 수. 명성으로 어림한다: 명성 50 ≈ 1만 명, 80 ≈ 16만 명, 90 ≈ 40만 명.
    /// 시뮬레이션에서 그 명성의 선수가 모은 팬 수에 맞췄다.
    static func careerSupportersSeed(fame: Double) -> Int {
        guard fame > 0 else { return 0 }
        return max(0, Int(pow(10, 2 + min(100, fame) * 0.04)) - 100)
    }

    /// 야구·축구·농구의 팬을 더한다 (e스포츠는 `Career.fans`를 쓰므로 건드리지 않는다). 늘어난 수를 돌려준다.
    @discardableResult
    func addCareerSupporters(_ career: inout Career, _ gain: Double) -> Int {
        guard career.fans == nil else { return 0 }
        let current = career.supporters ?? Self.careerSupportersSeed(fame: career.fame)
        let added = max(0, Int((gain * Balance.careerFanRoom(current)).rounded()))
        career.supporters = current + added
        return added
    }

    /// 지금 팬 수의 몫으로 더한다 (시상, 라이벌, 활동). 적어도 `minimum`명.
    @discardableResult
    func addCareerSupporters(_ career: inout Career, share: Double, minimum: Double) -> Int {
        let current = career.supporters ?? Self.careerSupportersSeed(fame: career.fame)
        return addCareerSupporters(&career, max(minimum, Double(current) * share))
    }

    /// 야구·축구·농구: 경기에 나서면 팬이 는다. 리그가 높을수록, 평점이 좋을수록 많이 늘고, 팬이 팬을 부른다.
    func gainCareerSupporters(_ career: inout Career, me: Player, performance: CareerPerformance?, kind: MatchKind) -> [String] {
        guard career.fans == nil, let performance, kind != .friendly else { return [] }
        let current = career.supporters ?? Self.careerSupportersSeed(fame: career.fame)
        let form = clamp((performance.rating - me.position.sport.careerRatingBaseline + 1) / 1.5, 0.2, 2.5)
        // 선발 투수는 나오는 경기가 적어서 한 번에 더 많이 는다.
        let rarity = me.position == .starter ? Balance.careerFanStarterFactor : 1
        let playoff = kind == .playoff ? 2.0 : 1.0
        let gain = (Double(Balance.careerFanBase(teams[userTeamID].tier)) + Double(current) * Balance.careerFanShare)
            * form * rarity * playoff
        let added = addCareerSupporters(&career, gain)
        return added > 0 ? ["팬 +\(fansText(added))"] : []
    }

    /// 팬이 이만큼일 때 한 시즌에 팔리는 유니폼 수. 팬이 많을수록 사는 몫이 조금씩 준다.
    public static func careerJerseyUnits(fans: Int) -> Int {
        let fans = Double(max(0, fans))
        return Int(fans * Balance.careerJerseyBuyRate / (1 + fans / Balance.careerJerseySaturation))
    }

    /// 지금 팬 수로 이번 시즌이 끝날 때 받을 인센티브 (어림값).
    public var careerJerseyEstimate: (units: Int, amount: Int)? {
        guard let fans = careerFans, career?.isFreeAgent == false else { return nil }
        let units = Self.careerJerseyUnits(fans: fans)
        return (units, units * Balance.careerJerseyRoyalty)
    }

    /// 정규 시즌이 끝날 때: 팬 수만큼 유니폼이 팔리고 인센티브가 연봉 지갑에 들어온다. 이번 시즌에 한 경기라도 나서야 한다.
    mutating func payCareerJerseyIncentive(_ career: inout Career) {
        guard !career.isFreeAgent, career.seasonRatedGames > 0 else { return }
        let fans = career.fans ?? career.supporters ?? Self.careerSupportersSeed(fame: career.fame)
        let units = Self.careerJerseyUnits(fans: fans)
        guard units > 0 else { return }
        let amount = units * Balance.careerJerseyRoyalty
        career.incentives = (career.incentives ?? 0) + amount
        career.lastJersey = CareerJerseySale(season: season, units: units, amount: amount)
        post("이번 시즌 내 유니폼이 \(units.formatted())장 팔렸습니다. 인센티브 ₩\(amount.formatted())이 연봉 지갑에 들어왔습니다.")
    }
}
