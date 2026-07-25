import SwiftUI

/// A positioning-only SwiftUI surface. Card rendering remains caller-owned, so hanging geometry
/// has no dependency on palette, typography, decoration, persistence, or cover provenance.
public struct HangingWallSurface<ID: Hashable & Sendable, Card: View>: View {
    public let plan: HangingWallPlan<ID>
    private let card: (HangingWallPlacement<ID>) -> Card

    public init(
        plan: HangingWallPlan<ID>,
        @ViewBuilder card: @escaping (HangingWallPlacement<ID>) -> Card
    ) {
        self.plan = plan
        self.card = card
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(plan.placements, id: \.item.id) { placement in
                card(placement)
                    // Source artwork is center-cropped by the display frame only; source data is untouched.
                    // Generated covers use 0.75 and therefore need no additional crop.
                    .aspectRatio(placement.item.displayAspectRatio, contentMode: .fill)
                    .frame(width: placement.width, height: placement.height)
                    .clipped()
                    .offset(
                        x: placement.x - plan.bounds.minX,
                        y: placement.y - plan.bounds.minY
                    )
            }
        }
        .frame(
            width: plan.bounds.width,
            height: plan.bounds.height,
            alignment: .topLeading
        )
    }
}
