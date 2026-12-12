import SwiftUI
import TokenBaseballCore

/// 경기 중 지시. 축구 구단 모드는 전술 성향, 축구·농구 선수 모드는 내 플레이 스타일을 바꾼다.
/// 이번 경기에만 적용되고, 경기 전 설정은 그대로다.
struct LiveOrderCard: View {
    @EnvironmentObject var model: AppModel
    let game: Game

    var body: some View {
        if game.canChangeLiveTactic, let tactic = game.liveTactic {
            Card(String(localized: "경기 중 지시"), trailing: tactic.localizedName,
                 info: String(localized: "이번 경기에만 적용됩니다. 경기 전 전술 성향은 그대로입니다.")) {
                Picker("전술 성향", selection: Binding(
                    get: { tactic },
                    set: { value in model.perform { $0.setLiveTactic(value) } })) {
                    ForEach(Tactic.allCases, id: \.self) { Text($0.localizedName).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text("앞서면 수비적으로 지키고, 끌려가면 공격적으로 나서 보세요.").note()
            }
            .font(.callout)
        } else if game.canChangeLiveCareerStyle, let style = game.liveCareerStyle {
            Card(String(localized: "경기 중 플레이 스타일"), trailing: style.localizedName,
                 info: String(localized: "이번 경기에만 적용됩니다. 경기 전 플레이 스타일은 그대로입니다.")) {
                Picker("플레이 스타일", selection: Binding(
                    get: { style },
                    set: { value in model.perform { $0.setLiveCareerStyle(value) } })) {
                    ForEach(PlayStyle.allCases, id: \.self) { Text($0.localizedName).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text(game.sport == .basketball ? style.localizedBasketballSummary : style.localizedSummary).note()
            }
            .font(.callout)
        }
    }
}
