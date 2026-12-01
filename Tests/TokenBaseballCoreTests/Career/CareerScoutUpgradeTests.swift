import Foundation
import Testing
@testable import TokenBaseballCore

@Suite struct CareerScoutUpgradeTests {
    @Test func 스카우트는_다섯_구단까지_지켜본다() {
        #expect(Balance.careerScoutMax == 5)
    }

    @Test func 주전이어도_같은_리그_구단이_지켜본다() throws {
        var game = TestCareer.make(.shortstop, seed: 72)
        let id = try #require(game.career?.playerID)
        for (key, _) in Attributes.weights(for: .shortstop) { game.players[id]?.attributes[key] = 60 }
        #expect(game.careerRole(on: game.userTeamID) == .starter)
        let same = try #require(game.teams(in: game.userTier).first { $0.id != game.userTeamID }).id
        #expect(game.careerRole(on: same) != .prospect)
        #expect(game.careerScoutEligible(same))
        #expect(!game.careerScoutEligible(game.userTeamID))
    }

    @Test func 경기_중에_수락하면_경기가_끝난_뒤에_옮긴다() throws {
        var game = TestCareer.make(.shortstop, seed: 7)
        var auto = CareerAuto()
        for _ in 0..<3 { try auto.playOne(&game) }
        let oldTeam = game.userTeamID
        let target = try #require(game.teams(in: .citizenSemiPro).first).id
        game.career?.offers = [CareerOffer(
            id: 901, kind: .transfer, teamID: target, salary: 5_000_000, years: 2, role: .rotation, matchesLeft: 1)]

        TestGame.addTokens(&game, 5_000_000, id: "live", at: TestGame.hours(50))
        try game.startMatch(now: TestGame.hours(50))
        #expect(game.isMatchLive)
        try game.acceptCareerOffer(901)
        // 아직은 옛 구단에서 뛴다. 다른 답은 할 수 없다.
        #expect(game.userTeamID == oldTeam)
        #expect(game.careerPendingOffer?.id == 901)
        #expect(throws: GameError.self) { try game.declineCareerOffer(901) }
        #expect(throws: GameError.self) { try game.negotiateCareerOffer(901) }

        game.runMatchToEnd()
        #expect(!game.isMatchLive)
        #expect(game.userTeamID == target)
        #expect(game.career?.pendingOfferID == nil)
        #expect(game.career?.offers.isEmpty == true)
        #expect(game.myPlayer?.contract.salary == 5_000_000)
    }

    @Test func 재계약은_경기_중에도_바로_된다() throws {
        var game = TestCareer.make(.shortstop, seed: 7)
        var auto = CareerAuto()
        try auto.playOne(&game)
        game.career?.offers = [CareerOffer(
            id: 902, kind: .renewal, teamID: game.userTeamID, salary: 7_000_000, years: 3, role: .starter, matchesLeft: 99)]
        TestGame.addTokens(&game, 5_000_000, id: "live", at: TestGame.hours(50))
        try game.startMatch(now: TestGame.hours(50))
        try game.acceptCareerOffer(902)
        #expect(game.myPlayer?.contract.seasonsLeft == 3)
        #expect(game.career?.pendingOfferID == nil)
    }

    @Test func 잠재력이_99에_닿으면_한계_초월로_99를_넘긴다() throws {
        var game = TestCareer.make(.shortstop)
        let id = try #require(game.career?.playerID)
        TestGame.addTokens(&game, 2_000_000_000, id: "a", at: TestGame.hours(1))
        game.setCareerExtraTraining(true)
        for (key, _) in Attributes.weights(for: .shortstop) { game.players[id]?.attributes[key] = 99 }
        game.players[id]?.potential = 99
        #expect(game.careerTranscending)
        #expect(game.careerAttributeCap == 99)
        #expect(game.careerTrainingBlockedReason(.contact) != nil)

        // 한계 초월은 일반 한계 돌파보다 비싸다.
        let cost = game.careerBreakthroughCost
        #expect(cost > Balance.careerBreakthroughCost)
        try game.breakThroughCareer()
        #expect(game.myPlayer?.potential == 100)
        #expect(game.careerAttributeCap == 100)
        #expect(game.careerBreakthroughCost > Int(Double(cost) * game.careerSessionCostMultiplier))

        // 천장이 올라 능력치가 99를 넘어 자란다.
        #expect(game.careerTrainingBlockedReason(.contact) == nil)
        try game.trainCareer(.contact)
        #expect(try #require(game.myPlayer).attributes.contact > 99)

        // 최대까지 올리면 더는 넓힐 수 없다.
        game.players[id]?.potential = Balance.careerTranscendMax
        #expect(game.careerBreakthroughBlockedReason != nil)
        #expect(game.careerAttributeCap == Balance.careerTranscendMax)
    }

    @Test func 다른_선수의_천장은_99_그대로다() throws {
        let game = TestCareer.make(.shortstop)
        let other = try #require(game.players.values.first { $0.id != game.career?.playerID })
        var boosted = other
        boosted.potential = 110
        #expect(game.attributeCap(boosted) == 99)
    }
}
