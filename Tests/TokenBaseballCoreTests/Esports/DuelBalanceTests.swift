import Foundation
import Testing
@testable import TokenBaseballCore

/// e스포츠 선수 모드: 시상·라이벌 보상, 역할 표시, 팀의 힘이 1:1 대전의 규칙에 맞는지.
@Suite struct DuelBalanceTests {
    @Test func 시상은_팬으로_한_번에_준다() throws {
        var game = TestCareer.make(.human, seed: 61)
        game.career?.fans = 50_000
        let name = try #require(game.myPlayer).name
        for title in ["MVP", "다승왕"] {
            game.awards.append(AwardRecord(
                season: game.season, tier: game.userTier, title: title, playerName: name,
                teamName: game.userTeam.name, detail: "", isMine: true))
        }
        game.closeCareerSeason()
        let expected = Int((50_000 * Balance.duelFanAwardShare * Balance.duelFanRoom(50_000)).rounded())
        let fans = try #require(game.career?.fans)
        // 시즌 목표를 채웠다면 그 팬도 더해진다.
        #expect(fans == 50_000 + expected || fans == 50_000 + expected + (50_000 + expected) / 10)
        #expect(game.career?.awards.count == 2)
        #expect(abs((game.career?.fame ?? 0) - Balance.duelFame(fans: fans)) < 1e-9)
    }

    @Test func 역할은_팀_전체_출전_순서로_정한다() throws {
        var game = TestCareer.make(.protector, seed: 62)
        let me = try #require(game.myPlayer)
        let others = game.roster(of: game.userTeamID).filter { $0.id != me.id && $0.position.sport == .duel }
            .sorted { $0.ability > $1.ability }
        #expect(others.count >= 4)
        func setAbility(_ value: Double) {
            var player = game.players[me.id]!
            for key in Attributes.Key.all(for: .duel) { player.attributes[key] = value }
            game.players[me.id] = player
        }
        setAbility(99)
        #expect(game.careerRole(on: game.userTeamID) == .starter)
        setAbility(1)
        #expect(game.careerRole(on: game.userTeamID) == .prospect)
    }

    @Test func 팀의_힘은_에이스를_무겁게_친다() throws {
        let game = TestCareer.make(.alien, seed: 63)
        let team = game.teams[game.userTeamID]
        let order = try #require(DuelLineupBuilder.build(team: team, players: game.players))
        let top = order.prefix(3).compactMap { game.players[$0]?.ability }
        let expected = zip(top, [0.4, 0.35, 0.25]).reduce(0) { $0 + $1.0 * $1.1 }
        #expect(abs(DuelLineupBuilder.strength(team: team, players: game.players) - expected) < 1e-9)
        #expect(Balance.duelStrengthWeights.reduce(0, +) == 1)
    }
}
