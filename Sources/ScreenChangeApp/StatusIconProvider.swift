import AppKit

struct StatusIconProvider {
    static func makeStatusIcon() -> NSImage? {
        let bundles = [Bundle.main, Bundle.module]
        guard let url = bundles.lazy.compactMap({
            $0.url(forResource: "status-icon", withExtension: "svg")
        }).first,
              let image = NSImage(contentsOf: url) else {
            return nil
        }

        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        return image
    }
}
