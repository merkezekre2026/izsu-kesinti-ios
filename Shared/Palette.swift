import SwiftUI
import IzsuKit

/// Colours of the İzmir Gulf: deep water, shallows and foam, plus two signal colours.
enum Palette {
    static let abyss = Color(hex: 0x06202E)
    static let deep = Color(hex: 0x0B3A4F)
    static let gulf = Color(hex: 0x1281A6)
    static let shallow = Color(hex: 0x5CC8D7)

    static let background = Color(light: 0xEDF4F6, dark: 0x06151F)
    static let surface = Color(light: 0xFFFFFF, dark: 0x0E2531)
    static let ink = Color(light: 0x06202E, dark: 0xEAF6F8)
    static let secondaryInk = Color(light: 0x4C6773, dark: 0x93B0BB)
    static let accent = Color(light: 0x0D6F91, dark: 0x5CC8D7)

    static let fault = Color(light: 0xC93F2B, dark: 0xFF7A63)
    static let planned = Color(light: 0x9A6200, dark: 0xF5B73B)
    static let calm = Color(light: 0x137A63, dark: 0x4FD1AE)

    static func tint(_ kind: OutageKind) -> Color { kind == .fault ? fault : planned }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}
