// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ExhibitionPosterLayout",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "ExhibitionPosterLayout", targets: ["ExhibitionPosterLayout"]),
        .library(
            name: "ExhibitionPosterAppIntegration",
            targets: ["ExhibitionPosterAppIntegration"]
        ),
        .executable(name: "PosterPreviewRenderer", targets: ["PosterPreviewRenderer"]),
        .executable(
            name: "HangingWallPreviewRenderer",
            targets: ["HangingWallPreviewRenderer"]
        ),
        .executable(
            name: "NinthBatchPreviewRenderer",
            targets: ["NinthBatchPreviewRenderer"]
        ),
        .executable(
            name: "TenthBatchPreviewRenderer",
            targets: ["TenthBatchPreviewRenderer"]
        ),
        .executable(
            name: "EleventhBatchPreviewRenderer",
            targets: ["EleventhBatchPreviewRenderer"]
        ),
        .executable(
            name: "TwelfthBatchPreviewRenderer",
            targets: ["TwelfthBatchPreviewRenderer"]
        ),
    ],
    targets: [
        .target(
            name: "ExhibitionPosterLayout",
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "PosterPreviewRenderer",
            dependencies: ["ExhibitionPosterLayout"]
        ),
        .executableTarget(
            name: "HangingWallPreviewRenderer",
            dependencies: ["ExhibitionPosterLayout"]
        ),
        .executableTarget(
            name: "NinthBatchPreviewRenderer",
            dependencies: ["ExhibitionPosterLayout"]
        ),
        .executableTarget(
            name: "TenthBatchPreviewRenderer",
            dependencies: ["ExhibitionPosterLayout"]
        ),
        .executableTarget(
            name: "EleventhBatchPreviewRenderer",
            dependencies: ["ExhibitionPosterLayout"]
        ),
        .executableTarget(
            name: "TwelfthBatchPreviewRenderer",
            dependencies: ["ExhibitionPosterLayout"],
            resources: [.process("Resources")]
        ),
        .target(
            name: "ExhibitionPosterAppIntegration",
            dependencies: ["ExhibitionPosterLayout"]
        ),
        .testTarget(
            name: "ExhibitionPosterLayoutTests",
            dependencies: [
                "ExhibitionPosterLayout",
                "ExhibitionPosterAppIntegration",
            ],
            resources: [.copy("__Snapshots__")]
        ),
    ]
)
