import Foundation
import SwiftUI

struct ThemeRGB: Hashable {
    let value: UInt32

    init(_ value: UInt32) {
        self.value = value
    }

    private var channels: (Double, Double, Double) {
        (Double((value >> 16) & 255) / 255,
         Double((value >> 8) & 255) / 255,
         Double(value & 255) / 255)
    }

    func squaredDistance(to other: ThemeRGB) -> Double {
        let (r, g, b) = channels
        let (otherR, otherG, otherB) = other.channels
        return (r - otherR) * (r - otherR) + (g - otherG) * (g - otherG) + (b - otherB) * (b - otherB)
    }

    var color: Color {
        let (red, green, blue) = channels
        return Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    private var luminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        let (red, green, blue) = channels
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    func contrast(with other: ThemeRGB) -> Double {
        let first = luminance
        let second = other.luminance
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }
}

struct CalendarChipColors {
    let fill: ThemeRGB
    let text: ThemeRGB
}

enum CalendarColorSlot: Int, CaseIterable {
    case work, health, sports, family, study, holidays, travel, personal
}

struct PaletteColors {
    let background: ThemeRGB
    let surface: ThemeRGB
    let text: ThemeRGB
    let secondaryText: ThemeRGB
    let accent: ThemeRGB
    let onAccent: ThemeRGB
    let calendarColors: [CalendarChipColors]

    fileprivate init(_ background: UInt32, _ surface: UInt32, _ text: UInt32, _ secondaryText: UInt32,
                     _ accent: UInt32, _ onAccent: UInt32, _ chips: [(UInt32, UInt32)]) {
        self.background = ThemeRGB(background)
        self.surface = ThemeRGB(surface)
        self.text = ThemeRGB(text)
        self.secondaryText = ThemeRGB(secondaryText)
        self.accent = ThemeRGB(accent)
        self.onAccent = ThemeRGB(onAccent)
        self.calendarColors = chips.map { CalendarChipColors(fill: ThemeRGB($0.0), text: ThemeRGB($0.1)) }
    }

    // Один и тот же цвет EventKit занимает один слот при смене темы.
    private static let reference = CalendarPalette.graphite.light

    func chip(for calendarHex: String) -> CalendarChipColors {
        guard let value = UInt32(calendarHex.dropFirst(), radix: 16) else { return self[.personal] }
        let source = ThemeRGB(value)
        let closest = CalendarColorSlot.allCases.min {
            source.squaredDistance(to: Self.reference[$0].fill) < source.squaredDistance(to: Self.reference[$1].fill)
        }
        return self[closest ?? .personal]
    }

    subscript(slot: CalendarColorSlot) -> CalendarChipColors {
        calendarColors[slot.rawValue]
    }
}

enum CalendarPalette: String, CaseIterable, Identifiable {
    case graphite, sand, sage, night, sakura, ocean
    case lavender, clay, frost, pine, plum, honey

    var id: Self { self }
    var light: PaletteColors { variants.light }
    var dark: PaletteColors { variants.dark }

    func colors(for scheme: ColorScheme) -> PaletteColors {
        scheme == .dark ? dark : light
    }

    private var variants: (light: PaletteColors, dark: PaletteColors) {
        switch self {
        case .graphite:
            return (light: PaletteColors(
                0xF5F5F6, 0xFFFFFF, 0x252831, 0x535865, 0x494F60, 0xFFFFFF, [
                    (0xBBC9DF, 0x252831), (0xEBCBB3, 0x252831), (0xBBD2BD, 0x252831), (0xDBBFD0, 0x252831),
                    (0xD0C6E2, 0x252831), (0xE8D8AA, 0x252831), (0xB9D2D3, 0x252831), (0xCBCBD4, 0x252831)
                ]),
                    dark: PaletteColors(
                0x202126, 0x292B31, 0xF0F0F3, 0xC1C3CD, 0xC4C9DB, 0x242637, [
                    (0x444851, 0xBBC9DF), (0x4F4846, 0xEBCBB3), (0x444A49, 0xBBD2BD), (0x4B454D, 0xDBBFD0),
                    (0x484751, 0xD0C6E2), (0x4E4B44, 0xE8D8AA), (0x434A4E, 0xB9D2D3), (0x47484E, 0xCBCBD4)
                ]))
        case .sand:
            return (light: PaletteColors(
                0xF9F4E9, 0xFFFBF4, 0x392F28, 0x6E5C4D, 0x8B572B, 0xFFFFFF, [
                    (0xC0D6D8, 0x392F28), (0xF0C696, 0x392F28), (0xCFDAAD, 0x392F28), (0xE7BFB2, 0x392F28),
                    (0xD7BFD8, 0x392F28), (0xF0D698, 0x392F28), (0xB8D5C4, 0x392F28), (0xD9C7B0, 0x392F28)
                ]),
                    dark: PaletteColors(
                0x29231E, 0x352E26, 0xFBEFDD, 0xD3C1AC, 0xE8BD85, 0x382716, [
                    (0x4C4C49, 0xC0D6D8), (0x57483A, 0xF0C696), (0x4F4D3F, 0xCFDAAD), (0x554740, 0xE7BFB2),
                    (0x514749, 0xD7BFD8), (0x574C3A, 0xF0D698), (0x4A4C44, 0xB8D5C4), (0x514940, 0xD9C7B0)
                ]))
        case .sage:
            return (light: PaletteColors(
                0xF0F5ED, 0xFBFDF7, 0x253C2B, 0x52664F, 0x466745, 0xFFFFFF, [
                    (0xBAD6DB, 0x253C2B), (0xE8C9AA, 0x253C2B), (0xBBD6AF, 0x253C2B), (0xE7C5CB, 0x253C2B),
                    (0xD3C9DF, 0x253C2B), (0xE8DDA7, 0x253C2B), (0xADD8C8, 0x253C2B), (0xC4CFC0, 0x253C2B)
                ]),
                    dark: PaletteColors(
                0x1A271F, 0x26362A, 0xEAF2DF, 0xBCCDB7, 0xBFD8A7, 0x253825, [
                    (0x3F4F4A, 0xBAD6DB), (0x494C3F, 0xE8C9AA), (0x3F4F40, 0xBBD6AF), (0x494B47, 0xE7C5CB),
                    (0x454C4B, 0xD3C9DF), (0x49513E, 0xE8DDA7), (0x3C5046, 0xADD8C8), (0x414E44, 0xC4CFC0)
                ]))
        case .night:
            return (light: PaletteColors(
                0xF2F2FC, 0xFCFCFF, 0x25273F, 0x585B78, 0x50548E, 0xFFFFFF, [
                    (0xB6C9EB, 0x25273F), (0xEBBEAE, 0x25273F), (0xAFD1C3, 0x25273F), (0xDEBCDA, 0x25273F),
                    (0xC4BEE8, 0x25273F), (0xE6D39E, 0x25273F), (0xB3D5DC, 0x25273F), (0xC3C2D5, 0x25273F)
                ]),
                    dark: PaletteColors(
                0x1C1C31, 0x282941, 0xF0EDFF, 0xC4C2DD, 0xBDC0FF, 0x292944, [
                    (0x3F445C, 0xB6C9EB), (0x4C414E, 0xEBBEAE), (0x3E4653, 0xAFD1C3), (0x494158, 0xDEBCDA),
                    (0x43415B, 0xC4BEE8), (0x4A464A, 0xE6D39E), (0x3F4758, 0xB3D5DC), (0x424257, 0xC3C2D5)
                ]))
        case .sakura:
            return (light: PaletteColors(
                0xFCF3F5, 0xFFFAFB, 0x482F3B, 0x795766, 0x99476C, 0xFFFFFF, [
                    (0xC2D0E6, 0x482F3B), (0xF1CAB9, 0x482F3B), (0xC3D7BD, 0x482F3B), (0xEABACE, 0x482F3B),
                    (0xD6BFE2, 0x482F3B), (0xEFDAAB, 0x482F3B), (0xBEDAD4, 0x482F3B), (0xDBC7CE, 0x482F3B)
                ]),
                    dark: PaletteColors(
                0x2D2029, 0x3B2A35, 0xFCE9EF, 0xD9B9C8, 0xEFB4CB, 0x472736, [
                    (0x4F4854, 0xC2D0E6), (0x5A474A, 0xF1CAB9), (0x504A4B, 0xC3D7BD), (0x58434F, 0xEABACE),
                    (0x544554, 0xD6BFE2), (0x5A4B47, 0xEFDAAB), (0x4E4B50, 0xBEDAD4), (0x55464F, 0xDBC7CE)
                ]))
        case .ocean:
            return (light: PaletteColors(
                0xF5F8F7, 0xFFFFFF, 0x142D34, 0x50666C, 0x006B66, 0xFFFFFF, [
                    (0xC6E3F5, 0x204E6A), (0xF7D6BE, 0x744025), (0xCCE9D7, 0x24583D), (0xEFD7E4, 0x703957),
                    (0xD5CCED, 0x142D34), (0xF1DFA7, 0x142D34), (0xBCE5DF, 0x142D34), (0xCDD9DC, 0x142D34)
                ]),
                    dark: PaletteColors(
                0x101F24, 0x192C32, 0xEDF6F4, 0xA6BDC1, 0x94E2D3, 0x103731, [
                    (0x274755, 0xC7EAFB), (0x543D32, 0xFFDBBE), (0x29463A, 0xBDEBD1), (0x4B3747, 0xF2D5EC),
                    (0x3D4752, 0xD5CCED), (0x444B42, 0xF1DFA7), (0x384D4F, 0xBCE5DF), (0x3B4A4E, 0xCDD9DC)
                ]))
        case .lavender:
            return (light: PaletteColors(
                0xF6F2FB, 0xFDFAFF, 0x352B46, 0x625374, 0x644384, 0xFFFFFF, [
                    (0xC2D1F0, 0x352B46), (0xF2CDBB, 0x352B46), (0xC6DBC5, 0x352B46), (0xE8C0D8, 0x352B46),
                    (0xD6C1EC, 0x352B46), (0xF3DEAE, 0x352B46), (0xBCE0D9, 0x352B46), (0xD7CCDF, 0x352B46)
                ]),
                    dark: PaletteColors(
                0x241D30, 0x31263F, 0xF5EEFE, 0xD3C4E4, 0xD3B6F4, 0x321E4B, [
                    (0x4A435D, 0xC2D1F0), (0x524254, 0xF2CDBB), (0x4A4556, 0xC6DBC5), (0x504059, 0xE8C0D8),
                    (0x4D405C, 0xD6C1EC), (0x524552, 0xF3DEAE), (0x494659, 0xBCE0D9), (0x4D425A, 0xD7CCDF)
                ]))
        case .clay:
            return (light: PaletteColors(
                0xFBF1EB, 0xFFFAF6, 0x402E29, 0x6F5148, 0x963F2E, 0xFFFFFF, [
                    (0xBED1DA, 0x402E29), (0xEFB99D, 0x402E29), (0xC5D5B8, 0x402E29), (0xE8B9BD, 0x402E29),
                    (0xD7C1D9, 0x402E29), (0xF1D59A, 0x402E29), (0xBBD8CB, 0x402E29), (0xE0C5B8, 0x402E29)
                ]),
                    dark: PaletteColors(
                0x2C211E, 0x3B2C27, 0xFCEDDF, 0xDBBFB1, 0xF2A98D, 0x44271D, [
                    (0x514845, 0xBED1DA), (0x5A443B, 0xEFB99D), (0x524940, 0xC5D5B8), (0x584440, 0xE8B9BD),
                    (0x564545, 0xD7C1D9), (0x5A493B, 0xF1D59A), (0x514943, 0xBBD8CB), (0x574640, 0xE0C5B8)
                ]))
        case .frost:
            return (light: PaletteColors(
                0xEEF5FA, 0xF8FCFF, 0x253746, 0x495E6E, 0x2F5E84, 0xFFFFFF, [
                    (0xB9D4F3, 0x253746), (0xEDC9B6, 0x253746), (0xBBDBCE, 0x253746), (0xEDC6D5, 0x253746),
                    (0xD0C9EB, 0x253746), (0xE9D9AF, 0x253746), (0xB9DDE5, 0x253746), (0xC5D4DE, 0x253746)
                ]),
                    dark: PaletteColors(
                0x172531, 0x223544, 0xE8F4FD, 0xB3CADA, 0xA1D1F3, 0x1B354B, [
                    (0x3C5062, 0xB9D4F3), (0x454E57, 0xEDC9B6), (0x3C515B, 0xBBDBCE), (0x454E5D, 0xEDC6D5),
                    (0x404E60, 0xD0C9EB), (0x445156, 0xE9D9AF), (0x3C525F, 0xB9DDE5), (0x3E505E, 0xC5D4DE)
                ]))
        case .pine:
            return (light: PaletteColors(
                0xEDF5F0, 0xF7FCF9, 0x203831, 0x47665A, 0x2D654F, 0xFFFFFF, [
                    (0xB5D3E5, 0x203831), (0xEECBAC, 0x203831), (0xB9D6B1, 0x203831), (0xE3BEC8, 0x203831),
                    (0xD5C5E3, 0x203831), (0xECDFA6, 0x203831), (0xA9DACC, 0x203831), (0xC6D6CC, 0x203831)
                ]),
                    dark: PaletteColors(
                0x162A24, 0x213A32, 0xE7F6EF, 0xB4D3C5, 0x9DDABD, 0x1B3D2F, [
                    (0x3A5450, 0xB5D3E5), (0x445347, 0xEECBAC), (0x3B5548, 0xB9D6B1), (0x42504C, 0xE3BEC8),
                    (0x405250, 0xD5C5E3), (0x445646, 0xECDFA6), (0x38554C, 0xA9DACC), (0x3D554C, 0xC6D6CC)
                ]))
        case .plum:
            return (light: PaletteColors(
                0xF9F0F7, 0xFFF9FD, 0x40293D, 0x70516B, 0x823B70, 0xFFFFFF, [
                    (0xBFD0E8, 0x40293D), (0xF0C7AE, 0x40293D), (0xC6D8BF, 0x40293D), (0xEAB8D1, 0x40293D),
                    (0xD3BCE9, 0x40293D), (0xE9D6AB, 0x40293D), (0xBDDBD7, 0x40293D), (0xDBC4D7, 0x40293D)
                ]),
                    dark: PaletteColors(
                0x2C1C2A, 0x3C273B, 0xF9E8F4, 0xDCBDDB, 0xEAB0D9, 0x44213D, [
                    (0x524458, 0xBFD0E8), (0x5B424F, 0xF0C7AE), (0x534551, 0xC6D8BF), (0x5A4054, 0xEAB8D1),
                    (0x564059, 0xD3BCE9), (0x59454E, 0xE9D6AB), (0x524656, 0xBDDBD7), (0x574256, 0xDBC4D7)
                ]))
        case .honey:
            return (light: PaletteColors(
                0xFAF5E6, 0xFFFDF3, 0x3E3423, 0x665739, 0x75540D, 0xFFFFFF, [
                    (0xBFD2E0, 0x3E3423), (0xEEC59E, 0x3E3423), (0xC9D8AF, 0x3E3423), (0xE5BDC1, 0x3E3423),
                    (0xD6C3DF, 0x3E3423), (0xF4D687, 0x3E3423), (0xB9DACE, 0x3E3423), (0xDDCCAC, 0x3E3423)
                ]),
                    dark: PaletteColors(
                0x292317, 0x39301E, 0xF7EDCE, 0xD6C69E, 0xF1CD77, 0x3A2B0C, [
                    (0x504C3F, 0xBFD2E0), (0x584934, 0xEEC59E), (0x514D37, 0xC9D8AF), (0x56483A, 0xE5BDC1),
                    (0x54493F, 0xD6C3DF), (0x594C30, 0xF4D687), (0x4F4D3C, 0xB9DACE), (0x554B36, 0xDDCCAC)
                ]))
        }
    }
}
