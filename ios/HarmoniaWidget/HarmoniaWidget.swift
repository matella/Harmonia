import AppIntents
import HarmoniaCore
import SwiftUI
import WidgetKit

// MARK: - Configuration (App Intents, iOS 17+)

enum CounterChoice: String, AppEnum {
    case app
    case days
    case calendar

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Counter"
    static let caseDisplayRepresentations: [CounterChoice: DisplayRepresentation] = [
        .app: "Use the app setting",
        .days: "Total days",
        .calendar: "Years and months",
    ]

    var mode: CounterMode? {
        switch self {
        case .app: return nil
        case .days: return .days
        case .calendar: return .calendar
        }
    }
}

struct HarmoniaWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Harmonia"
    static let description = IntentDescription("Choose how your time together is shown.")

    @Parameter(title: "Counter", default: .app)
    var counter: CounterChoice

    /// Only takes effect when Harmonia's widget privacy is set to “Everything”.
    @Parameter(title: "Show name and next date", default: true)
    var showDetails: Bool
}

struct HarmoniaCountdownIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Next date countdown"
    static let description = IntentDescription("Choose whether the date title and countdown are shown.")

    /// Only takes effect when Harmonia's widget privacy is set to “Everything”.
    @Parameter(title: "Show date title and countdown", default: true)
    var showDetails: Bool
}

// MARK: - Timeline

struct HarmoniaEntry: TimelineEntry {
    let date: Date
    let content: GlanceContent
    let detailsAllowed: Bool
}

private enum PreviewSample {
    static func counter(counterMode: CounterMode = .days, showDetails: Bool = true) -> GlanceContent {
        let today = LocalDate.today(in: .current)
        return .counter(CounterContent(
            totalDays: 856,
            calendar: CalendarDuration(years: 2, months: 4, days: 4),
            counterMode: counterMode,
            showBrand: true,
            name: nil,
            next: showDetails ? NextDate(title: String(localized: "Anniversary"), date: today.addingDays(14), daysUntil: 14) : nil,
            today: today,
            accent: .berry
        ))
    }
}

/// Builds one entry now and one at each of the next seven local midnights, computed from
/// the stored start date — so the count is right even if WidgetKit reloads late.
struct HarmoniaProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HarmoniaEntry {
        HarmoniaEntry(date: .now, content: .placeholder, detailsAllowed: false)
    }

    func snapshot(for configuration: HarmoniaWidgetIntent, in context: Context) async -> HarmoniaEntry {
        let snapshot = WidgetSnapshot.load()
        if context.isPreview && (snapshot == nil || snapshot?.ready == false) {
            return HarmoniaEntry(
                date: .now,
                content: PreviewSample.counter(counterMode: configuration.counter.mode ?? .days, showDetails: configuration.showDetails),
                detailsAllowed: configuration.showDetails
            )
        }
        return entry(at: .now, configuration: configuration, snapshot: snapshot)
    }

    func timeline(for configuration: HarmoniaWidgetIntent, in context: Context) async -> Timeline<HarmoniaEntry> {
        let snapshot = WidgetSnapshot.load()
        let dates = Glance.timelineDates(for: snapshot, days: 7)
        let entries = dates.map { entry(at: $0, configuration: configuration, snapshot: snapshot) }
        return Timeline(entries: entries, policy: .after(dates.last ?? .now.addingTimeInterval(86_400)))
    }

    private func entry(at date: Date, configuration: HarmoniaWidgetIntent, snapshot: WidgetSnapshot?) -> HarmoniaEntry {
        let config = GlanceConfig(counterMode: configuration.counter.mode, showDetails: configuration.showDetails)
        let detailsAllowed = snapshot?.privacy == .normal && configuration.showDetails
        return HarmoniaEntry(date: date, content: Glance.resolve(snapshot, at: date, config: config), detailsAllowed: detailsAllowed)
    }
}

struct HarmoniaCountdownProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HarmoniaEntry {
        HarmoniaEntry(date: .now, content: .placeholder, detailsAllowed: false)
    }

    func snapshot(for configuration: HarmoniaCountdownIntent, in context: Context) async -> HarmoniaEntry {
        let snapshot = WidgetSnapshot.load()
        if context.isPreview && (snapshot == nil || snapshot?.ready == false) {
            return HarmoniaEntry(
                date: .now,
                content: PreviewSample.counter(showDetails: configuration.showDetails),
                detailsAllowed: configuration.showDetails
            )
        }
        return entry(at: .now, configuration: configuration, snapshot: snapshot)
    }

    func timeline(for configuration: HarmoniaCountdownIntent, in context: Context) async -> Timeline<HarmoniaEntry> {
        let snapshot = WidgetSnapshot.load()
        let dates = Glance.timelineDates(for: snapshot, days: 7)
        let entries = dates.map { entry(at: $0, configuration: configuration, snapshot: snapshot) }
        return Timeline(entries: entries, policy: .after(dates.last ?? .now.addingTimeInterval(86_400)))
    }

    private func entry(at date: Date, configuration: HarmoniaCountdownIntent, snapshot: WidgetSnapshot?) -> HarmoniaEntry {
        let config = GlanceConfig(counterMode: .days, showDetails: configuration.showDetails)
        let detailsAllowed = snapshot?.privacy == .normal && configuration.showDetails
        return HarmoniaEntry(date: date, content: Glance.resolve(snapshot, at: date, config: config), detailsAllowed: detailsAllowed)
    }
}

// MARK: - Widgets

struct HarmoniaHomeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "HarmoniaHomeWidget", intent: HarmoniaWidgetIntent.self, provider: HarmoniaProvider()) { entry in
            HarmoniaWidgetView(entry: entry)
                .containerBackground(for: .widget) { HarmoniaPalette.surface }
        }
        .configurationDisplayName("Harmonia")
        .description("Your time together and next upcoming date.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct HarmoniaCountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "HarmoniaCountdownWidget", intent: HarmoniaCountdownIntent.self, provider: HarmoniaCountdownProvider()) { entry in
            HarmoniaCountdownWidgetView(entry: entry)
                .containerBackground(for: .widget) { HarmoniaPalette.surface }
        }
        .configurationDisplayName("Next date countdown")
        .description("Countdown to your next upcoming date.")
        .supportedFamilies([.systemSmall])
    }
}

struct HarmoniaLockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "HarmoniaLockScreenWidget", intent: HarmoniaWidgetIntent.self, provider: HarmoniaProvider()) { entry in
            HarmoniaAccessoryView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Days together")
        .description("A quiet day count for your Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct HarmoniaWidgetBundle: WidgetBundle {
    var body: some Widget {
        HarmoniaHomeWidget()
        HarmoniaCountdownWidget()
        HarmoniaLockScreenWidget()
    }
}
