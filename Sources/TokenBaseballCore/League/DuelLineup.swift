import Foundation

/// e스포츠 1:1 대전 팀의 출전 순서. 실제 세트 배정은 `Game.duelLineup`이 능력에 기세를 더해 정한다:
/// 3전 2선승은 에이스가 1세트와 에이스 결정전, 2번 선수가 2세트. 5전 3선승은 1~4번이 1~4세트, 에이스가 결정전.
public enum DuelLineupBuilder {
    /// 정규 시즌 한 경기의 세트 수 (3전 2선승. 1 : 1이면 마지막 세트가 에이스 결정전이다). 팀에 1:1 대전 선수가 이만큼은 있어야 한다.
    public static let setsPerMatch = 3

    /// 능력 순으로 세운 출전 순서. 맨 앞이 에이스다. 1:1 대전 선수가 세 명은 있어야 한다.
    public static func build(team: Team, players: [PlayerID: Player]) -> [PlayerID]? {
        let roster = team.roster.compactMap { players[$0] }.filter { $0.position.sport == .duel }
        guard roster.count >= setsPerMatch else { return nil }
        return roster.sorted { ($0.ability, -$0.id) > ($1.ability, -$1.id) }.map(\.id)
    }

    /// 팀의 힘: 능력 순 상위 세 명을 0.3 / 0.35 / 0.35로 친다 (에이스가 가장 가볍다).
    /// 실제 세트 배정(에이스가 두 번까지 나간다)과는 다르다. 맞추는 일은 docs/10-esports.md "아직 없는 것"에 있다.
    public static func strength(team: Team, players: [PlayerID: Player]) -> Double {
        guard let order = build(team: team, players: players) else { return 0 }
        let top = order.prefix(setsPerMatch).compactMap { players[$0]?.ability }
        let weights = [0.3, 0.35, 0.35]
        return zip(top, weights).reduce(0) { $0 + $1.0 * $1.1 }
    }
}
