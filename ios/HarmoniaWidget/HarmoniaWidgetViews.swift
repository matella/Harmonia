import HarmoniaCore
import SwiftUI
import UIKit
import WidgetKit

/// Harmonia tokens for WidgetKit (light/dark, Berry/Sage). Keep in sync with src/theme/_tokens.scss.
enum HarmoniaPalette {
    static let surface = dynamic(light: 0xFFFCF8, dark: 0x242023)
    static let surfaceMuted = dynamic(light: 0xF0E7E2, dark: 0x30282D)
    static let ink = dynamic(light: 0x2B2024, dark: 0xF5EEEC)
    static let inkMuted = dynamic(light: 0x6C5E62, dark: 0xC0B0B3)
    static let berry = dynamic(light: 0x6D243B, dark: 0xD18A9A)
    static let berrySoft = dynamic(light: 0xF5E9EB, dark: 0x3A272D)
    static let rose = dynamic(light: 0xC26A77, dark: 0xE0A1AC)
    static let sage = dynamic(light: 0x45594B, dark: 0xA7B49F)
    static let sageSoft = dynamic(light: 0xE7ECE5, dark: 0x2B352D)
    static let sageSecondary = dynamic(light: 0x7D927F, dark: 0xBCCAB4)
    static let line = dynamic(light: 0xE3D8D3, dark: 0x44383E)

    static func primary(for accent: Accent) -> Color { accent == .sage ? sage : berry }
    static func secondary(for accent: Accent) -> Color { accent == .sage ? sageSecondary : rose }
    static func pillBackground(for accent: Accent) -> Color { accent == .sage ? sageSoft : berrySoft }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

/// The two-ring interlocking Harmonia mark drawn natively (matches EmblemComponent & Android).
struct HarmoniaMark: View {
    var size: CGFloat = 18
    var accent: Accent = .berry

    var body: some View {
        let primary = HarmoniaPalette.primary(for: accent)
        let secondary = HarmoniaPalette.secondary(for: accent)
        let stroke = size * 2.6 / 48
        let r = size * 11 / 48
        let offset = size * 5 / 48

        ZStack {
            Circle()
                .stroke(primary, lineWidth: stroke)
                .frame(width: r * 2, height: r * 2)
                .offset(x: -offset)
            Circle()
                .stroke(secondary, lineWidth: stroke)
                .frame(width: r * 2, height: r * 2)
                .offset(x: offset)
            Circle()
                .trim(from: 0.78, to: 1.0)
                .stroke(primary, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .frame(width: r * 2, height: r * 2)
                .offset(x: -offset)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Localized formatting shared by the widget layouts.
enum WidgetText {
    static func days(_ count: Int) -> String {
        count.formatted(.number)
    }

    static func daysTogether(_ count: Int) -> String {
        String(localized: "\(count) days together", comment: "Widget: total days, pluralized via String Catalog")
    }

    static func countLabel(_ count: Int, showBrand: Bool) -> String {
        showBrand ? daysTogether(count) : "\(days(count)) \(dayUnit(count))"
    }

    static func shortDuration(_ d: CalendarDuration) -> String {
        var parts: [String] = []
        if d.years > 0 { parts.append(String(localized: "\(d.years) years")) }
        if d.months > 0 { parts.append(String(localized: "\(d.months) months")) }
        if parts.isEmpty { parts.append(String(localized: "\(d.days) days")) }
        return parts.formatted(.list(type: .and, width: .narrow))
    }

    static func monthDay(_ date: LocalDate) -> String {
        var components = DateComponents()
        components.year = date.year
        components.month = date.month
        components.day = date.day
        components.hour = 12
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        guard let value = calendar.date(from: components) else { return date.description }
        // Format in UTC (where the noon instant was built) so the calendar day never shifts.
        var style = Date.FormatStyle().day().month(.wide)
        style.timeZone = calendar.timeZone
        return value.formatted(style)
    }

    static func inDays(_ count: Int) -> String {
        count == 0 ? String(localized: "Today") : String(localized: "in \(count) days")
    }
}

struct HarmoniaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HarmoniaEntry

    var body: some View {
        switch entry.content {
        case .placeholder:
            PlaceholderView()
                .widgetURL(URL(string: "harmonia://home"))
        case let .counter(c):
            Group {
                if family == .systemMedium { MediumView(c: c) } else { SmallView(c: c) }
            }
            .widgetURL(URL(string: "harmonia://home"))
        }
    }
}

struct HarmoniaCountdownWidgetView: View {
    let entry: HarmoniaEntry

    var body: some View {
        switch entry.content {
        case .placeholder:
            PlaceholderView()
                .widgetURL(URL(string: "harmonia://home"))
        case let .counter(c):
            CountdownView(c: c, detailsAllowed: entry.detailsAllowed)
        }
    }
}

private struct PlaceholderView: View {
    var body: some View {
        VStack(alignment: .leading) {
            HarmoniaMark(size: 22)
            Spacer()
            Text("Open Harmonia to begin")
                .font(.caption)
                .foregroundStyle(HarmoniaPalette.inkMuted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct CounterLines: View {
    let c: CounterContent

    private var showCalendar: Bool {
        c.counterMode == .calendar && (c.calendar.years > 0 || c.calendar.months > 0)
    }

    var body: some View {
        let accent = HarmoniaPalette.primary(for: c.accent)
        VStack(alignment: .leading, spacing: 2) {
            if showCalendar {
                Text(WidgetText.shortDuration(c.calendar))
                    .font(.system(.title2, design: .serif))
                    .foregroundStyle(accent)
                    .minimumScaleFactor(0.6)
                    .lineLimit(2)
                Text(WidgetText.daysTogether(c.totalDays))
                    .font(.caption)
                    .foregroundStyle(HarmoniaPalette.inkMuted)
                    .lineLimit(1)
            } else {
                Text(WidgetText.days(c.totalDays))
                    .font(.system(size: 38, weight: .regular, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text(dayUnit(c.totalDays))
                    .font(.caption)
                    .foregroundStyle(HarmoniaPalette.inkMuted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(WidgetText.countLabel(c.totalDays, showBrand: c.showBrand))
    }
}

private struct SmallView: View {
    let c: CounterContent

    var body: some View {
        VStack(alignment: .leading) {
            if c.showBrand { HarmoniaMark(size: 22, accent: c.accent) }
            Spacer(minLength: 4)
            CounterLines(c: c)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private struct MediumView: View {
    let c: CounterContent

    var body: some View {
        let accent = HarmoniaPalette.primary(for: c.accent)
        let pillBg = HarmoniaPalette.pillBackground(for: c.accent)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if c.showBrand || c.name != nil {
                    HStack(spacing: 6) {
                        if c.showBrand { HarmoniaMark(size: 18, accent: c.accent) }
                        if let name = c.name {
                            Text("You and \(name)")
                                .font(.system(.footnote, design: .serif))
                                .foregroundStyle(HarmoniaPalette.inkMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        } else if c.showBrand {
                            Text("Harmonia")
                                .font(.system(.footnote, design: .serif))
                                .foregroundStyle(HarmoniaPalette.inkMuted)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 2)
                CounterLines(c: c)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let next = c.next {
                Link(destination: URL(string: "harmonia://dates")!) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(next.title ?? String(localized: "Next date"))
                            .font(.caption)
                            .foregroundStyle(HarmoniaPalette.inkMuted)
                            .lineLimit(1)
                        Text(WidgetText.monthDay(next.date))
                            .font(.system(.headline, design: .serif))
                            .foregroundStyle(HarmoniaPalette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(WidgetText.inDays(next.daysUntil))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(pillBg))
                            .lineLimit(1)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(HarmoniaPalette.surfaceMuted))
                }
            }
        }
    }
}

private struct CountdownView: View {
    let c: CounterContent
    let detailsAllowed: Bool

    var body: some View {
        let accent = HarmoniaPalette.primary(for: c.accent)
        let pillBg = HarmoniaPalette.pillBackground(for: c.accent)

        if let next = c.next {
            VStack(alignment: .leading) {
                HStack(spacing: 6) {
                    HarmoniaMark(size: 18, accent: c.accent)
                    Text(next.title ?? String(localized: "Next date"))
                        .font(.caption)
                        .foregroundStyle(HarmoniaPalette.inkMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if next.daysUntil == 0 {
                    Text("Today")
                        .font(.system(.title2, design: .serif))
                        .foregroundStyle(accent)
                        .lineLimit(1)
                    Text(WidgetText.monthDay(next.date))
                        .font(.caption)
                        .foregroundStyle(HarmoniaPalette.inkMuted)
                        .lineLimit(1)
                } else {
                    Text(WidgetText.days(next.daysUntil))
                        .font(.system(size: 36, weight: .regular, design: .serif))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text(dayUnit(next.daysUntil))
                        .font(.caption)
                        .foregroundStyle(HarmoniaPalette.inkMuted)
                    Text(WidgetText.monthDay(next.date))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(pillBg))
                        .lineLimit(1)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetURL(URL(string: "harmonia://dates"))
        } else if detailsAllowed {
            VStack(alignment: .leading) {
                HarmoniaMark(size: 20, accent: c.accent)
                Spacer(minLength: 4)
                Text("No upcoming dates")
                    .font(.caption)
                    .foregroundStyle(HarmoniaPalette.inkMuted)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetURL(URL(string: "harmonia://dates"))
        } else {
            SmallView(c: c)
                .widgetURL(URL(string: "harmonia://home"))
        }
    }
}

/// Lock Screen accessory families (rendered in the system's vibrant/tinted style).
struct HarmoniaAccessoryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HarmoniaEntry

    var body: some View {
        switch (family, entry.content) {
        case (.accessoryCircular, .counter(let c)):
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(WidgetText.days(c.totalDays))
                        .font(.system(.title3, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .monospacedDigit()
                    Text(dayUnit(c.totalDays)).font(.caption2)
                }
                // Keeps four-digit counts inside the circle (the frame is the circle's bounding square).
                .padding(.horizontal, 6)
            }
            .widgetURL(URL(string: "harmonia://home"))
            .accessibilityLabel(WidgetText.countLabel(c.totalDays, showBrand: c.showBrand))
        case (.accessoryRectangular, .counter(let c)):
            let showCalendar = c.counterMode == .calendar && (c.calendar.years > 0 || c.calendar.months > 0)
            VStack(alignment: .leading, spacing: 1) {
                if showCalendar {
                    Text(WidgetText.shortDuration(c.calendar))
                        .font(.system(.headline, design: .serif))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .widgetAccentable()
                    Text(WidgetText.daysTogether(c.totalDays)).font(.caption).lineLimit(1)
                } else if c.showBrand {
                    Text(WidgetText.daysTogether(c.totalDays))
                        .font(.system(.headline, design: .serif))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .widgetAccentable()
                } else {
                    Text(WidgetText.days(c.totalDays))
                        .font(.system(.headline, design: .serif))
                        .monospacedDigit()
                        .lineLimit(1)
                        .widgetAccentable()
                    Text(dayUnit(c.totalDays)).font(.caption)
                }
                if let next = c.next {
                    Text("\(next.title ?? String(localized: "Next date")), \(WidgetText.inDays(next.daysUntil))")
                        .font(.caption2)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(URL(string: "harmonia://home"))
        case (.accessoryInline, .counter(let c)):
            Text(WidgetText.countLabel(c.totalDays, showBrand: c.showBrand))
        case (.accessoryInline, .placeholder):
            Text("Harmonia")
        case (.accessoryRectangular, .placeholder):
            VStack(alignment: .leading, spacing: 1) {
                Text("Harmonia").font(.system(.headline, design: .serif))
                Text("Open Harmonia to begin").font(.caption2).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            // No data (or deleted data): a neutral mark, never stale personal details.
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "circle.circle").font(.title3)
            }
            .accessibilityLabel("Harmonia")
        }
    }
}

/// Singular "day" / "jour" when 1 (and in French, also 0).
private func dayUnit(_ count: Int) -> String {
    let singular = count == 1 || (count == 0 && Locale.current.language.languageCode?.identifier == "fr")
    return singular ? String(localized: "day") : String(localized: "days")
}
