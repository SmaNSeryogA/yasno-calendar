import SwiftUI
import UIKit
import WidgetKit
import XCTest

final class WidgetImageTests: XCTestCase {
    @MainActor
    func testWidgetFaces() throws {
        let entry = TodayEntry.example(at: Date())
        for kind in CalendarWidgetKind.allCases {
            for family in kind.families {
                try render(kind, family: family, entry: entry)
            }
        }
        try render(.today, family: .systemSmall, entry: entry, standby: true)
        let denied = TodayEntry(date: entry.date, page: entry.page, events: nil)
        try render(.miniMonth, family: .accessoryRectangular, entry: denied)
    }

    @MainActor
    private func render(_ kind: CalendarWidgetKind, family: WidgetFamily, entry: TodayEntry,
                        standby: Bool = false) throws {
        let size: CGSize
        let inset: CGFloat
        switch family {
        case .systemSmall: size = CGSize(width: 163, height: 163); inset = 14
        case .systemMedium: size = CGSize(width: 345, height: 163); inset = 14
        case .systemLarge: size = CGSize(width: 345, height: 345); inset = 14
        case .accessoryRectangular: size = CGSize(width: 156, height: 64); inset = 0
        case .accessoryCircular: size = CGSize(width: 58, height: 58); inset = 0
        case .accessoryInline: size = CGSize(width: 220, height: 22); inset = 0
        default: return XCTFail("Семейство без размера для снимка")
        }
        let face = CalendarWidgetFace(kind: kind, entry: entry, family: family, showsBackground: !standby)
            .padding(inset)
            .frame(width: size.width, height: size.height)
            .background(standby ? Color.black : Color.white)
            .environment(\.colorScheme, standby ? .dark : .light)
            .environment(\.locale, CalendarStyle.russian)
        let renderer = ImageRenderer(content: face)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.uiImage)
        let png = try XCTUnwrap(image.pngData())
        XCTAssertGreaterThan(png.count, 0)
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        let state = standby ? "-standby" : (entry.events == nil ? "-access" : "")
        attachment.name = "\(kind.rawValue)-\(family)\(state).png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
