import ExhibitionPosterLayout
import SwiftUI
import UIKit

enum ExhibitionShareCardCover {
    case photo(UIImage)
    case generated(GeneratedCoverDescriptor)
}

struct ExhibitionShareCardContent {
    let title: String
    let venueName: String
    let visitDate: Date?
    let cover: ExhibitionShareCardCover
}

struct ExhibitionShareCardView: View {
    static let logicalSize = CGSize(width: 540, height: 960)
    static let coverSize = CGSize(width: 444, height: 333)
    static let warmWhite = Color(
        red: 0.969,
        green: 0.953,
        blue: 0.918
    )

    let content: ExhibitionShareCardContent

    var body: some View {
        ZStack {
            Self.warmWhite

            VStack(alignment: .leading, spacing: 0) {
                Text("展覽記錄")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)

                cover
                    .frame(
                        width: Self.coverSize.width,
                        height: Self.coverSize.height
                    )
                    .clipShape(.rect(cornerRadius: 12))
                    .padding(.top, 20)

                Text(displayTitle)
                    .font(.system(size: 42, weight: .bold))
                    .lineLimit(3)
                    .minimumScaleFactor(0.72)
                    .foregroundStyle(.primary)
                    .padding(.top, 40)

                Spacer(minLength: 28)

                VStack(alignment: .leading, spacing: 18) {
                    metadataRow(
                        label: "場館",
                        value: displayVenueName
                    )
                    metadataRow(
                        label: "觀展日期",
                        value: displayVisitDate
                    )
                }
            }
            .frame(
                width: Self.logicalSize.width - 96,
                height: Self.logicalSize.height - 96,
                alignment: .topLeading
            )
        }
        .frame(
            width: Self.logicalSize.width,
            height: Self.logicalSize.height
        )
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder
    private var cover: some View {
        switch content.cover {
        case let .photo(image):
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        case let .generated(descriptor):
            ExhibitionPosterCover(
                title: descriptor.title,
                seed: descriptor.seed,
                paletteVersion: descriptor.paletteVersion,
                aspectRatio: .landscapeFourToThree,
                visibleViewportAspectRatio: 4.0 / 3.0
            )
        }
    }

    private var displayTitle: String {
        let title = RecordNormalization.displayText(content.title)
        return title.isEmpty ? "未命名展覽" : title
    }

    private var displayVenueName: String {
        let venueName = RecordNormalization.displayText(content.venueName)
        return venueName.isEmpty ? "未填場館" : venueName
    }

    private var displayVisitDate: String {
        guard let visitDate = content.visitDate else {
            return "尚未觀展"
        }
        return visitDate.formatted(
            .dateTime.year().month().day()
        )
    }

    private func metadataRow(
        label: String,
        value: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 23, weight: .medium))
                .foregroundStyle(.primary)
        }
    }
}
