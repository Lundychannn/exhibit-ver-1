import CoreText
import ExhibitionPosterLayout
import Foundation
import SwiftUI

enum ResearchVoiceAxis: String, CaseIterable, Sendable {
    case current
    case sans
    case serif
}

enum ResearchSerifCandidate: String, CaseIterable, Sendable {
    case instrument
    case fraunces

    var displayName: String {
        switch self {
        case .instrument: "Instrument Serif"
        case .fraunces: "Fraunces"
        }
    }
}

enum ResearchScript: String, CaseIterable, Sendable {
    case latin
    case cjk
    case japanese
    case korean
    case arabic
    case thai
}

struct ResearchFontFace: Hashable, Sendable {
    let assetName: String
    let fileExtension: String
    let postScriptName: String
    let licenseAssetName: String
    let weightCoverage: String
    let variations: [String: CGFloat]

    var fileName: String { "\(assetName).\(fileExtension)" }
}

enum ResearchFontPairing {
    static let archivo = ResearchFontFace(
        assetName: "Archivo-VF",
        fileExtension: "ttf",
        postScriptName: "Archivo-SemiBold",
        licenseAssetName: "Archivo-OFL",
        weightCoverage: "100–900; wdth 62–125",
        variations: ["wght": 700, "wdth": 82]
    )
    static let sourceHanSans = ResearchFontFace(
        assetName: "SourceHanSansCN-VF",
        fileExtension: "otf",
        postScriptName: "SourceHanSansCNVF-ExtraLight",
        licenseAssetName: "SourceHanSans-OFL",
        weightCoverage: "variable 250–900; seven named weights upstream",
        variations: ["wght": 700]
    )
    static let sourceHanSansTraditionalChinese = ResearchFontFace(
        assetName: "SourceHanSansTW-Bold",
        fileExtension: "otf",
        postScriptName: "SourceHanSansTW-Bold",
        licenseAssetName: "SourceHanSans-OFL",
        weightCoverage: "Bold regional face; seven named weights upstream",
        variations: [:]
    )
    static let sourceHanSansJapanese = ResearchFontFace(
        assetName: "SourceHanSansJP-Bold",
        fileExtension: "otf",
        postScriptName: "SourceHanSansJP-Bold",
        licenseAssetName: "SourceHanSans-OFL",
        weightCoverage: "Bold regional face; seven named weights upstream",
        variations: [:]
    )
    static let sourceHanSansKorean = ResearchFontFace(
        assetName: "SourceHanSansKR-Bold",
        fileExtension: "otf",
        postScriptName: "SourceHanSansKR-Bold",
        licenseAssetName: "SourceHanSans-OFL",
        weightCoverage: "Bold regional fallback; seven named weights upstream",
        variations: [:]
    )
    static let notoSansArabic = ResearchFontFace(
        assetName: "NotoSansArabic-VF",
        fileExtension: "ttf",
        postScriptName: "NotoSansArabic-Regular",
        licenseAssetName: "NotoSansArabic-OFL",
        weightCoverage: "100–900; wdth 62.5–100",
        variations: ["wght": 700, "wdth": 87.5]
    )
    static let notoSansThai = ResearchFontFace(
        assetName: "NotoSansThai-VF",
        fileExtension: "ttf",
        postScriptName: "NotoSansThai-Regular",
        licenseAssetName: "NotoSansThai-OFL",
        weightCoverage: "100–900; wdth 62.5–100",
        variations: ["wght": 700, "wdth": 90]
    )
    static let instrument = ResearchFontFace(
        assetName: "InstrumentSerif-Regular",
        fileExtension: "ttf",
        postScriptName: "InstrumentSerif-Regular",
        licenseAssetName: "InstrumentSerif-OFL",
        weightCoverage: "400 Regular + 400 Italic only",
        variations: [:]
    )
    static let fraunces = ResearchFontFace(
        assetName: "Fraunces-VF",
        fileExtension: "ttf",
        postScriptName: "Fraunces-9ptBlack",
        licenseAssetName: "Fraunces-OFL",
        weightCoverage: "100–900; opsz 9–144; SOFT 0–100; WONK 0–1",
        variations: ["wght": 700, "opsz": 72, "SOFT": 15, "WONK": 0]
    )
    static let sourceHanSerif = ResearchFontFace(
        assetName: "SourceHanSerifTW-Bold",
        fileExtension: "otf",
        postScriptName: "SourceHanSerifTW-Bold",
        licenseAssetName: "SourceHanSerif-OFL",
        weightCoverage: "Bold research asset; seven named weights upstream",
        variations: [:]
    )
    static let sourceHanSerifJapanese = ResearchFontFace(
        assetName: "SourceHanSerifJP-Bold",
        fileExtension: "otf",
        postScriptName: "SourceHanSerifJP-Bold",
        licenseAssetName: "SourceHanSerif-OFL",
        weightCoverage: "Bold regional face; seven named weights upstream",
        variations: [:]
    )
    static let sourceHanSerifKorean = ResearchFontFace(
        assetName: "SourceHanSerifKR-Bold",
        fileExtension: "otf",
        postScriptName: "SourceHanSerifKR-Bold",
        licenseAssetName: "SourceHanSerif-OFL",
        weightCoverage: "Bold regional fallback; seven named weights upstream",
        variations: [:]
    )
    static let notoNaskhArabic = ResearchFontFace(
        assetName: "NotoNaskhArabic-VF",
        fileExtension: "ttf",
        postScriptName: "NotoNaskhArabic-Regular",
        licenseAssetName: "NotoNaskhArabic-OFL",
        weightCoverage: "400–700",
        variations: ["wght": 700]
    )
    static let notoSerifThai = ResearchFontFace(
        assetName: "NotoSerifThai-VF",
        fileExtension: "ttf",
        postScriptName: "NotoSerifThai-Regular",
        licenseAssetName: "NotoSerifThai-OFL",
        weightCoverage: "100–900; wdth 62.5–100",
        variations: ["wght": 700, "wdth": 90]
    )

    static let allAssets: [ResearchFontFace] = [
        archivo, sourceHanSans, sourceHanSansTraditionalChinese, sourceHanSansJapanese,
        sourceHanSansKorean, notoSansArabic, notoSansThai,
        instrument, fraunces, sourceHanSerif, sourceHanSerifJapanese, sourceHanSerifKorean,
        notoNaskhArabic, notoSerifThai,
    ]

    static func face(
        axis: ResearchVoiceAxis,
        serif: ResearchSerifCandidate,
        script: ResearchScript
    ) -> ResearchFontFace? {
        switch (axis, script) {
        case (.current, _): nil
        case (.sans, .latin): archivo
        case (.sans, .cjk): sourceHanSansTraditionalChinese
        case (.sans, .japanese): sourceHanSansJapanese
        case (.sans, .korean): sourceHanSansKorean
        case (.sans, .arabic): notoSansArabic
        case (.sans, .thai): notoSansThai
        case (.serif, .latin): serif == .instrument ? instrument : fraunces
        case (.serif, .cjk): sourceHanSerif
        case (.serif, .japanese): sourceHanSerifJapanese
        case (.serif, .korean): sourceHanSerifKorean
        case (.serif, .arabic): notoNaskhArabic
        case (.serif, .thai): notoSerifThai
        }
    }
}

@MainActor
final class ResearchFontRegistry {
    static let shared = ResearchFontRegistry()

    private(set) var registeredPostScriptNames: Set<String> = []

    private init() {}

    func registerAndValidate() throws {
        for face in ResearchFontPairing.allAssets {
            guard let fontURL = resourceURL(for: face) else {
                throw ResearchFontError.missingResource(face.fileName)
            }
            var error: Unmanaged<CFError>?
            let registered = CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, &error)
            let names = Set(CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? [])
            guard registered || names.contains(face.postScriptName) else {
                throw ResearchFontError.registrationFailed(face.fileName, error?.takeRetainedValue())
            }
            guard names.contains(face.postScriptName) else {
                throw ResearchFontError.postScriptNameUnavailable(face.postScriptName)
            }
            registeredPostScriptNames.insert(face.postScriptName)

            guard let licenseURL = Bundle.module.url(
                forResource: face.licenseAssetName,
                withExtension: "txt",
                subdirectory: "Licenses"
            ) ?? Bundle.module.url(forResource: face.licenseAssetName, withExtension: "txt"),
            let license = try? String(contentsOf: licenseURL, encoding: .utf8),
            license.contains("SIL OPEN FONT LICENSE Version 1.1") else {
                throw ResearchFontError.invalidLicense(face.licenseAssetName)
            }
        }
    }

    func swiftUIFont(
        axis: ResearchVoiceAxis,
        serif: ResearchSerifCandidate,
        script: ResearchScript,
        size: CGFloat
    ) -> Font {
        guard let face = ResearchFontPairing.face(axis: axis, serif: serif, script: script) else {
            switch script {
            case .cjk, .japanese, .korean: return .system(size: size, weight: .bold, design: .serif)
            case .arabic, .thai: return .system(size: size, weight: .bold, design: .default)
            case .latin: return .system(size: size, weight: .bold, design: .default).width(.condensed)
            }
        }
        return Font(coreTextFont(face: face, size: size))
    }

    func coreTextFont(face: ResearchFontFace, size: CGFloat) -> CTFont {
        coreTextFont(face: face, size: size, overridingVariations: face.variations)
    }

    func coreTextFont(
        face: ResearchFontFace,
        size: CGFloat,
        overridingVariations: [String: CGFloat]
    ) -> CTFont {
        let base = CTFontCreateWithName(face.postScriptName as CFString, size, nil)
        guard !overridingVariations.isEmpty else { return base }
        let variations = Dictionary(uniqueKeysWithValues: overridingVariations.map {
            (NSNumber(value: Self.openTypeTag($0.key)), NSNumber(value: Double($0.value)))
        })
        let descriptor = CTFontCopyFontDescriptor(base)
        let variedDescriptor = CTFontDescriptorCreateCopyWithAttributes(
            descriptor,
            [kCTFontVariationAttribute: variations] as CFDictionary
        )
        return CTFontCreateWithFontDescriptor(variedDescriptor, size, nil)
    }

    func fontFileURL(_ face: ResearchFontFace) throws -> URL {
        guard let url = resourceURL(for: face) else {
            throw ResearchFontError.missingResource(face.fileName)
        }
        return url
    }

    private func resourceURL(for face: ResearchFontFace) -> URL? {
        Bundle.module.url(
            forResource: face.assetName,
            withExtension: face.fileExtension,
            subdirectory: "Fonts"
        ) ?? Bundle.module.url(forResource: face.assetName, withExtension: face.fileExtension)
    }

    private static func openTypeTag(_ tag: String) -> UInt32 {
        tag.utf8.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    }
}

enum ResearchFontError: Error, CustomStringConvertible {
    case missingResource(String)
    case invalidLicense(String)
    case registrationFailed(String, CFError?)
    case postScriptNameUnavailable(String)

    var description: String {
        switch self {
        case .missingResource(let name): "Missing font resource: \(name)"
        case .invalidLicense(let name): "Missing or invalid OFL resource: \(name)"
        case .registrationFailed(let name, let error): "Unable to register \(name): \(String(describing: error))"
        case .postScriptNameUnavailable(let name): "Registered font did not expose expected PostScript name: \(name)"
        }
    }
}

func researchScript(for language: PosterLanguage) -> ResearchScript {
    switch language {
    case .chinese, .chineseEnglish: .cjk
    case .japanese, .japaneseEnglish: .japanese
    case .korean: .korean
    case .arabic: .arabic
    case .thai: .thai
    default: .latin
    }
}
