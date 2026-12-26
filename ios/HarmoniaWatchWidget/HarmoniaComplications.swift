import HarmoniaCore
import SwiftUI
import WidgetKit

/// watchOS complications and Smart Stack widget (WidgetKit, watchOS 10+).
/// Reads the snapshot cached by the watch app; one timeline entry per local day.
struct ComplicationEntry: TimelineEntry {
    let date: Date
    let content: GlanceContent
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: .now, content: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(ComplicationEntry(date: .now, content: Glance.resolve(WidgetSnapshot.load())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let dates = Glance.timelineDates(for: snapshot, days: 7)
        let entries = dates.map { ComplicationEntry(date: $0, content: Glance.resolve(snapshot, at: $0)) }
        completion(Timeline(entries: entries, policy: .after(dates.last ?? .now.addingTimeInterval(86_400))))
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        switch (family, entry.content) {
        case (.accessoryCircular, .counter(let c)):
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(c.totalDays.formatted()).font(.system(.title3, design: .serif)).lineLimit(1).minimumScaleFactor(0.4).monospacedDigit()
                    Text(dayUnit(c.totalDays)).font(.system(size: 9))
                }
                // Keeps four-digit counts inside the circle (the frame is the circle's bounding square).
                .padding(.horizontal, 4)
            }
            .accessibilityLabel(Text(countLabel(c.totalDays, showBrand: c.showBrand)))
        case (.accessoryCorner, .counter(let c)):
            Text(c.totalDays.formatted())
                .font(.system(.title3, design: .serif))
                .widgetLabel { Text(countLabel(c.totalDays, showBrand: c.showBrand)) }
        case (.accessoryRectangular, .counter(let c)):
            let showCalendar = c.counterMode == .calendar && (c.calendar.years > 0 || c.calendar.months > 0)
            VStack(alignment: .leading, spacing: 1) {
                if c.showBrand {
                    Text("Harmonia").font(.system(.caption2, design: .serif)).foregroundStyle(.secondary)
                    if showCalendar {
                        Text(shortDuration(c.calendar))
                            .font(.system(.headline, design: .serif))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .widgetAccentable()
                    } else {
                        Text("\(c.totalDays) days together")
                            .font(.system(.headline, design: .serif))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .widgetAccentable()
                    }
                    if let next = c.next {
                        Text("\(next.title ?? String(localized: "Next date")), \(next.daysUntil == 0 ? String(localized: "today") : String(localized: "in \(next.daysUntil) days"))")
                            .font(.caption2)
                            .lineLimit(1)
                    }
                } else {
                    Text(c.totalDays.formatted()).font(.system(.headline, design: .serif)).monospacedDigit().widgetAccentable()
                    Text(dayUnit(c.totalDays)).font(.caption2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case (.accessoryInline, .counter(let c)):
            Text(countLabel(c.totalDays, showBrand: c.showBrand))
        case (.accessoryInline, .placeholder):
            Text("Harmonia")
        case (.accessoryCorner, .placeholder):
            Text("—")
                .font(.system(.title3, design: .serif))
                .widgetLabel { Text("Harmonia") }
        default:
            // Missing/stale/deleted data: fall back to a small app identifier.
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "circle.circle")
            }
            .accessibilityLabel(Text("Harmonia"))
        }
    }

    private func countLabel(_ count: Int, showBrand: Bool) -> String {
        showBrand ? String(localized: "\(count) days together") : "\(count.formatted()) \(dayUnit(count))"
    }

    private func shortDuration(_ d: CalendarDuration) -> String {
        var parts: [String] = []
        if d.years > 0 { parts.append(String(localized: "\(d.years) years")) }
        if d.months > 0 { parts.append(String(localized: "\(d.months) months")) }
        if parts.isEmpty { parts.append(String(localized: "\(d.days) days")) }
        return parts.formatted(.list(type: .and, width: .narrow))
    }

    private func dayUnit(_ count: Int) -> String {
        let singular = count == 1 || (count == 0 && Locale.current.language.languageCode?.identifier == "fr")
        return singular ? String(localized: "day") : String(localized: "days")
    }
}

@main
struct HarmoniaComplications: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HarmoniaComplication", provider: ComplicationProvider()) { entry in
            ComplicationView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
                .widgetURL(URL(string: "harmonia://home"))
        }
        .configurationDisplayName("Days together")
        .description("Your day count, quietly.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}
