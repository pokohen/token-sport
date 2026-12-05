import Foundation
import Testing
@testable import TokenBaseballCore

@Suite struct CareerFanTests {
    /// 야구·축구·농구도 경기에 나서면 팬이 쌓인다. e스포츠의 팬(`fans`)은 건드리지 않는다.
    @Test(arguments: [Position.shortstop, .forward, .shootingGuard])
    func 경기에_나서면_팬이_는다(_ position: Position) throws {
        var game = TestCareer.make(position, seed: 81)
        #expect(game.careerFans == 0)
        var auto = CareerAuto()
        auto.acceptsTransfers = false
        for _ in 0..<15 { try auto.playOne(&game) }
        let career = try #require(game.career)
        #expect(career.fans == nil)
        #expect((career.supporters ?? 0) > 0)
        #expect(game.careerFans == career.supporters)
    }

    @Test func 예전_저장_파일은_명성으로_팬을_어림한다() throws {
        var game = TestCareer.make(.shortstop, seed: 82)
        game.career?.supporters = nil
        game.career?.fame = 50
        let fans = try #require(game.careerFans)
        #expect((8_000...12_000).contains(fans))
        game.career?.fame = 80
        #expect((130_000...200_000).contains(game.careerFans ?? 0))
    }

    @Test func 유니폼은_팬이_많을수록_많이_팔리지만_몫은_준다() {
        #expect(Game.careerJerseyUnits(fans: 0) == 0)
        #expect(Game.careerJerseyUnits(fans: 10_000) == 199)
        let million = Game.careerJerseyUnits(fans: 1_000_000)
        let tenMillion = Game.careerJerseyUnits(fans: 10_000_000)
        #expect(million < tenMillion)
        #expect(Double(tenMillion) / 10_000_000 < Double(million) / 1_000_000)
    }

    /// 정규 시즌이 끝나면 팬 수만큼 유니폼이 팔려 인센티브가 연봉 지갑에 들어온다. 훈련 포인트는 그대로다.
    @Test(arguments: [Position.shortstop, .protector])
    func 시즌이_끝나면_유니폼_인센티브가_지갑에_들어온다(_ position: Position) throws {
        var game = TestCareer.make(position, seed: 83)
        var auto = CareerAuto()
        auto.acceptsTransfers = false
        try auto.playOne(&game)
        if position == .protector { game.career?.fans = 200_000 } else { game.career?.supporters = 200_000 }
        let rated = game.career?.seasonRatedGames ?? 0
        game.career?.seasonRatedGames = max(1, rated)
        let estimate = try #require(game.careerJerseyEstimate)
        let cash = game.careerCash
        let points = game.funds.balance
        game.closeCareerSeason()
        let sale = try #require(game.career?.lastJersey)
        #expect(sale.season == game.season)
        // 시즌 목표나 시상으로 팬이 더 늘었으면 어림값보다 조금 많다.
        #expect(sale.units >= estimate.units && sale.units == Game.careerJerseyUnits(fans: game.careerFans ?? 0))
        #expect(sale.amount == sale.units * Balance.careerJerseyRoyalty)
        #expect(game.careerCash == cash + sale.amount)
        #expect(game.funds.balance == points)
        #expect(game.news.contains { $0.text.contains("유니폼") })
        // 한 시즌에 한 번만 받는다.
        game.closeCareerSeason()
        #expect(game.careerCash == cash + sale.amount)
    }

    @Test func 무소속이거나_경기에_나서지_않았으면_인센티브가_없다() throws {
        var game = TestCareer.make(.forward, seed: 84)
        game.career?.supporters = 100_000
        game.career?.seasonRatedGames = 0
        game.closeCareerSeason()
        #expect(game.career?.lastJersey == nil)
        #expect(game.careerCash == 0)
    }

    @Test func 팬과_인센티브는_저장했다_읽어도_그대로다() throws {
        var game = TestCareer.make(.shootingGuard, seed: 85)
        game.career?.supporters = 12_345
        game.career?.incentives = 500_000
        game.career?.lastJersey = CareerJerseySale(season: 1, units: 100, amount: 500_000)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fans-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try SaveStore(fileURL: url).save(GameSave(game: game))
        let loaded = try #require(try SaveStore(fileURL: url).load()?.game)
        #expect(loaded == game)
        #expect(loaded.careerFans == 12_345)
        #expect(loaded.careerCash == 500_000)
    }
}
