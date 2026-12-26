import HarmoniaCore
import SwiftUI

private let berry = Color(red: 0xD1 / 255, green: 0x8A / 255, blue: 0x9A / 255)
private let sage = Color(red: 0xA7 / 255, green: 0xB4 / 255, blue: 0x9F / 255)
private let inkMuted = Color(red: 0xC0 / 255, green: 0xB0 / 255, blue: 0xB3 / 255)

/// Glanceable watch screen. Editing stays on the iPhone; Handoff offers to continue there.
struct WatchContentView: View {
    @ObservedObject var model: WatchModel

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                if showBrand {
                    Text(headerTitle)
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(inkMuted)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                switch model.content {
                case .placeholder:
                    Text("Open Harmonia on your iPhone to begin.")
                        .multilineTextAlignment(.center)
                case let .counter(c):
                    let accent = c.accent == .sage ? sage : berry
                    let showCalendar = c.counterMode == .calendar && (c.calendar.years > 0 || c.calendar.months > 0)
                    if showCalendar {
                        Text(duration(c.calendar, totalDays: c.totalDays))
                            .font(.system(.title3, design: .serif))
                            .foregroundStyle(accent)
                            .multilineTextAlignment(.center)
                        Text("\(c.totalDays) days together")
                            .font(.footnote)
                    } else {
                        Text(c.totalDays.formatted())
                            .font(.system(.title2, design: .serif))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                            .multilineTextAlignment(.center)
                        Text(dayUnit(c.totalDays))
                            .font(.footnote)
                    }
                    if let next = c.next {
                        Text("\(next.title ?? String(localized: "Next date")), \(next.daysUntil == 0 ? String(localized: "today") : String(localized: "in \(next.daysUntil) days"))")
                            .font(.footnote)
                            .foregroundStyle(inkMuted)
                            .multilineTextAlignment(.center)
                    }
                }
                if showBrand {
                    Text("Edit dates in Harmonia on your iPhone.")
                        .font(.caption2)
                        .foregroundStyle(inkMuted)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 6)
        }
        // Handoff: avoid leaking app name when privacy is Minimal.
        .userActivity("com.matella.harmonia.open") { activity in
            activity.isEligibleForHandoff = showBrand
            activity.title = showBrand ? "Harmonia" : ""
        }
    }

    private var showBrand: Bool {
        if case let .counter(c) = model.content { return c.showBrand }
        return true
    }

    private var headerTitle: String {
        if case let .counter(c) = model.content, let name = c.name {
            return String(localized: "You and \(name)")
        }
        return "Harmonia"
    }

    private func dayUnit(_ count: Int) -> String {
        let singular = count == 1 || (count == 0 && Locale.current.language.languageCode?.identifier == "fr")
        return singular ? String(localized: "day") : String(localized: "days")
    }

    private func duration(_ d: CalendarDuration, totalDays: Int) -> String {
        if totalDays == 0 { return String(localized: "Your first day together") }
        var parts: [String] = []
        if d.years > 0 { parts.append(String(localized: "\(d.years) years")) }
        if d.months > 0 { parts.append(String(localized: "\(d.months) months")) }
        if d.days > 0 { parts.append(String(localized: "\(d.days) days")) }
        return parts.formatted(.list(type: .and, width: .narrow))
    }
}
