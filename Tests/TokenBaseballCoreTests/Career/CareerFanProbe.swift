import Foundation
import Testing
@testable import TokenBaseballCore

/// 팬 수와 유니폼 인센티브를 시즌마다 본다: `TB_PROBE=fans swift test --filter CareerFanProbe`.
@Suite struct CareerFanProbe {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["TB_PROBE"] == "fans"))
    func 시즌마다_팬과_유니폼() throws {
        var out = ""
        for position in [Position.shortstop, .starter, .forward, .shootingGuard, .protector] {
            for tokens in [0, 400_000_000] {
                var game = TestCareer.make(position, seed: 71)
                game.players[game.career!.playerID]?.potential = 90
                var auto = CareerAuto()
                auto.tokensPerMatch = tokens
                var rows: [String] = []
                var season = game.season
                var guardCount = 0
                while guardCount < 2_500, game.career?.retired == false, game.season < season + 12 || rows.count < 12 {
                    guardCount += 1
                    if rows.count >= 12 { break }
                    guard game.nextMatch() != nil || game.career?.isFreeAgent == true else { break }
                    if game.career?.isFreeAgent == true, game.career?.offers.isEmpty == true, game.phase == .regular { rows.append("무소속"); break }
                    if game.career?.isFreeAgent == true { auto.manage(&game); continue }
                    try auto.playOne(&game)
                    if game.season != season, let last = game.career?.history.last, let career = game.career {
                        season = game.season
                        let jersey = career.lastJersey.map { "유니폼 \($0.units)장 ₩\($0.amount.formatted())" } ?? "-"
                        let salary = game.myPlayer?.contract.salary ?? 0
                        rows.append("\(last.age)세 \(last.tier.rawValue)부 능력\(Int(game.myPlayer?.ability ?? 0)) 명성\(Int(career.fame)) 팬\(fansText(game.careerFans ?? 0)) \(jersey) 연봉₩\(salary.formatted())")
                    }
                }
                out += "\n\(position.label) \(tokens == 0 ? "경기만" : "훈련 전부"):\n  " + rows.joined(separator: "\n  ")
            }
        }
        if let path = ProcessInfo.processInfo.environment["TB_PROBE_OUT"] { try out.write(toFile: path, atomically: true, encoding: .utf8) }
        print("FANS\(out)")
    }
}
