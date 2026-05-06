import AppKit

struct StatusIconProvider {
    static func makeStatusIcon() -> NSImage? {
        guard let url = Bundle.module.url(forResource: "status-icon", withExtension: "svg"),
              let image = NSImage(contentsOf: url) else {
            return nil
        }

        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = false
        return image
    }
}
