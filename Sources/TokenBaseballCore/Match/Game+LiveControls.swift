import Foundation

/// 경기 중 지시: 진행 중인 내 경기에만 적용하고, 경기 전 설정(구단의 전술 성향, 선수의 플레이 스타일)은 그대로 둔다.
/// 다음 틱부터 바로 반영된다. 자동 진행(테스트, 다른 구장)은 부르지 않으므로 결과 지문에 영향이 없다.
extension Game {
    // MARK: 구단 모드 (축구): 전술 성향

    /// 지금 경기 중에 전술 성향을 바꿀 수 있는지 (축구 구단 모드, 경기가 끝나지 않았을 때).
    public var canChangeLiveTactic: Bool {
        guard !isCareer, let live = liveFootball else { return false }
        return !live.state.isFinished
    }

    /// 진행 중인 내 경기의 전술 성향.
    public var liveTactic: Tactic? {
        guard let live = liveFootball else { return nil }
        return live.userIsHome ? live.state.home.tactic : live.state.away.tactic
    }

    /// 경기 중에 전술 성향을 바꾼다. 이번 경기에만 적용된다.
    public mutating func setLiveTactic(_ tactic: Tactic) {
        guard canChangeLiveTactic, var live = liveFootball, liveTactic != tactic else { return }
        live.state.changeTactic(home: live.userIsHome, to: tactic)
        liveFootball = live
    }

    // MARK: 선수 모드 (축구·농구): 플레이 스타일

    /// 지금 경기 중에 내 플레이 스타일을 바꿀 수 있는지. 골키퍼는 플레이 스타일이 없다.
    public var canChangeLiveCareerStyle: Bool {
        guard isCareer, let me = career?.playerID else { return false }
        if let live = liveFootball {
            let side = live.userIsHome ? live.state.home : live.state.away
            guard let player = side.players.first(where: { $0.playerID == me }) else { return false }
            return !live.state.isFinished && player.natural != .goalkeeper
        }
        if let live = liveBasketball {
            let side = live.userIsHome ? live.state.home : live.state.away
            return !live.state.isFinished && side.players.contains { $0.playerID == me }
        }
        return false
    }

    /// 진행 중인 경기에서 내 선수의 플레이 스타일.
    public var liveCareerStyle: PlayStyle? {
        guard let me = career?.playerID else { return nil }
        if let live = liveFootball {
            let side = live.userIsHome ? live.state.home : live.state.away
            return side.players.first { $0.playerID == me }.map { $0.style ?? .balanced }
        }
        if let live = liveBasketball {
            let side = live.userIsHome ? live.state.home : live.state.away
            return side.players.first { $0.playerID == me }.map { $0.style ?? .balanced }
        }
        return nil
    }

    /// 경기 중에 내 플레이 스타일을 바꾼다. 이번 경기에만 적용된다 (벤치에 있으면 들어갈 때부터).
    public mutating func setLiveCareerStyle(_ style: PlayStyle) {
        guard canChangeLiveCareerStyle, let me = career?.playerID, liveCareerStyle != style else { return }
        let value: PlayStyle? = style == .balanced ? nil : style
        if var live = liveFootball {
            if live.userIsHome {
                if let index = live.state.home.players.firstIndex(where: { $0.playerID == me }) {
                    live.state.home.players[index].style = value
                }
            } else if let index = live.state.away.players.firstIndex(where: { $0.playerID == me }) {
                live.state.away.players[index].style = value
            }
            liveFootball = live
        } else if var live = liveBasketball {
            if live.userIsHome {
                if let index = live.state.home.players.firstIndex(where: { $0.playerID == me }) {
                    live.state.home.players[index].style = value
                }
            } else if let index = live.state.away.players.firstIndex(where: { $0.playerID == me }) {
                live.state.away.players[index].style = value
            }
            liveBasketball = live
        }
    }
}

extension FootballMatch {
    /// 경기 중 전술 변경. 문자 중계에 한 줄 남긴다.
    mutating func changeTactic(home isHome: Bool, to tactic: Tactic) {
        let name: String
        if isHome {
            home.tactic = tactic
            name = home.shortName
        } else {
            away.tactic = tactic
            name = away.shortName
        }
        let text = switch tactic {
        case .attacking: "\(name), 라인을 끌어올려 공격적으로 나섭니다."
        case .balanced: "\(name), 균형을 되찾습니다."
        case .defensive: "\(name), 라인을 내리고 수비적으로 지킵니다."
        }
        log.append(MatchEvent(.change, "\(clockLabel) \(text)"))
        if log.count > Self.logLimit { log.removeFirst(log.count - Self.logLimit) }
    }
}
