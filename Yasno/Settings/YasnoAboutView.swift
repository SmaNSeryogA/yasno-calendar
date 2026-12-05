import EventKit
import SwiftUI

struct YasnoAboutView: View {
    let status: EKAuthorizationStatus
    let hasContainer: Bool
    let writtenAt: Date?
    let issue: String?

    @Environment(\.yasnoColors) private var colors

    var body: some View {
        List {
            Section {
                LabeledContent {
                    Text(version)
                } label: {
                    Text("Версия")
                }
                .listRowBackground(colors.surface.color)
            }
            Section("Диагностика") {
                LabeledContent {
                    Text(accessDescription)
                } label: {
                    Text("Доступ к календарю")
                }
                .listRowBackground(colors.surface.color)
                LabeledContent {
                    if hasContainer {
                        Text("Доступна")
                    } else {
                        Text("Недоступна")
                    }
                } label: {
                    Text("Общая папка")
                }
                .listRowBackground(colors.surface.color)
                LabeledContent {
                    if let writtenAt {
                        Text(writtenAt, format: .dateTime.day().month().year().hour().minute().second())
                    } else {
                        Text("Нет снимка")
                    }
                } label: {
                    Text("Последняя запись")
                }
                .listRowBackground(colors.surface.color)
                if let issue {
                    Text(LocalizedStringKey(issue))
                        .font(.footnote)
                        .listRowBackground(colors.surface.color)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(colors.background.color.ignoresSafeArea())
        .foregroundStyle(colors.text.color)
        .navigationTitle("О приложении")
    }

    private var version: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        guard let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
              build != version else { return version }
        return "\(version) (\(build))"
    }

    private var accessDescription: LocalizedStringKey {
        switch status {
        case .fullAccess: return "Полный доступ"
        case .writeOnly: return "Только запись"
        case .restricted: return "Ограничен системой"
        case .denied: return "Запрещён"
        case .notDetermined: return "Ещё не запрошен"
        @unknown default: return "Неизвестен"
        }
    }
}
