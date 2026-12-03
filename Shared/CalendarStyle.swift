import SwiftUI

enum CalendarStyle {
    static let accent = Color(red: 0.14, green: 0.45, blue: 0.40)
    static let russian = Locale(identifier: "ru_RU")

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
