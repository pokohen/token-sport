import Foundation

/// 선수 모드에서 내 선수를 만들 때 정하는 것.
public struct CareerSetup: Equatable, Sendable {
    public var name: String
    public var position: Position
    public var bats: Hand
    public var throwsHand: Hand
    /// 출신 도시. 선수 소개에만 쓴다.
    public var hometown: String
    /// 시작 포인트를 어느 능력치에 몇 개 넣었는지. 모두 합쳐 `Balance.careerStartPoints`개, 능력치 하나에 `careerStartPointsPerStat`개까지다.
    public var points: [Attributes.Key: Int]

    public init(
        name: String, position: Position, bats: Hand = .right, throwsHand: Hand = .right, hometown: String = "서울",
        points: [Attributes.Key: Int] = [:]
    ) {
        self.name = name
        self.position = position
        self.bats = bats
        self.throwsHand = throwsHand
        self.hometown = hometown
        self.points = points
    }

    /// 지금까지 넣은 시작 포인트.
    public var pointsUsed: Int { validPoints.reduce(0) { $0 + $1.1 } }
    public var pointsLeft: Int { max(0, Balance.careerStartPoints - pointsUsed) }

    /// 실제로 적용되는 시작 포인트: 내 포지션의 능력치에 넣은 것만, 능력치 하나에 정해진 개수까지,
    /// 중요한 능력치부터 세어 한도까지만.
    public var validPoints: [(Attributes.Key, Int)] {
        var left = Balance.careerStartPoints
        var result: [(Attributes.Key, Int)] = []
        for (key, _) in Attributes.weights(for: position) {
            let count = min(left, Balance.careerStartPointsPerStat, max(0, points[key] ?? 0))
            if count > 0 { result.append((key, count)) }
            left -= count
        }
        return result
    }

    /// 선수 모드에서 고를 수 있는 포지션. 마무리는 세이브 상황에만 나와서 뺐다.
    public static let batterPositions: [Position] = Position.fieldPositions + [.designated]
    public static let pitcherPositions: [Position] = [.starter, .reliever]
    /// 축구 선수 모드의 포지션.
    public static let footballPositions: [Position] = Position.football
    /// 농구 선수 모드의 포지션.
    public static let basketballPositions: [Position] = Position.basketball

    public var sport: Sport { position.sport }
}

/// 다른 구단이 본 내 입지.
public enum CareerRole: String, Codable, Sendable {
    case starter = "주전", rotation = "주전 경쟁", prospect = "유망주"
}

/// 내 선수에게 온 계약 제안.
public struct CareerOffer: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// 다른 구단의 이적 제안.
        case transfer
        /// 지금 구단의 재계약 제안.
        case renewal
        /// 무소속일 때 받는 입단 제안.
        case tryout
    }

    public var id: Int
    public var kind: Kind
    public var teamID: TeamID
    public var salary: Int
    public var years: Int
    public var role: CareerRole
    /// 이 경기 수가 지나면 사라진다.
    public var matchesLeft: Int
    /// 연봉을 올려 달라고 이미 한 번 말했는지.
    public var negotiated = false
}

/// 감독이 시즌을 시작할 때 주는 목표.
public struct CareerGoal: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case hits, homeRuns, wins, strikeouts, appearances
        // 축구
        case goals, points, cleanSheets, matches
        // 농구
        case basketPoints, rebounds, assists
        // e스포츠
        case setWins
    }

    public var kind: Kind
    public var target: Int
    /// 시즌이 끝나고 채웠는지. 시즌 중에는 nil.
    public var achieved: Bool?

    public var label: String {
        switch kind {
        case .hits: "안타 \(target)개"
        case .homeRuns: "홈런 \(target)개"
        case .wins: "\(target)승"
        case .strikeouts: "탈삼진 \(target)개"
        case .appearances: "\(target)경기 등판"
        case .goals: "\(target)골"
        case .points: "공격 포인트 \(target)개 (골 + 도움)"
        case .cleanSheets: "무실점 \(target)경기"
        case .matches: "\(target)경기 출전"
        case .basketPoints: "\(target)득점"
        case .rebounds: "리바운드 \(target)개"
        case .assists: "어시스트 \(target)개"
        case .setWins: "세트 \(target)승"
        }
    }

    public func progress(of player: Player) -> Int {
        switch kind {
        case .hits: player.batting.hits
        case .homeRuns: player.batting.homeRuns
        case .wins: player.pitching.wins
        case .strikeouts: player.pitching.strikeouts
        case .appearances: player.pitching.games
        case .goals: player.football?.goals ?? 0
        case .points: player.football?.points ?? 0
        case .cleanSheets: player.football?.cleanSheets ?? 0
        case .matches: player.football?.games ?? 0
        case .basketPoints: player.basketball?.points ?? 0
        case .rebounds: player.basketball?.rebounds ?? 0
        case .assists: player.basketball?.assists ?? 0
        case .setWins: player.duel?.setWins ?? 0
        }
    }
}

/// 커리어의 한 시즌 기록. 시즌 도중에 구단을 옮겼으면 구단마다 한 줄씩 남는다.
public struct CareerSeason: Codable, Equatable, Sendable {
    public var season: Int
    public var age: Int
    public var teamName: String
    public var tier: LeagueTier
    public var batting: BattingLine
    public var pitching: PitchingLine
    /// 축구 선수의 시즌 기록. 야구 선수는 nil.
    public var football: FootballLine? = nil
    /// 농구 선수의 시즌 기록. 다른 종목은 nil.
    public var basketball: BasketballLine? = nil
    /// e스포츠 1:1 대전 선수의 시즌 기록. 다른 종목은 nil.
    public var duel: DuelLine? = nil
    /// 평점이 매겨진 경기 수와 평점 합.
    public var ratedGames: Int
    public var ratingTotal: Double
    public var awards: [String]

    public var averageRating: Double? { ratedGames == 0 ? nil : ratingTotal / Double(ratedGames) }
}

/// 은퇴한 선수의 커리어 기록 (명예의 전당).
public struct CareerRecord: Codable, Equatable, Sendable {
    public var name: String
    public var position: Position
    public var firstSeason: Int
    public var lastSeason: Int
    public var retiredAge: Int
    public var clubs: [String]
    public var batting: BattingLine
    public var pitching: PitchingLine
    public var football: FootballLine? = nil
    public var basketball: BasketballLine? = nil
    public var duel: DuelLine? = nil
    public var ratedGames: Int
    public var ratingTotal: Double
    public var awards: [String]
    public var peakAbility: Double
    public var bestTier: LeagueTier
    public var earnings: Int
    /// 끝까지 치른 시즌 수. (예전 기록에는 없어서 시즌 번호로 어림한다.)
    public var seasonsPlayed: Int? = nil
    /// e스포츠: 은퇴할 때의 팬 수와 칭호.
    public var fans: Int? = nil
    public var duelTitle: String? = nil

    public var averageRating: Double? { ratedGames == 0 ? nil : ratingTotal / Double(ratedGames) }

    public var seasons: Int { seasonsPlayed ?? max(1, lastSeason - firstSeason + 1) }

    /// 명예의 전당에 적히는 칭호: 얼마나 높이 올라갔고 무엇을 받았는지로 정한다.
    public var honor: String {
        if let duelTitle { return duelTitle }
        return switch bestTier {
        case .pro: awards.isEmpty ? "1부 스타" : "전설"
        case .semiPro, .amateur: awards.isEmpty ? "프로 선수" : "프로 스타"
        default: awards.isEmpty ? "동네 스타" : "시민 리그의 영웅"
        }
    }
}

/// 선수 모드의 상태. 구단 모드에서는 `Game.career`가 nil이다.
public struct Career: Codable, Equatable, Sendable {
    public var playerID: PlayerID
    /// 감독 신뢰 (0~100).
    public var trust: Double
    /// 명성 (0~100).
    public var fame = 0.0
    /// 다음 경기까지 남은 훈련 횟수.
    public var sessionsLeft: Int
    /// 받은 연봉의 합.
    public var earnings = 0
    public var trainingCount = 0
    /// 지금 구단에 온 뒤 치른 경기 수.
    public var matchesAtClub = 0

    /// 직전 경기 평점과 한 줄 기록. 나오지 않았으면 nil.
    public var lastRating: Double?
    public var lastLine: String?
    /// 이번 시즌 평점 (정규시즌만).
    public var seasonRatedGames = 0
    public var seasonRatingTotal = 0.0
    /// 이번 시즌 기록을 `history`에 옮겼는지 (정규시즌이 끝나면 true, 새 시즌이 시작되면 false).
    public var seasonClosed = false

    public var history: [CareerSeason] = []
    public var clubs: [String] = []
    public var awards: [String] = []
    public var firstSeason: Int
    public var peakAbility = 0.0
    public var bestTier = LeagueTier.citizenAmateur

    public var offers: [CareerOffer] = []
    var nextOfferID = 1
    /// 이번 이적 기간에 이적을 요청했는지.
    public var transferRequested = false
    /// 경기 도중에 수락한 이적·입단 제안. 경기가 끝나면 그 구단으로 옮긴다. (예전 저장 파일에는 없다.)
    public var pendingOfferID: Int?
    /// 무소속: 입단 제안 중 하나를 골라야 경기를 할 수 있다.
    public var isFreeAgent = false
    public var retired = false
    public var goal: CareerGoal?
    /// 축구: 경기 전에 고른 플레이 스타일. nil이면 균형.
    public var style: PlayStyle?
    /// 다음 경기의 컨디션. nil이면 보통. (이 아래 값들은 예전 저장 파일에 없어서 Optional이다.)
    public var condition: CareerCondition?
    /// 연속 활약(+) 또는 연속 부진(−) 경기 수.
    public var streak: Int?
    /// 연속 기록 (타자: 안타, 투수: 무자책, 축구: 공격포인트, 골키퍼: 무실점)과 개인 최고.
    public var run: Int?
    public var bestRun: Int?
    public var rival: CareerRival?
    /// 방금 한 훈련이 크리티컬이었으면 그 내용 한 줄. 다음 훈련이나 경기 뒤에 지워진다. (예전 저장 파일에는 없다.)
    public var lastCritical: String?
    /// 지금까지 터진 크리티컬 횟수.
    public var criticalCount: Int?
    /// 이번 경기 사이에 명성 활동을 했는지. (예전 저장 파일에는 없어서 Optional이다.)
    public var activityDone: Bool?
    /// 이번 경기 사이에 컨디션 아이템을 썼는지. (예전 저장 파일에는 없다.)
    public var itemUsed: Bool?
    /// 연봉 지갑에서 쓴 돈의 합. 쓸 수 있는 돈은 `earnings`에서 이것을 뺀 값이다. (예전 저장 파일에는 없다.)
    public var salarySpent: Int?
    /// 전담 물리치료사·영양사를 쓴 시즌. 그 시즌 동안만 듣는다.
    public var physioSeason: Int?
    public var nutritionistSeason: Int?
    /// 장비 단계 (0~3).
    public var gearLevel: Int?
    /// 팀 훈련 캠프를 후원한 시즌과 그 시즌의 횟수.
    public var teamCampSeason: Int?
    public var teamCampCount: Int?
    /// 지금 입은 부상. 없으면 nil.
    public var injury: CareerInjury?
    /// 이번 경기 사이에 치료를 받았는지.
    public var treatmentUsed: Bool?
    /// 야구·축구·농구의 팬 수 (e스포츠는 `fans`). 예전 저장 파일에는 없어서 명성으로 어림해 시작한다.
    public var supporters: Int?
    /// 유니폼 판매 인센티브로 받은 돈의 합. 연봉 지갑에 더해진다.
    public var incentives: Int?
    /// 지난 정규 시즌이 끝날 때의 유니폼 판매.
    public var lastJersey: CareerJerseySale?
    /// 마지막으로 포지션을 바꾼 시즌. 포지션은 시즌에 한 번 바꿀 수 있다. (예전 저장 파일에는 없다.)
    public var positionChangedSeason: Int?
    /// 이번 시즌에 스카우트를 돌려보낸 구단. 시즌이 끝날 때까지 다시 지켜보지 않는다. (예전 저장 파일에는 없다.)
    public var declinedClubs: [TeamID]?
    /// 이적 제안을 받지 않는다 (잔류 선언). 재계약·입단 제안은 그대로 온다. (예전 저장 파일에는 없다.)
    public var refusesTransfers: Bool?
    /// 나를 지켜보는 스카우트들과, 다음 경기를 직접 보러 오는 스카우트의 구단. (예전 저장 파일에는 없다.)
    public var scouts: [CareerScout]?
    public var scoutVisit: TeamID?
    /// 타고난 재능: 처음 만들어졌을 때의 능력. (예전 저장 파일에는 없다.)
    public var startAbility: Double?
    /// 축구: 이번 경기에 선발이 아니면 교체로 들어갈 시간(분). 선발이거나 야구면 nil.
    var subMinute: Int?
    /// e스포츠: 팬 수. 명성은 여기서 계산한다 (→ `Balance.duelFame`). 다른 종목은 nil.
    public var fans: Int?
    /// e스포츠: 경기 전에 고른 플레이 스타일. nil이면 균형.
    public var duelStyle: DuelStyle?
    /// e스포츠: 개인 대회 단계별 우승 횟수 (0번이 월드 그랜드 파이널, 5번이 동네 PC방 대회).
    public var duelWins: [Int]?
    /// e스포츠: 팬이 모자라도 다음 한 번 나갈 수 있게 초대받은 대회 (`DuelTournament.rawValue`).
    public var duelInvite: Int?
    /// e스포츠: 지금까지 나간 개인 대회 (최근 60개).
    public var duelEvents: [DuelEventRecord]?

    init(playerID: PlayerID, season: Int) {
        self.playerID = playerID
        self.trust = Balance.careerStartTrust
        self.sessionsLeft = Balance.careerSessionsPerMatch
        self.firstSeason = season
    }

    public var seasonAverageRating: Double? {
        seasonRatedGames == 0 ? nil : seasonRatingTotal / Double(seasonRatedGames)
    }
}

/// 타고난 재능의 등급. 성장 한계(잠재력)를 대강만 알려 준다.
public enum CareerTalent: String, Sendable {
    case genius = "천재", elite = "특급 유망주", promising = "유망주", ordinary = "평범", lateBloomer = "노력파"

    public init(potential: Double) {
        self = potential >= 90 ? .genius : potential >= 84 ? .elite : potential >= 77 ? .promising
            : potential >= 71 ? .ordinary : .lateBloomer
    }

    public var note: String {
        switch self {
        case .genius: "1부 리그에서도 최고가 될 수 있는 재능입니다."
        case .elite: "1부 리그의 스타가 될 수 있는 재능입니다."
        case .promising: "1부 리그의 주전까지 바라볼 수 있습니다."
        case .ordinary: "1부 리그에 닿으려면 한계 돌파 훈련이 필요할 수 있습니다."
        case .lateBloomer: "타고난 한계가 낮습니다. 한계 돌파 훈련으로 넓혀 가야 합니다."
        }
    }
}

/// 능력치 하나를 올리는 훈련.
public enum CareerDrill {
    public static func name(_ key: Attributes.Key, sport: Sport) -> String {
        switch sport {
        case .football:
            switch key {
            case .shooting: return "슈팅 연습"
            case .passing: return "패스 훈련"
            case .dribbling: return "드리블 훈련"
            case .tackling: return "수비 훈련"
            case .speed: return "스프린트"
            case .physical: return "웨이트 트레이닝"
            case .keeping: return "골키핑 훈련"
            case .stamina: return "러닝"
            default: return key.label
            }
        case .basketball:
            switch key {
            case .shooting: return "미들슛 연습"
            case .three: return "3점슛 연습"
            case .passing: return "패스 훈련"
            case .dribbling: return "드리블 훈련"
            case .tackling: return "수비 훈련"
            case .rebounding: return "박스아웃 훈련"
            case .speed: return "속공 훈련"
            case .physical: return "웨이트 트레이닝"
            case .stamina: return "셔틀런"
            default: return key.label
            }
        case .duel:
            switch key {
            case .control: return "래더"
            case .macro: return "빌드 반복 연습"
            case .strategy: return "리플레이 분석"
            case .judgment: return "연습 경기"
            case .mental: return "멘탈 코칭"
            default: return key.label
            }
        case .baseball:
            break
        }
        switch key {
        case .contact: return "티 배팅"
        case .power: return "웨이트 트레이닝"
        case .eye: return "선구안 훈련"
        case .speed: return "주루 훈련"
        case .fielding: return "펑고"
        case .arm: return "롱토스"
        case .stuff: return "불펜 피칭"
        case .control: return "제구 훈련"
        case .breaking: return "변화구 연마"
        case .stamina: return "러닝"
        default: return key.label
        }
    }
}
