import Foundation
import Testing
@testable import TokenBaseballCore

/// 훈련 탭의 아이템 상점: 포인트로 다음 경기 컨디션을 올린다.
@Suite struct CareerShopTests {
    let start = Date(timeIntervalSince1970: 0)

    func make(_ position: Position = .shortstop, seed: UInt64 = 92) -> Game {
        var game = Game.newCareer(setup: CareerSetup(name: "상점 선수", position: position), now: start, seed: seed)
        game.funds.earn(100_000_000, .tokens)
        return game
    }

    func performance(_ rating: Double) -> Game.CareerPerformance {
        Game.CareerPerformance(rating: rating, line: "테스트", scored: true)
    }

    @Test func 아이템은_포인트를_쓰고_컨디션을_정한_만큼_올린다() throws {
        var game = make()
        game.career?.condition = .worst
        #expect(game.careerConditionAfter(.drink) == .poor)
        #expect(game.careerConditionAfter(.massage) == .normal)
        #expect(game.careerConditionAfter(.conditioning) == .best)
        let before = game.funds.balance
        try game.useCareerItem(.massage)
        #expect(game.careerCondition == .normal)
        #expect(game.funds.balance == before - game.careerItemCost(.massage))
        #expect(game.funds.seasonExpense[FundsLedger.Category.item.rawValue] == game.careerItemCost(.massage))
    }

    @Test func 최상을_넘지_않고_이미_최상이면_쓸_수_없다() throws {
        var game = make()
        game.career?.condition = .good
        #expect(game.careerConditionAfter(.massage) == .best)
        try game.useCareerItem(.massage)
        #expect(game.careerCondition == .best)
        game.career?.itemUsed = nil
        #expect(game.careerItemBlockedReason(.drink) != nil)
    }

    @Test func 경기_사이에_하나만_쓰고_경기를_치르면_다시_쓸_수_있다() throws {
        var game = make()
        game.career?.condition = .worst
        try game.useCareerItem(.drink)
        #expect(throws: GameError.self) { try game.useCareerItem(.drink) }
        try game.startMatch(now: start)
        game.runMatchToEnd()
        game.career?.condition = .normal
        #expect(game.careerItemBlockedReason(.drink) == nil)
    }

    @Test func 포인트가_모자라면_쓸_수_없다() {
        var game = make()
        game.funds.spend(game.funds.balance - 10, .training)
        #expect(throws: GameError.self) { try game.useCareerItem(.drink) }
    }

    @Test func 윗_리그일수록_비싸다() {
        let game = make()
        #expect(game.careerItemCost(.drink) == game.price(Int((Double(CareerItem.drink.cost) * game.careerTrainingCostFactor).rounded())))
        #expect(game.careerItemCost(.drink) < game.careerItemCost(.massage))
        #expect(game.careerItemCost(.massage) < game.careerItemCost(.conditioning))
    }

    @Test func 나서지_않은_날에는_올린_컨디션이_다음_경기까지_이어진다() throws {
        var game = make()
        game.career?.condition = .normal
        try game.useCareerItem(.conditioning)
        _ = game.settleCareer(kind: .regular, performance: nil)
        #expect(game.careerCondition == .best)
        #expect(game.careerItemBlockedReason(.drink) != nil) // 이미 최상
        // 뛴 경기 뒤에는 다시 뽑는다: 아이템을 쓰지 않았으면 이어지지 않는다.
        _ = game.settleCareer(kind: .regular, performance: performance(6.5))
        #expect(game.career?.itemUsed == nil)
    }
}
