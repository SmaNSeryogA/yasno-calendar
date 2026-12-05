import SwiftUI
import UIKit

enum CalendarStyle {
    static let accent = adaptive(0x494F60, 0xC4C9DB)
    static let onAccent = adaptive(0xFFFFFF, 0x242637)
    static let canvas = adaptive(0xF5F5F6, 0x202126)
    static let card = adaptive(0xFFFFFF, 0x292B31)

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
    static let russian = Locale(identifier: "ru_RU")

    /// «Декабрь 2026» — именительный падеж месяца, без «г.».
    static func monthTitle(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = russian
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: date).capitalized(with: russian)
    }

    static func time(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: russian))
    }

    static func color(_ hex: String) -> Color {
        guard let value = UInt32(hex.dropFirst(), radix: 16) else { return accent }
        return Color(red: Double((value >> 16) & 255) / 255,
                     green: Double((value >> 8) & 255) / 255,
                     blue: Double(value & 255) / 255)
    }
}
