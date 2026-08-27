import Foundation

enum L10n {
    private static var resourceBundle: Bundle {
        // Release builds copy localized resources into the app bundle. SwiftPM
        // command-line and test builds keep them in the target resource bundle.
        if Bundle.main.url(forResource: "en", withExtension: "lproj") != nil {
            return .main
        }
        return .module
    }

    private static var bundle: Bundle {
        let language = Locale.preferredLanguages.first?.lowercased() ?? "en"
        let localizationNames = language.hasPrefix("zh")
            ? ["zh-Hans", "zh-hans"]
            : ["en"]

        for name in localizationNames {
            if let url = resourceBundle.url(forResource: name, withExtension: "lproj"),
               let localizedBundle = Bundle(url: url) {
                return localizedBundle
            }
        }

        return resourceBundle
    }

    static func string(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: "Localizable")
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: .current, arguments: arguments)
    }
}
