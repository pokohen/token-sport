import SwiftUI
import TokenBaseballCore

/// 훈련 탭: 연봉 지갑. 받은 연봉으로 전담 스태프를 쓰고 장비를 산다. 훈련 포인트(토큰)와는 따로 셈한다.
struct CareerWalletCard: View {
    @EnvironmentObject var model: AppModel
    let game: Game

    var body: some View {
        Card(String(localized: "연봉 쓰기"),
             trailing: String(localized: "지갑 \(DisplayFormat.money(game.careerCash))"),
             info: String(localized: "리그 경기마다 받는 연봉과, 시즌이 끝날 때 팬 수만큼 팔린 유니폼의 인센티브가 지갑에 쌓입니다. 토큰으로 버는 훈련 포인트와는 따로 셈해서, 연봉으로는 훈련할 수 없고 훈련 포인트로는 아래 것들을 살 수 없습니다. 값은 내 연봉의 한 경기 몫에 맞춰 정해져서, 연봉이 오르면 함께 오릅니다. 물리치료사와 영양사는 그 시즌 동안만 함께하고, 장비는 한 번 사면 계속 씁니다. 팀 훈련 캠프를 후원하면 나를 뺀 동료 모두의 세부 능력치가 1.5씩 올라 팀 전력이 오릅니다. 시즌에 두 번까지이고, 두 번째는 1.5배 비쌉니다.")) {
            ForEach(CareerPurchase.allCases, id: \.self) { purchase in
                row(purchase)
            }
        }
    }

    private func row(_ purchase: CareerPurchase) -> some View {
        let blocked = game.careerPurchaseBlockedReason(purchase)
        let owned = game.careerHasStaff(purchase)
            || (purchase == .gear && game.careerGearLevel >= Balance.careerGearCost.count)
            || (purchase == .teamCamp && game.careerTeamCampsThisSeason >= Balance.careerTeamCampPerSeason)
        return HStack(spacing: 8) {
            Image(systemName: purchase.systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(purchase.label(game)).font(.callout.weight(.medium))
                Text(purchase.detail(game)).note()
            }
            Spacer()
            if owned {
                Text(purchase == .gear ? String(localized: "최고 단계")
                     : purchase == .teamCamp ? String(localized: "이번 시즌 다 씀") : String(localized: "이번 시즌 함께함"))
                    .font(.caption).foregroundStyle(Theme.win)
            } else {
                Button {
                    model.perform { try $0.buyCareerPurchase(purchase) }
                } label: {
                    Text(DisplayFormat.money(game.careerPurchaseCost(purchase)))
                        .monospacedDigit().lineLimit(1)
                        .frame(minWidth: 72)
                }
                .disabled(blocked != nil)
                .help(blocked ?? purchase.localizedDetail)
            }
        }
    }
}

/// 훈련 탭: 다쳤을 때만 보인다. 연봉으로 치료를 받아 빨리 돌아온다.
struct CareerInjuryCard: View {
    @EnvironmentObject var model: AppModel
    let game: Game
    let injury: CareerInjury

    var body: some View {
        Card(String(localized: "부상 치료"),
             trailing: String(localized: "\(injury.matchesLeft)경기 결장"),
             info: String(localized: "경기에 나설 때마다 조금씩 다칠 위험이 있습니다. 컨디션이 나쁘거나 나이가 많으면 더 잘 다치고, 전담 물리치료사가 있으면 절반으로 줄어듭니다. 다친 동안에는 경기에 나서지 못하지만 훈련은 할 수 있습니다. 치료는 연봉으로 받고, 경기 사이에 한 번 받을 수 있습니다. 비시즌이 지나면 부상은 모두 낫습니다.")) {
            Text(String(localized: "\(injury.part.label) 부상 (\(injury.severityLabel)). 앞으로 \(injury.matchesLeft)경기를 쉬어야 합니다."))
                .font(.callout)
                .foregroundStyle(Theme.loss)
            ForEach(CareerTreatment.allCases, id: \.self) { treatment in
                row(treatment)
            }
            if let reason = sharedBlockedReason { Text(reason).note() }
        }
    }

    private func row(_ treatment: CareerTreatment) -> some View {
        let blocked = game.careerTreatmentBlockedReason(treatment)
        return HStack(spacing: 8) {
            Image(systemName: treatment.systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(treatment.localizedLabel).font(.callout.weight(.medium))
                Text(treatment.localizedDetail).note()
            }
            Spacer()
            Button {
                model.perform { try $0.treatCareerInjury(treatment) }
            } label: {
                Text(DisplayFormat.money(game.careerTreatmentCost(treatment)))
                    .monospacedDigit().lineLimit(1)
                    .frame(minWidth: 72)
            }
            .disabled(blocked != nil)
            .help(blocked ?? treatment.localizedDetail)
        }
    }

    /// 모든 치료가 같은 이유로 막혀 있으면(이미 받았다, 경기 중) 한 번만 보여 준다.
    private var sharedBlockedReason: String? {
        let reasons = CareerTreatment.allCases.map { game.careerTreatmentBlockedReason($0) }
        guard let first = reasons.first ?? nil, reasons.allSatisfy({ $0 == first }) else { return nil }
        return first
    }
}

extension CareerPurchase {
    /// 장비는 지금 단계를 붙여 보여 준다.
    func label(_ game: Game) -> String {
        switch self {
        case .physio: String(localized: "전담 물리치료사")
        case .nutritionist: String(localized: "전담 영양사")
        case .gear:
            game.careerGearLevel == 0
                ? String(localized: "장비 맞추기")
                : String(localized: "장비 \(game.careerGearLevel)단계 → \(min(Balance.careerGearCost.count, game.careerGearLevel + 1))단계")
        case .teamCamp: String(localized: "팀 훈련 캠프 후원")
        }
    }

    /// 팀 훈련 캠프는 지금 팀 전력과 이번 시즌 횟수를 붙인다.
    func detail(_ game: Game) -> String {
        guard self == .teamCamp else { return localizedDetail }
        let used = game.careerTeamCampsThisSeason
        if let team = game.careerTeamStrength {
            return String(localized: "동료 모두 능력치 +1.5 · 팀 전력 \(Int(team.mine)) · 이번 시즌 \(used)/\(Balance.careerTeamCampPerSeason)")
        }
        return localizedDetail
    }

    var localizedDetail: String {
        switch self {
        case .physio: String(localized: "이번 시즌 부상 확률 절반")
        case .nutritionist: String(localized: "이번 시즌 컨디션 최악이 나오지 않고 나쁨이 절반")
        case .gear: String(localized: "단계마다 경기에서 능력 +1% (3단계까지, 계속 씀)")
        case .teamCamp: String(localized: "동료 모두 능력치 +1.5 (시즌에 두 번까지)")
        }
    }

    var systemImage: String {
        switch self {
        case .physio: "cross.case"
        case .nutritionist: "fork.knife"
        case .gear: "shippingbox"
        case .teamCamp: "person.3"
        }
    }
}

extension CareerTreatment {
    var localizedLabel: String {
        switch self {
        case .therapy: String(localized: "물리치료")
        case .rehab: String(localized: "재활 프로그램")
        case .intensive: String(localized: "집중 치료")
        }
    }

    var localizedDetail: String {
        switch self {
        case .therapy: String(localized: "쉬어야 할 경기 1경기 줄이기")
        case .rehab: String(localized: "쉬어야 할 경기 3경기 줄이기")
        case .intensive: String(localized: "바로 낫기")
        }
    }

    var systemImage: String {
        switch self {
        case .therapy: "bandage"
        case .rehab: "figure.walk"
        case .intensive: "cross.vial"
        }
    }
}
