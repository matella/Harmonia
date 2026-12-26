import Foundation

public enum PrivacyMode: String, Sendable { case normal, discreet, minimal }
public enum CounterMode: String, Sendable { case days, calendar }
public enum Accent: String, Sendable { case berry, sage }

public struct UpcomingEntry: Equatable, Sendable {
    public let title: String?
    public let date: LocalDate
}

/// Versioned snapshot written by the app (docs/WIDGET_SNAPSHOT.md). Unknown fields are
/// ignored; an unknown schema version or malformed payload yields nil (placeholder).
public struct WidgetSnapshot: Equatable, Sendable {
    public static let supportedSchemaVersion = 1
    /// App Group shared by the app and its widget extension (and, on the watch, by the
    /// watch app and its complications).
    public static let appGroup = "group.com.matella.harmonia"
    public static let defaultsKey = "snapshot"

    public let ready: Bool
    public let privacy: PrivacyMode
    public let counterMode: CounterMode
    public let startDate: LocalDate?
    public let calendarZone: TimeZone?
    public let displayName: String?
    public let upcoming: [UpcomingEntry]
    public let generatedAt: String?
    public let accent: Accent

    /// Content equality ignoring `generatedAt`, so unchanged writes skip redundant OS reloads.
    public func hasSameContent(as other: WidgetSnapshot?) -> Bool {
        guard let other else { return false }
        return ready == other.ready &&
            privacy == other.privacy &&
            counterMode == other.counterMode &&
            startDate == other.startDate &&
            calendarZone?.identifier == other.calendarZone?.identifier &&
            displayName == other.displayName &&
            upcoming == other.upcoming &&
            accent == other.accent
    }

    private struct Wire: Decodable {
        let schemaVersion: Int
        let generatedAt: String?
        let state: String?
        let privacy: String?
        let counterMode: String?
        let startDate: String?
        let calendarTimeZoneId: String?
        let displayName: String?
        let upcoming: [LossyUpcoming]?
        let accent: String?
    }

    /// Tolerates individual malformed upcoming entries so one bad element never drops the snapshot.
    private struct LossyUpcoming: Decodable {
        let title: String?
        let date: String?

        init(from decoder: Decoder) {
            let container = try? decoder.container(keyedBy: CodingKeys.self)
            title = try? container?.decodeIfPresent(String.self, forKey: .title)
            date = try? container?.decodeIfPresent(String.self, forKey: .date)
        }

        private enum CodingKeys: String, CodingKey { case title, date }
    }

    public static func parse(_ json: String?) -> WidgetSnapshot? {
        guard let data = json?.data(using: .utf8),
              let wire = try? JSONDecoder().decode(Wire.self, from: data),
              wire.schemaVersion == supportedSchemaVersion else { return nil }
        let start = nonEmpty(wire.startDate).flatMap(LocalDate.init(iso:))
        return WidgetSnapshot(
            ready: wire.state == "ready" && start != nil,
            privacy: PrivacyMode(rawValue: wire.privacy ?? "") ?? .minimal,
            counterMode: CounterMode(rawValue: wire.counterMode ?? "") ?? .days,
            startDate: start,
            calendarZone: nonEmpty(wire.calendarTimeZoneId).flatMap(TimeZone.init(identifier:)),
            displayName: nonEmpty(wire.displayName),
            upcoming: (wire.upcoming ?? [])
                .compactMap { u in nonEmpty(u.date).flatMap(LocalDate.init(iso:)).map { UpcomingEntry(title: nonEmpty(u.title), date: $0) } }
                .sorted { $0.date < $1.date },
            generatedAt: nonEmpty(wire.generatedAt),
            accent: Accent(rawValue: wire.accent ?? "") ?? .berry
        )
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// Reads the snapshot stored in the shared App Group container.
    public static func load(defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) -> WidgetSnapshot? {
        parse(defaults?.string(forKey: defaultsKey))
    }

    public static func store(_ json: String, defaults: UserDefaults? = UserDefaults(suiteName: appGroup)) {
        defaults?.set(json, forKey: defaultsKey)
    }
}
