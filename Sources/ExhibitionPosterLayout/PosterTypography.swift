import CoreText
import SwiftUI

enum PosterTypography {
    static let sourceHanSerifPostScriptName = "SourceHanSerifTW-Bold"
    static let hiraginoMinchoPostScriptName = "HiraMinProN-W6"
    static let songtiFallbackPostScriptName = "STSongti-TC-Bold"

    static func titleFont(size: CGFloat, language: PosterLanguage) -> Font {
        switch language {
        case .chinese, .chineseEnglish:
            if sourceHanSerifRegistered,
               availablePostScriptNames().contains(sourceHanSerifPostScriptName) {
                return .custom(sourceHanSerifPostScriptName, size: size)
            }
            if availablePostScriptNames().contains(songtiFallbackPostScriptName) {
                return .custom(songtiFallbackPostScriptName, size: size)
            }
            return .system(size: size, weight: .bold, design: .default)
        case .japanese, .japaneseEnglish:
            if availablePostScriptNames().contains(hiraginoMinchoPostScriptName) {
                return .custom(hiraginoMinchoPostScriptName, size: size)
            }
            return .system(size: size, weight: .bold, design: .default)
        case .arabic:
            return .system(size: size, weight: .bold, design: .rounded)
        case .english, .spanish, .swedish, .norwegian:
            return .system(size: size, weight: .bold, design: .default).width(.condensed)
        default:
            return .system(size: size, weight: .bold, design: .default)
        }
    }

    static func measurementFont(
        size: CGFloat,
        language: PosterLanguage,
        weight: PosterFontWeightClass
    ) -> CTFont {
        let namedFont: CTFont?
        switch language {
        case .chinese, .chineseEnglish:
            _ = sourceHanSerifRegistered
            let name = availablePostScriptNames().contains(sourceHanSerifPostScriptName)
                ? sourceHanSerifPostScriptName
                : songtiFallbackPostScriptName
            namedFont = availablePostScriptNames().contains(name)
                ? CTFontCreateWithName(name as CFString, size, nil)
                : nil
        case .japanese, .japaneseEnglish:
            namedFont = availablePostScriptNames().contains(hiraginoMinchoPostScriptName)
                ? CTFontCreateWithName(hiraginoMinchoPostScriptName as CFString, size, nil)
                : nil
        default:
            namedFont = nil
        }
        let system = CTFontCreateUIFontForLanguage(.system, size, nil)
            ?? CTFontCreateWithName("Helvetica" as CFString, size, nil)
        let base = namedFont ?? system
        guard weight >= .semibold else { return base }
        return CTFontCreateCopyWithSymbolicTraits(
            base,
            size,
            nil,
            .boldTrait,
            .boldTrait
        ) ?? base
    }

    private static let sourceHanSerifRegistered: Bool = {
        let direct = Bundle.module.url(
            forResource: "SourceHanSerifTW-Bold",
            withExtension: "otf",
            subdirectory: "Fonts"
        )
        let flattened = Bundle.module.url(
            forResource: "SourceHanSerifTW-Bold",
            withExtension: "otf"
        )
        guard let url = direct ?? flattened else { return false }
        var error: Unmanaged<CFError>?
        let result = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        if result { return true }
        // Already registered in this process is also a successful outcome for callers.
        return availablePostScriptNames().contains(sourceHanSerifPostScriptName)
    }()

    private static func availablePostScriptNames() -> Set<String> {
        let names = CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? []
        return Set(names)
    }
}
