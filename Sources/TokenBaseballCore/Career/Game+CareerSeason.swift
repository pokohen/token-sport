import Foundation

/// 선수 모드: 시즌 목표, 시즌 기록, 승격·강등, 계약 만료, 은퇴.
extension Game {
    // MARK: 시즌 흐름

    /// 새 시즌(또는 커리어)을 시작할 때: 감독이 시즌 목표를 준다.
    mutating func careerStartSeason() {
        guard var career, !career.retired, let me = players[career.playerID] else { return }
        career.seasonClosed = false
        career.seasonRatedGames = 0
        career.seasonRatingTotal = 0
        career.sessionsLeft = Balance.careerSessionsPerMatch
        // 비시즌에 쉬면서 부상은 낫는다.
        if let injury = career.injury {
            career.injury = nil
            post("비시즌 동안 \(injury.part.label) 부상이 나았습니다.")
        }
        if me.teamID == nil {
            // 무소속 선수는 구단 로스터에 없어서 시즌 기록이 따로 비워지지 않는다.
            players[me.id]?.resetSeasonLines()
            players[me.id]?.abilityAtSeasonStart = me.ability
            players[me.id]?.isHot = false
            players[me.id]?.suspendedMatches = nil
        }
        self.career = career
        refreshCareerScoutsForSeason()
        assignCareerGoal(announce: !career.isFreeAgent)
        if let line = refreshCareerRival(seasonStart: true) { post(line) }
        ensureCup()
    }

    /// 끝까지 치른 시즌 수. 시즌 도중에 옮기면 한 시즌이 두 줄로 남고, 아직 끝나지 않은 시즌의 줄도 있으므로
    /// 시즌 번호로 세고 진행 중인 시즌은 뺀다.
    var careerSeasonsPlayed: Int {
        guard let career else { return 0 }
        var seasons = Set(career.history.map(\.season))
        if !career.seasonClosed { seasons.remove(season) }
        return seasons.count
    }

    /// 정규시즌에서 남은 몫 (시즌 시작 1, 마지막 경기 뒤 0).
    var remainingSeasonShare: Double {
        let total = max(1, roundsPerSeason)
        return clamp(Double(total - round) / Double(total), 0, 1)
    }

    /// 시즌 도중에 구단을 옮길 때: 지금까지의 시즌 기록을 옛 구단의 한 줄로 커리어에 남기고, 시즌 기록을 비운다.
    /// 새 리그의 기록 순위, 시상, 시즌 목표는 옮긴 뒤의 기록만 센다.
    mutating func splitCareerSeason() {
        guard var career, let me = players[career.playerID], let team = me.teamID else { return }
        guard career.seasonRatedGames > 0 else { return }
        career.history.append(CareerSeason(
            season: season, age: me.age, teamName: teams[team].name, tier: teams[team].tier,
            batting: me.batting, pitching: me.pitching, football: me.football, basketball: me.basketball,
            duel: me.duel, ratedGames: career.seasonRatedGames, ratingTotal: career.seasonRatingTotal, awards: []))
        career.seasonRatedGames = 0
        career.seasonRatingTotal = 0
        self.career = career
        players[me.id]?.resetSeasonLines()
    }

    /// 이번 시즌 목표를 정한다: 지금 소속 구단의 리그와 내 능력에 맞춘다.
    /// `remaining`: 시즌 도중에 받으면 남은 경기 몫만큼 목표를 줄인다.
    mutating func assignCareerGoal(announce: Bool, remaining: Double = 1) {
        guard var career, !career.retired, let me = players[career.playerID] else { return }
        let tier = teams[userTeamID].tier
        // 내 능력이 리그 평균보다 얼마나 높은지에 따라 목표가 달라진다.
        let edge = Int(me.ability - mid(Balance.strengthRange(tier)))
        switch me.position {
        case .starter:
            career.goal = CareerGoal(kind: .wins, target: tier.isCitizen ? 3 : 2)
        case .reliever, .closer:
            career.goal = CareerGoal(kind: .appearances, target: 18)
        case .forward:
            career.goal = CareerGoal(kind: .goals, target: 6 + clamp(edge / 3, -3, 6))
        case .midfielder:
            career.goal = CareerGoal(kind: .points, target: 6 + clamp(edge / 3, -3, 6))
        case .defender:
            career.goal = CareerGoal(kind: .matches, target: 24)
        case .goalkeeper:
            career.goal = CareerGoal(kind: .matches, target: 10)
        case .pointGuard:
            career.goal = CareerGoal(kind: .assists, target: 70 + clamp(edge * 3, -30, 60))
        case .shootingGuard, .smallForward:
            career.goal = CareerGoal(kind: .basketPoints, target: 130 + clamp(edge * 6, -50, 200))
        case .powerForward, .center5:
            career.goal = CareerGoal(kind: .rebounds, target: 130 + clamp(edge * 4, -40, 120))
        case .human, .alien, .protector:
            // 출전 순서 두 번째 안이면 매 경기 나오고, 아니면 네 경기에 한 번 나온다.
            let rank = roster(of: userTeamID).filter { $0.position.sport == .duel && $0.ability > me.ability }.count
            career.goal = CareerGoal(kind: .setWins, target: rank < 2 ? 16 + clamp(edge / 2, -6, 10) : 4)
        default:
            career.goal = CareerGoal(kind: .hits, target: 26 + clamp(edge, -6, 10))
        }
        if remaining < 1, var goal = career.goal {
            goal.target = max(1, Int((Double(goal.target) * remaining).rounded()))
            career.goal = goal
        }
        self.career = career
        if announce, let goal = career.goal { post("시즌 목표: \(goal.label).") }
    }

    /// 정규시즌이 끝날 때: 시즌 기록을 커리어에 옮기고 목표를 채웠는지 본다.
    mutating func closeCareerSeason() {
        guard var career, !career.retired, !career.seasonClosed, let me = players[career.playerID] else { return }
        let won = awards.filter { $0.season == season && $0.isMine }
        career.history.append(CareerSeason(
            season: season, age: me.age, teamName: teams[userTeamID].name, tier: teams[userTeamID].tier,
            batting: me.batting, pitching: me.pitching, football: me.football, basketball: me.basketball,
            duel: me.duel, ratedGames: career.seasonRatedGames, ratingTotal: career.seasonRatingTotal,
            awards: won.map(\.title)))
        career.seasonClosed = true
        for award in won {
            career.awards.append("\(season)시즌 \(award.tier.displayName(for: sport)) \(award.title)")
            if career.fans != nil {
                // e스포츠는 명성을 팬 수에서 계산하므로 상은 팬으로 준다 (아래에서 한 번에).
                post("\(award.tier.displayName(for: sport)) \(award.title) 수상! (\(award.detail))")
            } else {
                career.fame = min(100, career.fame + Balance.careerFameAward)
                post("\(award.tier.displayName(for: sport)) \(award.title) 수상! (\(award.detail)) 명성 +\(Int(Balance.careerFameAward)).")
            }
        }
        if !won.isEmpty, career.fans == nil {
            let gain = addCareerSupporters(&career, share: Balance.duelFanAwardShare, minimum: 20)
            post("수상으로 팬 +\(fansText(gain)).")
        }
        if !won.isEmpty, let fans = career.fans {
            // 받은 상을 모두 합쳐 지금 팬의 10%를 한 번 준다. 팬이 많을수록 덜 는다.
            let gain = max(20, Int((Double(fans) * Balance.duelFanAwardShare * Balance.duelFanRoom(fans)).rounded()))
            career.fans = fans + gain
            post("수상으로 팬 +\(fansText(gain)).")
        }
        if var goal = career.goal {
            let done = goal.progress(of: me) >= goal.target
            goal.achieved = done
            career.goal = goal
            if done, let fans = career.fans {
                // e스포츠: 감독 신뢰 대신 팬이 는다.
                let gain = max(20, fans / 10)
                career.fans = fans + gain
                post("시즌 목표(\(goal.label))를 채웠습니다. 팬 +\(fansText(gain)).")
            } else if career.fans != nil {
                post("시즌 목표(\(goal.label))를 채우지 못했습니다.")
            } else if done {
                career.trust = min(100, career.trust + 10)
                career.fame = min(100, career.fame + 3)
                let gain = addCareerSupporters(&career, share: 0.05, minimum: 10)
                post("시즌 목표(\(goal.label))를 채웠습니다. 감독 신뢰 +10, 명성 +3, 팬 +\(fansText(gain)).")
            } else {
                career.trust = max(0, career.trust - 5)
                post("시즌 목표(\(goal.label))를 채우지 못했습니다. 감독 신뢰 −5.")
            }
        }
        payCareerJerseyIncentive(&career)
        self.career = career
        syncDuelFame()
    }

    /// 내 구단이 승격하거나 강등됐다. 계약은 이어진다.
    mutating func careerClubMoved(from: LeagueTier, to: LeagueTier) {
        guard let career, !career.retired else { return }
        if to < from {
            if var me = players[career.playerID] {
                me.contract.salary = Int(Double(me.contract.salary) * 1.1)
                players[me.id] = me
            }
            if to < career.bestTier { self.career?.bestTier = to }
            post("\(teams[userTeamID].name) 승격! 다음 시즌은 \(to.leagueName(for: sport))에서 뜁니다.")
        } else {
            post("\(teams[userTeamID].name) 강등. 다음 시즌은 \(to.leagueName(for: sport))에서 뜁니다.")
        }
    }

    /// 오프시즌이 시작될 때 (나이를 먹고 계약 기간이 줄어든 뒤).
    mutating func careerStartOffseason() {
        guard var career, !career.retired, let me = players[career.playerID] else { return }
        career.transferRequested = false
        career.fame *= 1 - Balance.fameSeasonDecay
        if let fans = career.fans { career.fans = Int(Double(fans) * (1 - Balance.duelFanSeasonDecay)) }
        if let supporters = career.supporters { career.supporters = Int(Double(supporters) * (1 - Balance.duelFanSeasonDecay)) }
        self.career = career
        syncDuelFame()

        if me.age >= Balance.careerForcedRetirementAge(me.position) {
            finishCareer()
            return
        }
        guard me.contract.seasonsLeft <= 0, let team = me.teamID else { return }
        if me.position.sport == .duel ? careerDuelWanted(me, on: team) : career.trust >= Balance.careerRenewalTrust {
            let offer = CareerOffer(
                id: newCareerOfferID(), kind: .renewal, teamID: team,
                salary: Int(Double(me.contract.salary) * 1.05 / 1_000) * 1_000,
                years: me.age <= 30 ? rng.int(1...3) : 1, role: careerRole(on: team), matchesLeft: 99)
            self.career?.offers.append(offer)
            post("계약이 끝났습니다. \(teams[team].name)이(가) 재계약을 제안했습니다. 오프시즌이 끝나기 전에 답하세요.")
        } else {
            post("계약이 끝났습니다. \(teams[team].name)은(는) 재계약을 제안하지 않았습니다. 오프시즌 동안 다른 구단의 제안을 기다립니다.")
        }
    }

    /// 오프시즌이 끝날 때: 이적 기간이 닫히고, 계약이 없으면 무소속이 된다.
    mutating func careerEndOffseason() {
        guard let career, !career.retired, let me = players[career.playerID] else { return }
        self.career?.offers = []
        self.career?.transferRequested = false
        guard me.contract.seasonsLeft <= 0 else { return }
        if let old = me.teamID {
            clearCareerLineup(old)
            teams[old].roster.removeAll { $0 == me.id }
            players[me.id]?.teamID = nil
        }
        self.career?.isFreeAgent = true
        clearCareerScouts()
        let tryouts = makeCareerTryoutOffers()
        self.career?.offers = tryouts
        post("계약이 끝나 무소속이 되었습니다. 입단 제안 중 하나를 골라야 경기에 나설 수 있습니다.")
    }

    // MARK: 은퇴

    /// 지금 은퇴할 수 없는 이유. 할 수 있으면 nil.
    /// 한 시즌을 끝까지 치른 뒤부터, 오프시즌에 할 수 있다 (나이는 상관없다).
    public var careerRetireBlockedReason: String? {
        guard let career, !career.retired, players[career.playerID] != nil else { return String(localized: "선수가 없습니다.") }
        if isMatchLive { return String(localized: "경기가 끝난 뒤에 은퇴할 수 있습니다.") }
        if careerSeasonsPlayed < Balance.careerRetireMinSeasons {
            return String(localized: "한 시즌을 끝까지 치른 뒤부터 은퇴할 수 있습니다.")
        }
        if phase != .offseason { return String(localized: "은퇴는 시즌이 끝난 오프시즌에 할 수 있습니다.") }
        return nil
    }

    public var canRetireCareer: Bool { careerRetireBlockedReason == nil }

    /// 스스로 은퇴한다.
    public mutating func retireCareer() throws {
        if let reason = careerRetireBlockedReason { throw GameError(reason) }
        finishCareer()
    }

    /// 은퇴: 커리어 기록을 명예의 전당에 남기고 선수를 세계에서 내린다.
    mutating func finishCareer() {
        guard var career, !career.retired, let me = players[career.playerID] else { return }
        var batting = BattingLine()
        var pitching = PitchingLine()
        var ratedGames = 0
        var ratingTotal = 0.0
        var football = FootballLine()
        var basketball = BasketballLine()
        var duel = DuelLine()
        for season in career.history {
            football += season.football ?? FootballLine()
            basketball += season.basketball ?? BasketballLine()
            duel += season.duel ?? DuelLine()
            batting += season.batting
            pitching += season.pitching
            ratedGames += season.ratedGames
            ratingTotal += season.ratingTotal
        }
        let record = CareerRecord(
            name: me.name, position: me.position, firstSeason: career.firstSeason, lastSeason: season,
            retiredAge: me.age, clubs: career.clubs, batting: batting, pitching: pitching,
            football: me.position.sport == .football ? football : nil,
            basketball: me.position.sport == .basketball ? basketball : nil,
            duel: me.position.sport == .duel ? duel : nil,
            ratedGames: ratedGames, ratingTotal: ratingTotal, awards: career.awards,
            peakAbility: career.peakAbility, bestTier: career.bestTier, earnings: career.earnings,
            seasonsPlayed: careerSeasonsPlayed, fans: career.fans, duelTitle: duelTitle)
        careerHall = (careerHall ?? []) + [record]
        if let team = me.teamID { clearCareerLineup(team) }
        removePlayer(me.id)
        career.retired = true
        career.isFreeAgent = false
        career.offers = []
        career.scouts = nil
        career.scoutVisit = nil
        self.career = career
        post("\(me.name) 은퇴. \(careerSeasonsPlayed)시즌의 커리어가 명예의 전당에 남습니다.")
    }

    /// 은퇴 뒤 같은 세계에서 새 선수로 다시 시작한다.
    public mutating func startNewCareer(setup: CareerSetup, now: Date) throws {
        guard career?.retired == true else { throw GameError(String(localized: "지금은 새 선수를 만들 수 없습니다.")) }
        let name = setup.name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { throw GameError(String(localized: "선수 이름을 입력해 주세요.")) }
        guard setup.sport == sport else {
            let message = switch sport {
            case .baseball: String(localized: "이 세계에서는 야구 선수만 만들 수 있습니다.")
            case .football: String(localized: "이 세계에서는 축구 선수만 만들 수 있습니다.")
            case .basketball: String(localized: "이 세계에서는 농구 선수만 만들 수 있습니다.")
            case .duel: String(localized: "이 세계에서는 e스포츠 선수만 만들 수 있습니다.")
            }
            throw GameError(message)
        }
        let ranked = rankedStandings(.citizenAmateur)
        let club = ranked[ranked.count / 2].teamID
        var cleaned = setup
        cleaned.name = name
        createCareerPlayer(cleaned, team: club)
        // 오프시즌에 만든 선수의 첫 시즌은 다음 시즌이다.
        if phase == .offseason { career?.firstSeason = season + 1 }
        // 예전 선수가 사 둔 경기의 실전 경험이 새 선수에게 넘어가지 않게 한다.
        extraMatchPending = nil
        funds = FundsLedger(startedAt: now)
        lastResult = nil
        charges = max(charges, 1)
        chargeAnchor = now
        careerStartSeason()
        post("\(name), \(teams[club].name)에 입단! \(LeagueTier.citizenAmateur.leagueName(for: sport))에서 새 커리어를 시작합니다.")
        postCareerTalent()
    }

    /// 화면 확인용: 이적 제안을 하나 만든다.
    public mutating func generateDemoCareerOffer() {
        guard let career, let me = players[career.playerID], let myTeam = me.teamID,
              let team = teams.first(where: { $0.tier == teams[myTeam].tier.upper ?? .pro && $0.id != myTeam })
        else { return }
        let offer = CareerOffer(
            id: newCareerOfferID(), kind: .transfer, teamID: team.id,
            salary: Balance.marketSalary(ability: me.ability) * 2, years: 2, role: careerRole(on: team.id),
            matchesLeft: 1)
        self.career?.offers.append(offer)
    }
}
