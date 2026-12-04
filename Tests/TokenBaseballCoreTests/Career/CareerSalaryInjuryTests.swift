import Foundation
import Testing
@testable import TokenBaseballCore

@Suite struct CareerSalaryInjuryTests {
    // MARK: 연봉 지갑

    @Test func 연봉은_지갑에_쌓이고_토큰과_따로_쓴다() throws {
        var game = TestCareer.make(.shortstop, seed: 41)
        #expect(game.careerCash == 0)
        // 훈련 포인트가 아무리 많아도 연봉이 없으면 살 수 없다.
        TestGame.addTokens(&game, 2_000_000_000, id: "rich", at: TestGame.hours(1))
        #expect(game.careerPurchaseBlockedReason(.physio) != nil)
        #expect(throws: GameError.self) { try game.buyCareerPurchase(.physio) }

        var auto = CareerAuto()
        auto.acceptsTransfers = false
        for _ in 0..<12 { try auto.playOne(&game) }
        let earned = try #require(game.career).earnings
        #expect(earned > 0)
        #expect(game.careerCash == earned)

        let cost = game.careerPurchaseCost(.physio)
        #expect(cost > 0 && cost <= game.careerCash)
        let points = game.funds.balance
        try game.buyCareerPurchase(.physio)
        #expect(game.careerCash == earned - cost)
        #expect(game.funds.balance == points)
        #expect(game.career?.earnings == earned)
        #expect(game.careerHasStaff(.physio))
        #expect(throws: GameError.self) { try game.buyCareerPurchase(.physio) }
    }

    @Test func 물리치료사는_다칠_확률을_절반으로_줄인다() throws {
        var game = TestCareer.make(.forward, seed: 42)
        let before = game.careerInjuryChance
        #expect(before > 0)
        game.career?.earnings = 1_000_000_000
        try game.buyCareerPurchase(.physio)
        #expect(abs(game.careerInjuryChance - before * Balance.careerPhysioInjuryFactor) < 1e-9)
        // 다음 시즌에는 다시 써야 한다.
        game.season += 1
        #expect(!game.careerHasStaff(.physio))
    }

    @Test func 영양사가_있으면_컨디션이_최악으로_떨어지지_않는다() throws {
        var game = TestCareer.make(.shortstop, seed: 43)
        game.career?.earnings = 1_000_000_000
        try game.buyCareerPurchase(.nutritionist)
        var auto = CareerAuto()
        auto.acceptsTransfers = false
        for _ in 0..<30 {
            try auto.playOne(&game)
            #expect(game.careerCondition != .worst)
        }
    }

    @Test func 장비는_세_단계까지_경기_능력을_올린다() throws {
        var game = TestCareer.make(.shootingGuard, seed: 44)
        game.career?.earnings = 1_000_000_000
        let base = game.careerFormModifier
        var last = 0
        for level in 1...3 {
            let cost = game.careerPurchaseCost(.gear)
            #expect(cost > last)
            last = cost
            try game.buyCareerPurchase(.gear)
            #expect(game.careerGearLevel == level)
            #expect(abs(game.careerFormModifier - base - Double(level) * Balance.careerGearStep) < 1e-9)
        }
        #expect(game.careerPurchaseBlockedReason(.gear) != nil)
    }

    @Test(arguments: [Position.shortstop, .forward, .shootingGuard, .protector])
    func 팀_훈련_캠프는_동료를_키우고_시즌에_두_번이다(_ position: Position) throws {
        var game = TestCareer.make(position, seed: 51)
        let me = try #require(game.myPlayer)
        let team = try #require(game.careerTeamStrength)
        #expect(team.teams == game.teams(in: game.userTier).count)
        #expect((1...team.teams).contains(team.rank))
        #expect(team.leagueAverage > 0)

        game.career?.earnings = 1_000_000_000
        let first = game.careerPurchaseCost(.teamCamp)
        try game.buyCareerPurchase(.teamCamp)
        let after = try #require(game.careerTeamStrength)
        #expect(after.mine > team.mine)
        // 내 선수는 그대로다.
        #expect(game.myPlayer?.attributes == me.attributes)
        #expect(game.careerPurchaseCost(.teamCamp) > first)
        try game.buyCareerPurchase(.teamCamp)
        #expect(game.careerTeamCampsThisSeason == 2)
        #expect(throws: GameError.self) { try game.buyCareerPurchase(.teamCamp) }
        game.season += 1
        #expect(game.careerTeamCampsThisSeason == 0)
        #expect(game.careerPurchaseCost(.teamCamp) == first || game.myPlayer?.contract.salary != me.contract.salary)
    }

    // MARK: 부상

    /// 다친 내 선수는 네 종목 모두 경기에 나서지 않고, 남은 경기가 하나씩 준다.
    @Test(arguments: [Position.shortstop, .reliever, .forward, .goalkeeper, .shootingGuard, .protector])
    func 다치면_경기에_나서지_않는다(_ position: Position) throws {
        var game = TestCareer.make(position, seed: 45)
        var auto = CareerAuto()
        auto.acceptsTransfers = false
        try auto.playOne(&game)
        let id = try #require(game.career?.playerID)
        game.career?.injury = CareerInjury(part: .ankle, matchesLeft: 2, total: 2)
        // 다치면 화면 안내도 나오지 않는다고 말한다.
        #expect(game.careerFootballPlan?.starts != true)
        #expect(game.careerBasketballPlan?.starts != true)
        #expect(game.careerDuelPlan?.setIndex == nil)

        try auto.playOne(&game)
        #expect(game.career?.lastRating == nil, "\(position)")
        #expect(game.career?.injury?.matchesLeft == 1)
        #expect(game.teams[game.userTeamID].roster.contains(id))

        try auto.playOne(&game)
        #expect(game.career?.lastRating == nil, "\(position)")
        #expect(game.career?.injury == nil)
    }

    /// 나를 빼면 사람이 모자라는 로스터(야구는 야수가 딱 아홉 명)면 구단이 대체 선수를 불러오고, 나는 쉰다.
    @Test(arguments: [Position.shortstop, .protector])
    func 사람이_모자라면_대체_선수를_불러온다(_ position: Position) throws {
        var game = TestCareer.make(position, seed: 46)
        let id = try #require(game.career?.playerID)
        if position == .protector {
            var roster = game.teams[game.userTeamID].roster.filter { $0 != id }
            roster = Array(roster.prefix(DuelLineupBuilder.setsPerMatch - 1)) + [id]
            game.teams[game.userTeamID].roster = roster
        }
        let before = game.teams[game.userTeamID].roster.count
        game.career?.injury = CareerInjury(part: .wrist, matchesLeft: 3, total: 3)
        TestGame.addTokens(&game, 5_000_000, id: "m", at: TestGame.hours(5))
        try game.startMatch(now: TestGame.hours(5))
        let roster = game.teams[game.userTeamID].roster
        #expect(roster.contains(id))
        #expect(roster.count > before)
        game.runMatchToEnd()
        #expect(game.career?.lastRating == nil)
        #expect(game.career?.injury?.matchesLeft == 2)
    }

    @Test func 치료는_연봉으로_받고_경기_사이에_한_번이다() throws {
        var game = TestCareer.make(.forward, seed: 47)
        #expect(game.careerTreatmentBlockedReason(.therapy) != nil)
        game.career?.earnings = 1_000_000_000
        game.career?.injury = CareerInjury(part: .knee, matchesLeft: 6, total: 6)
        let cash = game.careerCash
        let points = game.funds.balance
        try game.treatCareerInjury(.rehab)
        #expect(game.career?.injury?.matchesLeft == 3)
        #expect(game.careerCash == cash - game.careerTreatmentCost(.rehab))
        #expect(game.funds.balance == points)
        #expect(throws: GameError.self) { try game.treatCareerInjury(.intensive) }

        var auto = CareerAuto()
        auto.acceptsTransfers = false
        try auto.playOne(&game)
        #expect(game.career?.injury?.matchesLeft == 2)
        try game.treatCareerInjury(.intensive)
        #expect(game.career?.injury == nil)
    }

    @Test func 비시즌이_지나면_부상이_낫는다() {
        var game = TestCareer.make(.shortstop, seed: 48)
        game.career?.injury = CareerInjury(part: .hamstring, matchesLeft: 9, total: 9)
        game.careerStartSeason()
        #expect(game.career?.injury == nil)
    }

    @Test func 다친_채로_저장했다_읽어도_그대로다() throws {
        var game = TestCareer.make(.center5, seed: 49)
        game.career?.injury = CareerInjury(part: .knee, matchesLeft: 4, total: 5)
        game.career?.earnings = 3_000_000
        game.career?.salarySpent = 1_000_000
        game.career?.gearLevel = 2
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("injury-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try SaveStore(fileURL: url).save(GameSave(game: game))
        let loaded = try #require(try SaveStore(fileURL: url).load()?.game)
        #expect(loaded == game)
        #expect(loaded.careerInjury?.matchesLeft == 4)
        #expect(loaded.careerCash == 2_000_000)
    }

    /// 오래 뛰면 실제로 다치고, 다친 동안은 나서지 않다가 돌아온다.
    @Test func 오래_뛰면_다치고_돌아온다() throws {
        var game = TestCareer.make(.forward, seed: 50)
        var auto = CareerAuto()
        auto.acceptsTransfers = false
        var injuredAt: Int?
        for match in 0..<300 {
            try auto.playOne(&game)
            if game.careerInjured { injuredAt = match; break }
        }
        let start = try #require(injuredAt)
        #expect(game.news.contains { $0.text.contains("다쳤습니다") })
        let left = try #require(game.careerInjury).matchesLeft
        for _ in 0..<left {
            #expect(game.careerInjured)
            try auto.playOne(&game)
            #expect(game.career?.lastRating == nil || game.phase == .offseason)
        }
        #expect(!game.careerInjured, "다친 경기 \(start)")
    }
}
