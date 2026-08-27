import AppKit

/// Resolves the publicly-hosted privacy policy URL from `Info.plist`.
///
/// The build script (see `scripts/build-app-store.sh`) replaces
/// `ScreenChangePrivacyPolicyURL` with the value of the
/// `PRIVACY_POLICY_URL` environment variable. When the field is missing
/// or empty, the in-app menu entry is disabled instead of opening a
/// placeholder link.
enum PrivacyPolicyLink {
    private static let infoPlistKey = "ScreenChangePrivacyPolicyURL"

    static func resolvedURL(from bundle: Bundle = .main) -> URL? {
        guard let raw = bundle.object(forInfoDictionaryKey: infoPlistKey) as? String else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }

    static var isAvailable: Bool {
        resolvedURL() != nil || bundledURL != nil
    }

    static func open() {
        guard let url = resolvedURL() ?? bundledURL else { return }
        NSWorkspace.shared.open(url)
    }

    private static var bundledURL: URL? {
        [Bundle.main, Bundle.module].lazy.compactMap {
            $0.url(forResource: "privacy-policy", withExtension: "html")
        }.first
    }
}
