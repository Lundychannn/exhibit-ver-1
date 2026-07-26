import Foundation
import SwiftData
import SwiftUI
import UIKit

enum ExhibitionShareCardCoverOutcome: Equatable {
    case photo(localIdentifier: String, role: CoverPhotoRole)
    case generated
}

struct ExhibitionShareCardRenderOutput {
    let image: UIImage
    let coverOutcome: ExhibitionShareCardCoverOutcome
    let pixelWidth: Int
    let pixelHeight: Int
}

enum ExhibitionShareCardRenderingError: LocalizedError, Equatable {
    case imageRendererFailed
    case invalidPixelSize(width: Int, height: Int)
    case pngEncodingFailed

    var errorDescription: String? {
        switch self {
        case .imageRendererFailed:
            "無法渲染分享卡。"
        case let .invalidPixelSize(width, height):
            "分享卡尺寸錯誤：\(width) × \(height) 像素。"
        case .pngEncodingFailed:
            "無法建立分享卡圖片檔案。"
        }
    }
}

@MainActor
protocol ExhibitionShareCardSnapshotRendering {
    func render(
        _ content: ExhibitionShareCardContent
    ) throws -> UIImage
}

@MainActor
struct ExhibitionShareCardImageRenderer:
    ExhibitionShareCardSnapshotRendering
{
    static let outputPixelWidth = 1_080
    static let outputPixelHeight = 1_920
    static let renderScale: CGFloat = 2

    func render(
        _ content: ExhibitionShareCardContent
    ) throws -> UIImage {
        let logicalSize = ExhibitionShareCardView.logicalSize
        let renderer = ImageRenderer(
            content: ExhibitionShareCardView(content: content)
        )
        renderer.proposedSize = ProposedViewSize(
            width: logicalSize.width,
            height: logicalSize.height
        )
        renderer.scale = Self.renderScale
        renderer.isOpaque = true

        guard let image = renderer.uiImage else {
            throw ExhibitionShareCardRenderingError.imageRendererFailed
        }
        try Self.validatePixelSize(of: image)
        return image
    }

    static func validatePixelSize(of image: UIImage) throws {
        guard let cgImage = image.cgImage else {
            throw ExhibitionShareCardRenderingError.imageRendererFailed
        }
        guard cgImage.width == outputPixelWidth,
              cgImage.height == outputPixelHeight else {
            throw ExhibitionShareCardRenderingError.invalidPixelSize(
                width: cgImage.width,
                height: cgImage.height
            )
        }
    }
}

@MainActor
struct ExhibitionShareCardRenderingService {
    let photoLibrary: any PhotoLibraryServing
    let snapshotRenderer: any ExhibitionShareCardSnapshotRendering
    var fileManager: FileManager

    init(
        photoLibrary: any PhotoLibraryServing,
        snapshotRenderer: any ExhibitionShareCardSnapshotRendering =
            ExhibitionShareCardImageRenderer(),
        fileManager: FileManager = .default
    ) {
        self.photoLibrary = photoLibrary
        self.snapshotRenderer = snapshotRenderer
        self.fileManager = fileManager
    }

    func render(
        record: ExhibitionRecord,
        in context: ModelContext
    ) async throws -> ExhibitionShareCardRenderOutput {
        let resolutionInput = CoverResolutionInput(record: record)
        let source = await CoverSourceResolver(
            photoLibrary: photoLibrary
        ).resolve(
            record: record,
            in: context
        )
        let preparedCover = await prepareCover(
            source: source,
            fallback: resolutionInput.generatedCover,
            record: record,
            context: context
        )
        let content = ExhibitionShareCardContent(
            title: record.title,
            venueName: record.venue?.canonicalName ?? "",
            visitDate: record.visitDate,
            cover: preparedCover.cover
        )

        // ImageRenderer is a synchronous snapshot. This call is deliberately
        // unreachable until any selected PhotoKit image has been fully loaded.
        let image = try snapshotRenderer.render(content)
        try ExhibitionShareCardImageRenderer.validatePixelSize(of: image)
        let cgImage = try requireCGImage(from: image)

        return ExhibitionShareCardRenderOutput(
            image: image,
            coverOutcome: preparedCover.outcome,
            pixelWidth: cgImage.width,
            pixelHeight: cgImage.height
        )
    }

    func writePNG(
        _ output: ExhibitionShareCardRenderOutput,
        recordID: UUID,
        to directory: URL? = nil
    ) throws -> URL {
        guard let data = output.image.pngData() else {
            throw ExhibitionShareCardRenderingError.pngEncodingFailed
        }
        let directory = directory
            ?? fileManager.temporaryDirectory.appending(
                path: "ExhibitionAppShareCards",
                directoryHint: .isDirectory
            )
        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        let fileURL = directory.appending(
            path: "exhibition-share-\(recordID.uuidString).png"
        )
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    private func prepareCover(
        source: ResolvedCoverSource,
        fallback: GeneratedCoverDescriptor,
        record: ExhibitionRecord,
        context: ModelContext
    ) async -> (
        cover: ExhibitionShareCardCover,
        outcome: ExhibitionShareCardCoverOutcome
    ) {
        switch source {
        case let .photo(localIdentifier, role):
            do {
                let data = try await photoLibrary.originalImageData(
                    for: localIdentifier
                )
                guard let image = UIImage(data: data) else {
                    markUnavailable(
                        localIdentifier,
                        in: record,
                        context: context
                    )
                    return (
                        .generated(fallback),
                        .generated
                    )
                }
                return (
                    .photo(image),
                    .photo(
                        localIdentifier: localIdentifier,
                        role: role
                    )
                )
            } catch {
                markUnavailable(
                    localIdentifier,
                    in: record,
                    context: context
                )
                return (
                    .generated(fallback),
                    .generated
                )
            }
        case let .generated(descriptor):
            return (
                .generated(descriptor),
                .generated
            )
        }
    }

    private func markUnavailable(
        _ localIdentifier: String,
        in record: ExhibitionRecord,
        context: ModelContext
    ) {
        guard let reference = record.photos.first(
            where: { $0.localIdentifier == localIdentifier }
        ) else {
            return
        }
        reference.lastAvailability = .unavailable
        try? context.save()
    }

    private func requireCGImage(from image: UIImage) throws -> CGImage {
        guard let cgImage = image.cgImage else {
            throw ExhibitionShareCardRenderingError.imageRendererFailed
        }
        return cgImage
    }
}
