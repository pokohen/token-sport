import Foundation
import Testing
@testable import TokenBaseballCore

/// 포지션 변경 (시즌에 한 번).
@Suite struct CareerPositionTests {
    @Test func 바꿀_수_있는_포지션은_같은_무리_안이다() {
        #expect(Set(TestCareer.make(.shortstop).careerPositionChoices) == Set(CareerSetup.batterPositions).subtracting([.shortstop]))
        #expect(TestCareer.make(.starter).careerPositionChoices == [.reliever])
        #expect(Set(TestCareer.make(.forward).careerPositionChoices) == [.defender, .midfielder])
        #expect(TestCareer.make(.goalkeeper).careerPositionChoices.isEmpty)
        #expect(TestCareer.make(.goalkeeper).careerPositionChangeBlockedReason() != nil)
        #expect(TestCareer.make(.center5).careerPositionChoices.count == 4)
        #expect(Set(TestCareer.make(.human).careerPositionChoices) == [.alien, .protector])
    }

    @Test func 능력치는_그대로이고_능력은_새_포지션으로_다시_계산된다() throws {
        var game = TestCareer.make(.shortstop, seed: 5)
        let id = try #require(game.career?.playerID)
        let attributes = try #require(game.players[id]?.attributes)
        let preview = game.careerAbility(at: .designated)
        let trust = try #require(game.career?.trust)
        try game.changeCareerPosition(to: .designated)
        let me = try #require(game.players[id])
        #expect(me.position == .designated)
        #expect(me.attributes == attributes)
        #expect(abs(me.ability - preview) < 0.0001)
        #expect(me.potential >= me.ability)
        #expect(game.careerTrainableKeys == Attributes.weights(for: .designated).map(\.0))
        #expect(game.career?.trust == max(0, trust - Balance.careerPositionChangeTrust))
        #expect(game.news.contains { $0.text.contains("포지션을") })
    }

    @Test func 시즌에_한_번만_바꾸고_다음_시즌에는_다시_바꿀_수_있다() throws {
        var game = TestCareer.make(.midfielder, seed: 6)
        try game.changeCareerPosition(to: .forward)
        #expect(throws: GameError.self) { try game.changeCareerPosition(to: .defender) }
        game.season += 1
        #expect(game.careerPositionChangeBlockedReason(.defender) == nil)
        #expect(throws: GameError.self) { try game.changeCareerPosition(to: .goalkeeper) }
    }

    @Test func 시즌_목표의_종류가_달라지면_새_목표를_받는다() throws {
        var game = TestCareer.make(.midfielder, seed: 7)
        #expect(game.career?.goal?.kind == .points)
        try game.changeCareerPosition(to: .forward)
        #expect(game.career?.goal?.kind == .goals)
    }

    @Test func 경기_중에는_바꿀_수_없고_e스포츠는_감독_신뢰가_그대로다() throws {
        var game = TestCareer.make(.starter, seed: 8)
        try game.startMatch(now: TestGame.start)
        #expect(game.careerPositionChangeBlockedReason(.reliever) != nil)
        game.runMatchToEnd()
        try game.changeCareerPosition(to: .reliever)
        #expect(game.myPlayer?.position == .reliever)

        var duel = TestCareer.make(.human, seed: 9)
        let trust = duel.career?.trust
        try duel.changeCareerPosition(to: .protector)
        #expect(duel.career?.trust == trust)
    }

    @Test func 저장했다_불러와도_바꾼_시즌이_남는다() throws {
        var game = TestCareer.make(.pointGuard, seed: 10)
        try game.changeCareerPosition(to: .center5)
        let loaded = try JSONDecoder().decode(Game.self, from: JSONEncoder().encode(game))
        #expect(loaded.myPlayer?.position == .center5)
        #expect(loaded.career?.positionChangedSeason == game.season)
    }
}

/// 스카우트를 미리 돌려보내기와 잔류 선언.
@Suite struct CareerStayTests {
    func watched(interest: Double) throws -> (Game, TeamID) {
        var game = TestCareer.make(.shortstop, seed: 71)
        let id = try #require(game.career?.playerID)
        for (key, _) in Attributes.weights(for: .shortstop) { game.players[id]?.attributes[key] = 48 }
        game.players[id]?.potential = 90
        let upper = try #require(game.teams(in: .citizenSemiPro).first).id
        game.career?.scouts = [CareerScout(teamID: upper, interest: interest)]
        game.career?.matchesAtClub = Balance.careerOfferCooldown
        return (game, upper)
    }

    @Test func 돌려보낸_구단은_떠나고_이번_시즌에는_다시_오지_않는다() throws {
        var (game, team) = try watched(interest: 50)
        try game.dismissCareerScout(team)
        #expect(game.careerScouts.isEmpty)
        #expect(game.career?.declinedClubs == [team])
        // 새 스카우트가 여러 번 와도 그 구단은 오지 않는다.
        let me = try #require(game.myPlayer)
        for _ in 0..<40 {
            var career = try #require(game.career)
            _ = game.updateCareerScouts(&career, me: me, performance: .init(rating: 8.5, line: ""), kind: .regular)
            #expect(!(career.scouts ?? []).contains { $0.teamID == team })
            game.career = career
        }
        #expect(throws: GameError.self) { try game.dismissCareerScout(team) }
        // 새 시즌에는 다시 지켜볼 수 있다.
        game.refreshCareerScoutsForSeason()
        #expect(game.career?.declinedClubs == nil)
    }

    @Test func 제안이_와_있으면_제안을_거절해야_한다() throws {
        var (game, team) = try watched(interest: 90)
        game.resolveCareerMarketAfterMatch()
        #expect(game.career?.offers.first?.teamID == team)
        #expect(throws: GameError.self) { try game.dismissCareerScout(team) }
    }

    @Test func 잔류를_선언하면_이적_제안이_오지_않고_끄면_다시_온다() throws {
        var (game, team) = try watched(interest: 90)
        try game.requestCareerTransfer()
        game.setCareerRefusesTransfers(true)
        #expect(game.career?.transferRequested == false)
        #expect(throws: GameError.self) { try game.requestCareerTransfer() }
        game.resolveCareerMarketAfterMatch()
        #expect(game.career?.offers.isEmpty == true)
        #expect(game.careerScouts.first?.teamID == team)
        game.setCareerRefusesTransfers(false)
        #expect(game.career?.refusesTransfers == nil)
        game.resolveCareerMarketAfterMatch()
        #expect(game.career?.offers.first?.teamID == team)
    }
}
