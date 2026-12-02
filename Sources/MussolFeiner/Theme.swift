import AppKit
import SwiftUI

enum MussolTheme {
    // Shared with Confiable. Work-mode colors still come from the user's preferences.
    static let paper = adaptive("Canvas", 0xf2f2f7, 0x000000)
    static let paperLight = adaptive("Surface", 0xffffff, 0x1c1c1e)
    static let sidebar = adaptive("Sidebar", 0xeeeef4, 0x171719)
    static let fill = adaptive("Fill", 0x767680, 0x767680, alpha: 0.12, darkAlpha: 0.24)
    static let ink = Color.primary
    static let mutedInk = adaptive("SecondaryInk", 0x3c3c43, 0xebebf5, alpha: 0.74, darkAlpha: 0.72)
    static let rule = adaptive("Separator", 0x3c3c43, 0x545458, alpha: 0.29, darkAlpha: 0.60)
    static let edge = adaptive("SurfaceEdge", 0x000000, 0xffffff, alpha: 0.06, darkAlpha: 0.08)
    static let accent = adaptive("IndigoInk", 0x3634a3, 0x8f8dff)
    static let buttonFill = adaptive("Indigo", 0x5856d6, 0x5e5ce6)
    static let selection = adaptive("Selection", 0x5856d6, 0x5e5ce6, alpha: 0.13, darkAlpha: 0.26)
    static let running = adaptive("RunningInk", 0x1e7137, 0x30db5b)
    static let runningFill = adaptive("RunningFill", 0x34c759, 0x30d158, alpha: 0.14, darkAlpha: 0.18)
    static let signalRed = adaptive("Error", 0xd70015, 0xff6961)
    static let instrument = LinearGradient(colors: [Color(red: 0.18, green: 0.16, blue: 0.33),
                                                    Color(red: 0.10, green: 0.10, blue: 0.19)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
    static let pageTitle = Font.system(size: 34, weight: .bold, design: .rounded)
    static let sectionTitle = Font.system(size: 17, weight: .bold, design: .rounded)

    private static func adaptive(_ name: String, _ light: Int, _ dark: Int,
                                 alpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: NSColor.Name("Mussol" + name)) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = isDark ? dark : light
            return NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255, blue: CGFloat(rgb & 255) / 255,
                           alpha: isDark ? darkAlpha : alpha)
        })
    }

    static func color(hex: String) -> Color { Color(nsColor: NSColor(hex: hex) ?? .systemGray) }
    static func text(on fill: Color) -> Color {
        guard let c = NSColor(fill).usingColorSpace(.sRGB) else { return .primary }
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent) + 0.0722 * linear(c.blueComponent)
        return luminance > 0.179 ? .black : .white
    }
    static func hex(color: Color) -> String? {
        guard let c = NSColor(color).usingColorSpace(.deviceRGB) else { return nil }
        return String(format: "#%02X%02X%02X", Int(round(c.redComponent * 255)),
                      Int(round(c.greenComponent * 255)), Int(round(c.blueComponent * 255)))
    }
}

extension NSColor {
    convenience init?(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard clean.count == 6, let value = Int(clean, radix: 16) else { return nil }
        self.init(red: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }
}

struct BrandMark: View {
    var size: CGFloat = 40
    private static let image: NSImage? = {
        guard let url = Bundle.main.url(forResource: "mussol-feiner-icon", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()
    var body: some View {
        Group {
            if let image = Self.image { Image(nsImage: image).resizable().scaledToFit() }
            else {
                Image(nsImage: OwlMark.menu).renderingMode(.template).resizable().scaledToFit()
                    .padding(size * 0.12).foregroundStyle(.white).background(MussolTheme.buttonFill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22))
        .accessibilityHidden(true)
    }
}

struct InkCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content.padding(16).mussolSurface()
    }
}

extension View {
    func mussolSurface() -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return background(MussolTheme.paperLight, in: shape)
            .overlay(shape.strokeBorder(MussolTheme.edge, lineWidth: 0.5).allowsHitTesting(false))
    }
}

struct BlockLabel: View {
    let text: String
    var body: some View {
        Text(text).font(MussolTheme.sectionTitle)
            .foregroundStyle(MussolTheme.ink).accessibilityAddTraits(.isHeader)
    }
}

struct WorkModeDot: View {
    let color: Color
    var size: CGFloat = 10
    var selected = false
    var body: some View {
        Circle().fill(color).frame(width: size, height: size)
            .padding(selected ? 3 : 0)
            .overlay(Circle().stroke(selected ? color.opacity(0.6) : .clear, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

struct PrimaryInkButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight: .semibold)).foregroundStyle(enabled ? .white : MussolTheme.mutedInk)
            .padding(.horizontal, 16).frame(minHeight: 36)
            .background(enabled ? MussolTheme.buttonFill : MussolTheme.fill,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct SecondaryInkButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight: .semibold))
            .foregroundStyle(enabled ? MussolTheme.accent : MussolTheme.mutedInk)
            .padding(.horizontal, 11).padding(.vertical, 7)
            .background(MussolTheme.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

func formatClock(_ interval: TimeInterval) -> String {
    let total = max(0, Int(interval.rounded(.down)))
    return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
}

func formatHours(_ interval: TimeInterval) -> String {
    let minutes = max(0, Int(interval / 60))
    if minutes < 60 { return "\(minutes)m" }
    return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
}

private let englishDateFormats: NSCache<NSString, DateFormatter> = {
    let cache = NSCache<NSString, DateFormatter>()
    cache.countLimit = 32
    return cache
}()

func formatEnglishDate(_ date: Date, _ pattern: String) -> String {
    let zone = TimeZone.current
    let key = "\(zone.identifier)|\(pattern)" as NSString
    if let formatter = englishDateFormats.object(forKey: key) { return formatter.string(from: date) }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = zone
    formatter.dateFormat = pattern
    englishDateFormats.setObject(formatter, forKey: key)
    return formatter.string(from: date)
}
