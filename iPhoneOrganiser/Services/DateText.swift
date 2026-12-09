//
//  DateText.swift
//  iPhone Organiser
//
//  All date wording in one place, so tests can check it and the UI stays consistent.
//

import Foundation

enum DateText {

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_GB")
        cal.firstWeekday = 2 // Monday
        return cal
    }()

    // MARK: - Wording

    static func dueLabel(for date: Date, now: Date = Date()) -> String {
        let cal = DateText.calendar
        let startOfToday = cal.startOfDay(for: now)
        let startOfDue = cal.startOfDay(for: date)

        if startOfDue < startOfToday {
            let days = cal.dateComponents([.day], from: startOfDue, to: startOfToday).day ?? 0
            if days == 1 { return "Overdue · yesterday" }
            return "Overdue · \(days) days"
        }
        if startOfDue == startOfToday {
            return "Today" + (hasTime(date) ? " · \(timeString(date))" : "")
        }
        let days = cal.dateComponents([.day], from: startOfToday, to: startOfDue).day ?? 0
        if days == 1 {
            return "Tomorrow" + (hasTime(date) ? " · \(timeString(date))" : "")
        }
        if days < 7 {
            return weekdayString(date) + (hasTime(date) ? " · \(timeString(date))" : "")
        }
        return dateString(date)
    }

    static func relativeShort(for date: Date, now: Date = Date()) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "now" }
        if seconds < 3600 { return "\(Int(seconds / 60))m ago" }
        if seconds < 86_400 { return "\(Int(seconds / 3600))h ago" }
        let days = Int(seconds / 86_400)
        if days == 1 { return "yesterday" }
        if days < 7 { return "\(days)d ago" }
        return dateString(date)
    }

    static func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func weekdayString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.setLocalizedDateFormatFromTemplate("EEEE d MMM")
        return formatter.string(from: date)
    }

    static func dateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.setLocalizedDateFormatFromTemplate("d MMM")
        return formatter.string(from: date)
    }

    static func longDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        return formatter.string(from: date)
    }

    static func greeting(for date: Date = Date()) -> String {
        let hour = calendar.component(.hour, from: date)
        if hour < 5 { return "Still up" }
        if hour < 12 { return "Good morning" }
        if hour < 18 { return "Good afternoon" }
        return "Good evening"
    }

    private static func hasTime(_ date: Date) -> Bool {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        return !(comps.hour == 0 && comps.minute == 0)
    }

    // MARK: - Quick add parsing

    /// Understands "today", "tomorrow", "mon", "2026-01-14", "14/01", "17:30".
    static func parseDate(_ input: String, now: Date = Date()) -> Date? {
        let cal = DateText.calendar
        let text = input.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        if text == "today" { return cal.startOfDay(for: now) }
        if text == "tomorrow" { return cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) }
        if text == "next week" { return cal.date(byAdding: .weekOfYear, value: 1, to: cal.startOfDay(for: now)) }

        let weekdays = ["sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7]
        for (key, weekday) in weekdays where text.hasPrefix(key) {
            var date = cal.nextDate(after: now, matching: DateComponents(weekday: weekday), matchingPolicy: .nextTime) ?? now
            date = cal.startOfDay(for: date)
            return date
        }

        // 2026-01-14 or 14/01/2026 or 14/01
        let isoFormatter = DateFormatter()
        isoFormatter.locale = Locale(identifier: "en_GB")
        isoFormatter.dateFormat = "yyyy-MM-dd"
        if let date = isoFormatter.date(from: text) { return date }

        let shortFormatter = DateFormatter()
        shortFormatter.locale = Locale(identifier: "en_GB")
        shortFormatter.dateFormat = "dd/MM/yyyy"
        if let date = shortFormatter.date(from: text) { return date }

        let dayMonthFormatter = DateFormatter()
        dayMonthFormatter.locale = Locale(identifier: "en_GB")
        dayMonthFormatter.dateFormat = "dd/MM"
        if let partial = dayMonthFormatter.date(from: text) {
            let comps = cal.dateComponents([.day, .month], from: partial)
            var year = cal.component(.year, from: now)
            var candidate = cal.date(from: DateComponents(year: year, month: comps.month, day: comps.day))
            if let value = candidate, value < cal.startOfDay(for: now) {
                year += 1
                candidate = cal.date(from: DateComponents(year: year, month: comps.month, day: comps.day))
            }
            return candidate
        }

        // 17:30 → today at 17:30
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "en_GB")
        timeFormatter.dateFormat = "HH:mm"
        if let time = timeFormatter.date(from: text) {
            let comps = cal.dateComponents([.hour, .minute], from: time)
            return cal.date(bySettingHour: comps.hour ?? 9, minute: comps.minute ?? 0, second: 0, of: now)
        }

        let isoDateTime = ISO8601DateFormatter()
        return isoDateTime.date(from: text)
    }
}
