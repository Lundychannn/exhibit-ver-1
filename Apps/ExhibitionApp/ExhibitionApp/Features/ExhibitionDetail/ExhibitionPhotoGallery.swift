import SwiftUI

private struct WaterfallAspectRatioKey: LayoutValueKey {
    static let defaultValue: CGFloat = 1
}

private struct WaterfallLayout: Layout {
    var columns = 2
    var spacing: CGFloat = 6

    struct Placement {
        let origin: CGPoint
        let size: CGSize
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let width = proposal.width ?? 0
        let layout = placements(width: width, subviews: subviews)
        return CGSize(width: width, height: layout.height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let layout = placements(width: bounds.width, subviews: subviews)
        for (index, placement) in layout.items.enumerated() {
            subviews[index].place(
                at: CGPoint(
                    x: bounds.minX + placement.origin.x,
                    y: bounds.minY + placement.origin.y
                ),
                anchor: .topLeading,
                proposal: ProposedViewSize(placement.size)
            )
        }
    }

    private func placements(
        width: CGFloat,
        subviews: Subviews
    ) -> (items: [Placement], height: CGFloat) {
        guard columns > 0, width > 0 else { return ([], 0) }
        let columnWidth = max(
            1,
            (width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        )
        var columnHeights = Array(repeating: CGFloat.zero, count: columns)
        var result: [Placement] = []
        result.reserveCapacity(subviews.count)

        for subview in subviews {
            let column = columnHeights.enumerated().min {
                if $0.element == $1.element {
                    return $0.offset < $1.offset
                }
                return $0.element < $1.element
            }?.offset ?? 0
            let ratio = max(
                0.55,
                min(1.8, subview[WaterfallAspectRatioKey.self])
            )
            let height = columnWidth / ratio
            result.append(
                Placement(
                    origin: CGPoint(
                        x: CGFloat(column) * (columnWidth + spacing),
                        y: columnHeights[column]
                    ),
                    size: CGSize(width: columnWidth, height: height)
                )
            )
            columnHeights[column] += height + spacing
        }

        return (result, max(0, (columnHeights.max() ?? 0) - spacing))
    }
}

struct ExhibitionPhotoGallery: View {
    let references: [PhotoReferenceRecord]
    let selectedCoverIdentifier: String?
    let photoLibrary: any PhotoLibraryServing
    let onOpen: (PhotoReferenceRecord) -> Void
    let onSetCover: (PhotoReferenceRecord) -> Void
    let onClearCover: () -> Void
    let onRemove: (PhotoReferenceRecord) -> Void

    @State private var metadataByIdentifier: [String: PhotoAssetMetadata] = [:]

    var body: some View {
        WaterfallLayout(columns: 2, spacing: 6) {
            ForEach(references) { reference in
                PhotoGalleryCell(
                    reference: reference,
                    isSpecifiedCover: selectedCoverIdentifier
                        == reference.localIdentifier,
                    photoLibrary: photoLibrary,
                    onOpen: { onOpen(reference) },
                    onSetCover: { onSetCover(reference) },
                    onClearCover: onClearCover,
                    onRemove: { onRemove(reference) }
                )
                .layoutValue(
                    key: WaterfallAspectRatioKey.self,
                    value: aspectRatio(for: reference)
                )
            }
        }
        .task(id: references.map(\.localIdentifier)) {
            let metadata = await photoLibrary.metadata(
                for: references.map(\.localIdentifier)
            )
            guard !Task.isCancelled else { return }
            metadataByIdentifier = Dictionary(
                uniqueKeysWithValues: metadata.map {
                    ($0.localIdentifier, $0)
                }
            )
        }
    }

    private func aspectRatio(
        for reference: PhotoReferenceRecord
    ) -> CGFloat {
        CGFloat(
            metadataByIdentifier[reference.localIdentifier]?
                .displayAspectRatio
                ?? 1
        )
    }
}

private struct PhotoGalleryCell: View {
    let reference: PhotoReferenceRecord
    let isSpecifiedCover: Bool
    let photoLibrary: any PhotoLibraryServing
    let onOpen: () -> Void
    let onSetCover: () -> Void
    let onClearCover: () -> Void
    let onRemove: () -> Void

    var body: some View {
        GeometryReader { proxy in
            Button(action: onOpen) {
                AssetThumbnailView(
                    reference: reference,
                    photoLibrary: photoLibrary,
                    size: proxy.size
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("查看照片 \(reference.sortOrder + 1)")
            .accessibilityIdentifier(
                "detail-photo-\(reference.localIdentifier)"
            )
            .overlay(alignment: .topTrailing) {
                Menu {
                    if isSpecifiedCover {
                        Button("清除指定封面", action: onClearCover)
                    } else {
                        Button("設為封面", action: onSetCover)
                    }
                    Button("移除照片引用", role: .destructive, action: onRemove)
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.55))
                        .padding(6)
                }
                .accessibilityIdentifier(
                    "photo-menu-\(reference.localIdentifier)"
                )
            }
            .overlay(alignment: .bottomLeading) {
                if isSpecifiedCover {
                    Label("封面", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold())
                        .padding(6)
                        .foregroundStyle(.white)
                        .background(.black.opacity(0.55))
                }
            }
            .clipShape(.rect(cornerRadius: 8))
        }
    }
}
