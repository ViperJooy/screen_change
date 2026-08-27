// Generate screenshot mockups for App Store by rendering ScreenChange's
// actual menu content with NSAttributedString / NSGraphicsContext.
// This is a one-off helper, not part of the shipping app.

import AppKit

@MainActor
func renderMenu(width: CGFloat, height: CGFloat, scale: CGFloat, output: String) -> Bool {
    let size = NSSize(width: width, height: height)
    let pixelSize = NSSize(width: width * scale, height: height * scale)

    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(pixelSize.width),
        pixelsHigh: Int(pixelSize.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 32
    ) else { return false }

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    guard let ctx = NSGraphicsContext(bitmapImageRep: bitmap) else { return false }
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: scale, y: scale)

    // Backdrop — macOS desktop-ish gradient
    let bg = NSGradient(colors: [
        NSColor(srgbRed: 0.93, green: 0.93, blue: 0.95, alpha: 1),
        NSColor(srgbRed: 0.78, green: 0.80, blue: 0.84, alpha: 1)
    ])!
    bg.draw(in: NSRect(origin: .zero, size: size), angle: -90)

    // Menu bar at top
    NSColor(white: 0.12, alpha: 1).setFill()
    NSRect(x: 0, y: height - 28, width: width, height: 28).fill()

    // Menu bar items
    let appleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
        .foregroundColor: NSColor.white,
    ]
    let apple = NSAttributedString(string: "  ", attributes: appleAttrs)
    apple.draw(at: NSPoint(x: 12, y: height - 22))

    let menuBarFont = NSFont.menuBarFont(ofSize: 0)
    let menuBarAttrs: [NSAttributedString.Key: Any] = [
        .font: menuBarFont, .foregroundColor: NSColor.white
    ]
    let statusText = NSAttributedString(string: "ScreenChange", attributes: menuBarAttrs)
    statusText.draw(at: NSPoint(x: width - 220, y: height - 22))

    // NSStatusItem icon at right side of menu bar
    let iconSize: CGFloat = 18
    let iconRect = NSRect(x: width - 70, y: height - 23, width: iconSize, height: iconSize)
    NSColor(white: 0.95, alpha: 1).setStroke()
    let iconPath = NSBezierPath(roundedRect: iconRect.insetBy(dx: 2, dy: 2), xRadius: 3, yRadius: 3)
    iconPath.lineWidth = 1.4
    iconPath.stroke()
    NSColor(white: 1.0, alpha: 1).setFill()
    iconPath.fill()

    // Open menu below the icon
    let menuWidth: CGFloat = 280
    let menuX = iconRect.maxX - menuWidth
    let menuY: CGFloat = height - 28 - 360
    let menuHeight: CGFloat = 360
    let menuRect = NSRect(x: menuX, y: menuY, width: menuWidth, height: menuHeight)

    NSColor(white: 0.15, alpha: 0.05).setFill()
    NSBezierPath(roundedRect: menuRect.offsetBy(dx: 0, dy: -3), xRadius: 7, yRadius: 7).fill()

    NSColor(white: 0.97, alpha: 0.98).setFill()
    NSBezierPath(roundedRect: menuRect, xRadius: 6, yRadius: 6).fill()
    NSColor(white: 0.85, alpha: 1).setStroke()
    let border = NSBezierPath(roundedRect: menuRect, xRadius: 6, yRadius: 6)
    border.lineWidth = 1
    border.stroke()

    // Draw menu items (matches MenuController output for a single built-in display)
    let items: [(String, String, Bool, Bool)] = [
        ("Built-in Display", "header", false, false),
        ("Current: 120Hz · 3024×1964", "current", false, false),
        ("—", "sep", false, false),
        ("Favorites", "submenu", false, true),
        ("—", "sep", false, false),
        ("120Hz", "submenu", false, true),
        ("2560×1664", "item", false, false),
        ("1440×900", "item", false, false),
        ("60Hz", "submenu", false, true),
        ("1920×1080", "item", false, false),
        ("—", "sep", false, false),
        ("Favorite Current Mode", "item", false, false),
        ("Set Current as Auto Restore Mode", "item", false, false),
        ("Auto Restore", "item-check", true, false),
        ("—", "sep", false, false),
        ("Refresh Displays", "item", false, false),
        ("Launch at Login", "item-check", false, false),
        ("Privacy Policy", "item", false, false),
        ("Quit", "item", false, false),
    ]

    let itemHeight: CGFloat = 22
    let yStart = menuY + menuHeight - 12
    let titleFont = NSFont.menuFont(ofSize: 0)
    let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: titleFont, .foregroundColor: NSColor(white: 0.1, alpha: 1)
    ]
    let mutedAttrs: [NSAttributedString.Key: Any] = [
        .font: titleFont, .foregroundColor: NSColor(white: 0.4, alpha: 1)
    ]
    let boldAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 13),
        .foregroundColor: NSColor(white: 0.05, alpha: 1)
    ]

    var y = yStart
    for (text, kind, checked, hasSubmenu) in items {
        if kind == "sep" {
            NSColor(white: 0.85, alpha: 1).setFill()
            NSRect(x: menuX + 8, y: y - itemHeight/2, width: menuWidth - 16, height: 1).fill()
            y -= itemHeight / 2 + 2
            continue
        }
        let attrs = (kind == "header" || kind == "current") ? boldAttrs : titleAttrs
        let rect = NSRect(x: menuX + 14, y: y - itemHeight + 4, width: menuWidth - 28, height: itemHeight)
        let str = NSAttributedString(string: text, attributes: attrs)
        str.draw(in: rect)
        if hasSubmenu {
            let tri = NSBezierPath()
            let tx = menuX + menuWidth - 18, ty = y - itemHeight/2
            tri.move(to: NSPoint(x: tx, y: ty - 4))
            tri.line(to: NSPoint(x: tx + 6, y: ty))
            tri.line(to: NSPoint(x: tx, y: ty + 4))
            tri.close()
            (kind == "header" ? NSColor(white: 0.5, alpha: 1) : NSColor(white: 0.4, alpha: 1)).setFill()
            tri.fill()
        }
        if checked {
            let ck = NSBezierPath()
            let cx = menuX + menuWidth - 18, cy = y - itemHeight/2
            ck.move(to: NSPoint(x: cx - 4, y: cy))
            ck.line(to: NSPoint(x: cx, y: cy - 4))
            ck.line(to: NSPoint(x: cx + 5, y: cy + 4))
            ck.lineWidth = 1.6
            NSColor(white: 0.2, alpha: 1).setStroke()
            ck.stroke()
        }
        y -= itemHeight
    }

    // Caption at bottom — show what this is
    let captionAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 14, weight: .medium),
        .foregroundColor: NSColor(white: 0.2, alpha: 1),
    ]
    let caption = NSAttributedString(
        string: "ScreenChange · 主菜单",
        attributes: captionAttrs
    )
    caption.draw(at: NSPoint(x: 60, y: 60))

    let subAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12),
        .foregroundColor: NSColor(white: 0.35, alpha: 1),
    ]
    let sub = NSAttributedString(
        string: "按显示器 → 刷新率 → 分辨率快速切换；一键收藏与自动恢复",
        attributes: subAttrs
    )
    sub.draw(at: NSPoint(x: 60, y: 38))

    guard let data = bitmap.representation(using: NSBitmapImageRep.FileType.png, properties: [:]) else { return false }
    do {
        try data.write(to: URL(fileURLWithPath: output))
        return true
    } catch {
        return false
    }
}

let group = DispatchGroup()
group.enter()
// AppKit APIs require an NSApplication for some font/image lookups on macOS.
let app = NSApplication.shared
let appDelegate = NSObject()
app.delegate = appDelegate as? NSApplicationDelegate
DispatchQueue.main.async {
    let args = CommandLine.arguments
    guard args.count == 3, let width = Int(args[1]), let height = Int(args[2]) else {
        FileHandle.standardError.write(Data("usage: gen_screenshot <width> <height>\n".utf8))
        exit(2)
    }
    let outDir = "/Users/viper/develop/xcode/screen_change/dist/screenshots"
    try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
    let out = "\(outDir)/screenchange-\(width)x\(height).png"
    let scale: CGFloat = 1
    let ok = renderMenu(width: CGFloat(width), height: CGFloat(height), scale: scale, output: out)
    if ok {
        print("wrote: \(out)")
    } else {
        FileHandle.standardError.write(Data("render failed\n".utf8))
    }
    group.leave()
    app.terminate(nil)
}
app.run()
group.wait()
