import Foundation
import Testing
@testable import TokenBaseballCore

/// 경기 중 지시: 구단 모드는 전술 성향, 선수 모드는 내 플레이 스타일을 경기 중에 바꾼다. 이번 경기에만 적용된다.
@Suite struct LiveOrderTests {
    static func footballClub() -> Game {
        Game.newGame(setup: .init(city: "수원", name: "수원 테스트 FC"), now: TestGame.start, seed: 91, sport: .football)
    }

    @Test func 구단_모드는_경기_중에_전술_성향을_바꾼다() throws {
        var game = Self.footballClub()
        game.setTactic(.balanced)
        #expect(!game.canChangeLiveTactic)
        try game.startMatch(now: TestGame.hours(1))
        #expect(game.canChangeLiveTactic)
        #expect(game.liveTactic == .balanced)
        for _ in 0..<30 { game.stepMatch() }

        game.setLiveTactic(.attacking)
        let live = try #require(game.liveFootball)
        let mine = live.userIsHome ? live.state.home : live.state.away
        #expect(mine.tactic == .attacking)
        #expect(live.state.log.last?.text.contains("공격적으로") == true)
        // 경기 전 설정은 그대로다.
        #expect(game.userTeam.tactic == .balanced)

        game.runMatchToEnd()
        #expect(!game.canChangeLiveTactic)
        #expect(game.userTeam.tactic == .balanced)
    }

    @Test func 같은_성향으로_바꾸면_아무_일도_없다() throws {
        var game = Self.footballClub()
        try game.startMatch(now: TestGame.hours(1))
        let before = try #require(game.liveFootball)
        game.setLiveTactic(game.liveTactic ?? .balanced)
        #expect(game.liveFootball == before)
    }

    @Test func 선수_모드는_전술을_못_바꾸고_내_플레이_스타일을_바꾼다() throws {
        var game = TestCareer.make(.forward, seed: 92)
        game.setCareerStyle(.link)
        try game.startMatch(now: TestGame.hours(1))
        #expect(!game.canChangeLiveTactic)
        #expect(game.canChangeLiveCareerStyle)
        #expect(game.liveCareerStyle == .link)

        game.setLiveCareerStyle(.greedy)
        #expect(game.liveCareerStyle == .greedy)
        #expect(game.career?.style == .link)
        game.setLiveCareerStyle(.balanced)
        #expect(game.liveCareerStyle == .balanced)
        game.runMatchToEnd()
        #expect(!game.canChangeLiveCareerStyle)
        #expect(game.career?.style == .link)
    }

    @Test func 골키퍼는_경기_중에도_플레이_스타일이_없다() throws {
        var game = TestCareer.make(.goalkeeper, seed: 93)
        try game.startMatch(now: TestGame.hours(1))
        #expect(!game.canChangeLiveCareerStyle)
    }

    @Test func 농구_선수도_경기_중에_플레이_스타일을_바꾼다() throws {
        var game = TestCareer.make(.shootingGuard, seed: 94)
        try game.startMatch(now: TestGame.hours(1))
        #expect(game.canChangeLiveCareerStyle)
        game.setLiveCareerStyle(.defensive)
        #expect(game.liveCareerStyle == .defensive)
        #expect(game.career?.style == nil)
    }
}
