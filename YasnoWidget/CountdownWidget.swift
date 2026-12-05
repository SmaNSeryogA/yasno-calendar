import EventKit
import SwiftUI
import WidgetKit

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: CountdownStore.widgetKind, provider: CountdownProvider()) { entry in
            CountdownWidgetContent(entry: entry)
                .containerBackground(for: .widget) {
                    if let first = entry.cards.first {
                        CalendarStyle.color(first.metadata.color.rawValue).opacity(0.18)
                    } else {
                        Color(uiColor: .systemBackground)
                    }
                }
        }
        .configurationDisplayName("Отсчёт")
        .description("Сколько дней осталось до ближайших важных дат.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct CountdownEntry: TimelineEntry {
    let date: Date
    let cards: [CountdownOccurrence]
    var message: String? = nil
}

private struct CountdownProvider: TimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry {
        let now = Date()
        let date = Calendar.current.date(byAdding: .day, value: 12, to: now)!
        let card = CountdownOccurrence(title: "Отпуск", date: date,
                                       metadata: CountdownMetadata(id: UUID(), emoji: "🌴", color: .sage))
        return CountdownEntry(date: now, cards: [card])
    }

    func getSnapshot(in context: Context, completion: @escaping (CountdownEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { completion(await entries(limit: context.family == .systemMedium ? 3 : 1)[0]) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEntry>) -> Void) {
        Task {
            let timeline = await entries(limit: context.family == .systemMedium ? 3 : 1)
            let refresh = min(timeline[1].date, timeline[0].date.addingTimeInterval(900))
            completion(Timeline(entries: timeline, policy: .after(refresh)))
        }
    }

    private func entries(limit: Int) async -> [CountdownEntry] {
        let now = Date()
        let calendar = Calendar.current
        let dates = [now, calendar.dateInterval(of: .day, for: now)!.end]
        do {
            let events = try await CountdownStore.shared.occurrences(at: now, widgetLimit: limit)
            return dates.map { date in
                let cards = CountdownOccurrence.cards(from: events, at: date, calendar: calendar).upcoming
                return CountdownEntry(date: date, cards: Array(cards.prefix(limit)))
            }
        } catch {
            return dates.map { CountdownEntry(date: $0, cards: [], message: "Откройте «Отсчёты» в Ясно и разрешите доступ к календарям.") }
        }
    }
}

private struct CountdownWidgetContent: View {
    let entry: CountdownEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let card = entry.cards.first {
                switch family {
                case .accessoryRectangular:
                    Text("\(card.heading) · \(card.label(at: entry.date, compact: true))")
                        .font(.headline).lineLimit(2)
                case .systemMedium:
                    Text("Ближайшие даты").font(.headline)
                    ForEach(entry.cards) { row in
                        HStack {
                            Text("\(row.metadata.emoji) \(row.heading)").lineLimit(1)
                            Spacer(minLength: 4)
                            Text(row.label(at: entry.date)).fontWeight(.semibold)
                        }
                        .font(.subheadline)
                    }
                default:
                    Text(card.metadata.emoji).font(.title)
                    Text(card.heading).font(.headline).lineLimit(2)
                    Text(card.label(at: entry.date)).font(.title.bold()).minimumScaleFactor(0.65)
                }
            } else {
                Text(entry.message ?? "Предстоящих дат нет").font(.subheadline)
            }
        }
        .monospacedDigit()
        .privacySensitive()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
