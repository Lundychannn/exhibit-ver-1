import ExhibitionPosterLayout
import SwiftUI

struct PosterEngineSmokeView: View {
    var body: some View {
        ExhibitionPosterCover(
            title: "展覽記錄",
            seed: 1,
            aspectRatio: .landscapeFourToThree
        )
        .frame(width: 320, height: 240)
    }
}

struct HangingWallEngineSmokeView: View {
    private let plan: HangingWallPlan<Int>

    init() {
        plan = HangingWallEngine().layout(
            items: [
                HangingWallItem.generated(id: 1),
                HangingWallItem.generated(id: 2),
                HangingWallItem.generated(id: 3),
            ],
            wallSeed: 1,
            containerWidth: 320
        )
    }

    var body: some View {
        HangingWallSurface(plan: plan) { placement in
            ExhibitionPosterCover(
                title: "展覽 \(placement.item.id)",
                seed: placement.item.id,
                aspectRatio: .landscapeFourToThree,
                visibleViewportAspectRatio: placement.width / placement.height
            )
        }
    }
}
