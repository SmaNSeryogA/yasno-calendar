import XCTest
@testable import Yasno

final class ThemeContrastTests: XCTestCase {
    func testAllPalettesMeetWCAGTextContrastInBothModes() {
        XCTAssertEqual(CalendarPalette.allCases.count, 12)
        for palette in CalendarPalette.allCases {
            for (mode, colors) in [("light", palette.light), ("dark", palette.dark)] {
                let context = "\(palette.rawValue)/\(mode)"
                XCTAssertEqual(colors.calendarColors.count, 8, context)
                XCTAssertEqual(Set(colors.calendarColors.map(\.fill)).count, 8, context)
                let pairs = [
                    (colors.text, colors.background), (colors.text, colors.surface),
                    (colors.secondaryText, colors.background), (colors.secondaryText, colors.surface),
                    (colors.onAccent, colors.accent), (colors.accent, colors.background),
                    (colors.accent, colors.surface)
                ] + colors.calendarColors.map { ($0.text, $0.fill) }

                for (foreground, background) in pairs {
                    XCTAssertGreaterThanOrEqual(foreground.contrast(with: background), 4.5,
                                                "\(context) \(foreground) / \(background)")
                }
            }
        }
    }

    func testContrastEndpointsAndEqualColors() {
        let black = ThemeRGB(0x000000)
        let white = ThemeRGB(0xFFFFFF)
        XCTAssertEqual(black.contrast(with: white), 21, accuracy: 0.0001)
        XCTAssertEqual(white.contrast(with: black), 21, accuracy: 0.0001)
        XCTAssertEqual(white.contrast(with: white), 1, accuracy: 0.0001)
    }
}
