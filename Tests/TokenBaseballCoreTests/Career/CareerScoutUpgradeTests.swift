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

    /// 다음 경기가 `ready`를 만족할 때까지 치른 뒤, 이적 제안 하나를 넣고 경기를 시작해 그 도중에 수락한다.
    private func acceptDuringMatch(
        _ game: inout Game, seed: UInt64, until ready: (Game) -> Bool
    ) throws -> (old: TeamID, target: TeamID) {
        var auto = CareerAuto()
        auto.acceptsTransfers = false
        var guardCount = 0
        while !ready(game) {
            game.career?.offers.removeAll { $0.kind == .transfer }
            try auto.playOne(&game)
            guardCount += 1
            try #require(guardCount < 200)
        }
        let old = game.userTeamID
        let target = try #require(game.teams.first { $0.id != old && $0.tier == game.userTier }).id
        game.career?.offers = [CareerOffer(
            id: 990, kind: .transfer, teamID: target, salary: 6_000_000, years: 2, role: .rotation, matchesLeft: 1)]
        auto.clock = auto.clock.addingTimeInterval(3600)
        TestGame.addTokens(&game, 5_000_000, id: "live-\(seed)", at: auto.clock)
        try game.startMatch(now: auto.clock)
        try game.acceptCareerOffer(990)
        #expect(game.userTeamID == old)
        return (old, target)
    }

    @Test func 컵_경기_중에_수락해도_경기_뒤에_옮기고_시즌이_이어진다() throws {
        var game = TestCareer.make(.shortstop, seed: 31)
        let (_, target) = try acceptDuringMatch(&game, seed: 31) { $0.nextMatch()?.kind == .cup && $0.tradeWindowOpen }
        let cupRounds = game.cup?.history.count ?? 0
        game.runMatchToEnd()
        #expect(game.userTeamID == target)
        #expect((game.cup?.history.count ?? 0) == cupRounds + 1)
        // 새 구단에서 다음 경기를 그대로 치를 수 있다.
        var auto = CareerAuto(clock: TestGame.hours(500))
        for _ in 0..<3 { try auto.playOne(&game) }
        #expect(game.career?.history.allSatisfy { $0.ratedGames > 0 || $0.season < game.season } == true)
    }

    @Test func 마지막_친선_경기_중에_수락하면_새_시즌을_새_구단에서_시작한다() throws {
        var game = TestCareer.make(.shortstop, seed: 32)
        let (_, target) = try acceptDuringMatch(&game, seed: 32) {
            $0.phase == .offseason && $0.friendliesPlayed == Balance.friendliesPerOffseason - 1
        }
        let season = game.season
        game.runMatchToEnd()
        #expect(game.phase == .regular)
        #expect(game.season == season + 1)
        #expect(game.userTeamID == target)
        #expect(game.career?.offers.contains { $0.kind == .transfer } == false)
        var auto = CareerAuto(clock: TestGame.hours(5000))
        try auto.playOne(&game)
        #expect(game.round == 1)
    }

    @Test func 경기_중에_수락한_채로_저장했다_읽어도_경기_뒤에_옮긴다() throws {
        var game = TestCareer.make(.forward, seed: 33)
        let (_, target) = try acceptDuringMatch(&game, seed: 33) { $0.phase == .regular && $0.round >= 2 && $0.tradeWindowOpen && $0.nextMatch()?.kind == .regular }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pending-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try SaveStore(fileURL: url).save(GameSave(game: game))
        var loaded = try #require(try SaveStore(fileURL: url).load()?.game)
        #expect(loaded == game)
        #expect(loaded.career?.pendingOfferID == 990)
        loaded.runMatchToEnd()
        #expect(loaded.userTeamID == target)
    }

    /// 한계 초월로 능력치가 120이 된 선수도 경기 엔진이 그대로 받는다: 평점이 정상 범위이고 능력치가 깎이지 않는다.
    @Test(arguments: [Position.shortstop, .starter, .forward, .goalkeeper, .shootingGuard, .protector])
    func 능력치_120으로도_경기를_치른다(_ position: Position) throws {
        var game = TestCareer.make(position, seed: 34)
        let id = try #require(game.career?.playerID)
        game.players[id]?.potential = Balance.careerTranscendMax
        for key in Attributes.Key.all(for: position.sport) { game.players[id]?.attributes[key] = 120 }
        var auto = CareerAuto()
        auto.acceptsTransfers = false
        for _ in 0..<20 { try auto.playOne(&game) }
        let career = try #require(game.career)
        let rated = career.seasonRatedGames + career.history.reduce(0) { $0 + $1.ratedGames }
        #expect(rated > 0)
        let average = (career.seasonRatingTotal + career.history.reduce(0) { $0 + $1.ratingTotal }) / Double(max(1, rated))
        #expect(average.isFinite && (0...10).contains(average), "\(position) \(average)")
        let me = try #require(game.myPlayer)
        #expect(me.ability > 99 && me.ability <= Balance.careerTranscendMax + 0.001, "\(position) \(me.ability)")
    }
}
