import Foundation

public struct ParsedWhen: Equatable, Sendable {
    public let at: Date
    public let label: String
    public let allDay: Bool
    public let strong: Bool
    public let rest: String
}

public struct ParsedReminder: Equatable, Sendable {
    public let message: String
    public let at: Date?
    public let minutes: Int?
    public let label: String?
    public let needsTime: Bool
}

public struct ParsedEvent: Equatable, Sendable {
    public let title: String
    public let start: Date
    public let end: Date
    public let durationMinutes: Int
    public let allDay: Bool
    public let label: String

    public init(title: String, start: Date, end: Date, durationMinutes: Int, allDay: Bool, label: String) {
        self.title = title
        self.start = start
        self.end = end
        self.durationMinutes = durationMinutes
        self.allDay = allDay
        self.label = label
    }
}

/// Natural-language date, time, reminder, and calendar event parser.
public enum NaturalTimeEngine {
    // 1 = Sunday ... 7 = Saturday (Calendar.Component.weekday)
    private static let weekdays: [String: Int] = [
        "sunday": 1, "sun": 1, "domenica": 1, "dom": 1,
        "monday": 2, "mon": 2, "lunedì": 2, "lunedi": 2, "lun": 2,
        "tuesday": 3, "tue": 3, "tues": 3, "martedì": 3, "martedi": 3, "mar": 3,
        "wednesday": 4, "wed": 4, "mercoledì": 4, "mercoledi": 4, "mer": 4,
        "thursday": 5, "thu": 5, "thur": 5, "thurs": 5, "giovedì": 5, "giovedi": 5, "gio": 5,
        "friday": 6, "fri": 6, "venerdì": 6, "venerdi": 6, "ven": 6,
        "saturday": 7, "sat": 7, "sabato": 7, "sab": 7
    ]

    private static let months: [String: Int] = [
        "jan": 1, "january": 1, "gen": 1, "gennaio": 1,
        "feb": 2, "february": 2, "febbraio": 2,
        "mar": 3, "march": 3, "marzo": 3,
        "apr": 4, "april": 4, "aprile": 4,
        "may": 5, "mag": 5, "maggio": 5,
        "jun": 6, "june": 6, "giu": 6, "giugno": 6,
        "jul": 7, "july": 7, "lug": 7, "luglio": 7,
        "aug": 8, "august": 8, "ago": 8, "agosto": 8,
        "sep": 9, "sept": 9, "september": 9, "set": 9, "sett": 9, "settembre": 9,
        "oct": 10, "october": 10, "ott": 10, "ottobre": 10,
        "nov": 11, "november": 11, "novembre": 11,
        "dec": 12, "december": 12, "dic": 12, "dicembre": 12
    ]

    private static let monthNames = ["Gen", "Feb", "Mar", "Apr", "Mag", "Giu", "Lug", "Ago", "Set", "Ott", "Nov", "Dic"]
    private static let weekdayNames = ["Dom", "Lun", "Mar", "Mer", "Gio", "Ven", "Sab"]

    private static let unitMinutes: [String: Double] = [
        "s": 1.0 / 60.0, "sec": 1.0 / 60.0, "secs": 1.0 / 60.0, "second": 1.0 / 60.0, "seconds": 1.0 / 60.0, "secondo": 1.0 / 60.0, "secondi": 1.0 / 60.0,
        "m": 1, "min": 1, "mins": 1, "minute": 1, "minutes": 1, "minuto": 1, "minuti": 1,
        "h": 60, "hr": 60, "hrs": 60, "hour": 60, "hours": 60, "ora": 60, "ore": 60,
        "d": 1440, "day": 1440, "days": 1440, "g": 1440, "giorno": 1440, "giorni": 1440,
        "w": 10080, "week": 10080, "weeks": 10080, "settimana": 10080, "settimane": 10080
    ]

    private static let weekdayAlt = weekdays.keys.sorted { $0.count > $1.count }.joined(separator: "|")
    private static let monthAlt = months.keys.sorted { $0.count > $1.count }.joined(separator: "|")
    private static let dayWords = "today|tonight|tomorrow|tmr|morgen|oggi|stasera|dopodomani|domani|next\\s+week|prossima\\s+settimana|settimana\\s+prossima|(?:next|prossimo|prossima)\\s+(?:\(weekdayAlt))|\(weekdayAlt)"
    private static let lead = "(?:(?:on|am|il)\\s+)?"

    private static let reminderTrigger = #"^(?:remind\s+me|remind|reminder|reminders|remember|ricordami|ricorda|promemoria|erinner\s+mich|erinnere\s+mich)\b[\s:,]*"#
    private static let eventTrigger = #"^(?:cal|calendar|calendario|event|evento|meeting|riunione|appointment|appuntamento|appt|schedule|termin)\b[\s:,]*"#
    private static let eventNouns: [String: String] = [
        "meeting": "Meeting", "riunione": "Riunione",
        "appointment": "Appuntamento", "appuntamento": "Appuntamento", "appt": "Appuntamento",
        "event": "Evento", "evento": "Evento", "termin": "Termin"
    ]

    private struct PhraseHit {
        let at: Date
        let range: NSRange
        let label: String
        let allDay: Bool
        var floating: Bool
        var hour: Int
        var minute: Int
        let strong: Bool
    }

    public static func isReminderQuery(_ text: String) -> Bool {
        firstMatch(reminderTrigger, in: text.trimmingCharacters(in: .whitespacesAndNewlines)) != nil
    }

    public static func isEventQuery(_ text: String) -> Bool {
        firstMatch(eventTrigger, in: text.trimmingCharacters(in: .whitespacesAndNewlines)) != nil
    }

    public static func parseWhen(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> ParsedWhen? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        guard let first = firstPhrase(text, now: now, calendar: calendar) else { return nil }

        var chosen = first
        var secondHit: PhraseHit? = nil
        if first.allDay || first.floating {
            let masked = blank(text, range: first.range)
            if let second = firstPhrase(masked, now: now, calendar: calendar),
               let merged = mergeDayAndClock(first, second, now: now, calendar: calendar),
               merged.at > now {
                chosen = merged
                secondHit = second
            }
        }

        var rest = blank(text, range: first.range)
        if let s2 = secondHit {
            rest = blank(rest, range: s2.range)
        }
        rest = rest.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return ParsedWhen(at: chosen.at, label: chosen.label, allDay: chosen.allDay, strong: chosen.strong, rest: rest)
    }

    public static func parseReminder(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> ParsedReminder? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trig = firstMatch(reminderTrigger, in: s) else { return nil }
        let body = (s as NSString).substring(from: trig.range.location + trig.range.length)
        guard let when = parseWhen(body, now: now, calendar: calendar) else {
            return ParsedReminder(message: titleCase(tidy(body)), at: nil, minutes: nil, label: nil, needsTime: true)
        }
        let message = titleCase(tidy(when.rest))
        let mins = max(1, Int(ceil(when.at.timeIntervalSince(now) / 60.0)))
        return ParsedReminder(message: message, at: when.at, minutes: mins, label: when.label, needsTime: false)
    }

    public static func parseEvent(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> ParsedEvent? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }

        let trig = firstMatch(eventTrigger, in: s)
        let triggerWord: String
        var body: String
        if let t = trig {
            let matched = (s as NSString).substring(with: t.range)
            triggerWord = matched.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ":,"))).lowercased()
            body = (s as NSString).substring(from: t.range.location + t.range.length)
        } else {
            if isReminderQuery(s) { return nil }
            triggerWord = ""
            body = s
        }

        var durationMinutes = 0
        if let dm = firstMatch(#"\b(?:for|per)\s+(\d+(?:[.,]\d+)?)\s*(minutes|minute|mins|min|minuto|minuti|hours|hour|hrs|hr|ora|ore|m|h)\b"#, in: body) {
            let ns = body as NSString
            let nStr = ns.substring(with: dm.range(at: 1)).replacingOccurrences(of: ",", with: ".")
            let u = ns.substring(with: dm.range(at: 2)).lowercased()
            if let n = Double(nStr), let per = unitMinutes[u], n.isFinite {
                durationMinutes = max(5, Int((n * per).rounded()))
            }
            body = cut(body, range: dm.range)
        }

        let when = parseWhen(body, now: now, calendar: calendar)
        if trig == nil && !(when?.strong ?? false) { return nil }

        let start: Date
        let rest: String
        var allDay = false
        if let w = when {
            start = w.at
            rest = w.rest
            allDay = w.allDay && durationMinutes == 0
        } else {
            var comps = calendar.dateComponents([.year, .month, .day, .hour], from: now)
            comps.minute = 0
            comps.second = 0
            let base = calendar.date(from: comps) ?? now
            start = calendar.date(byAdding: .hour, value: 1, to: base) ?? now.addingTimeInterval(3600)
            rest = body
        }
        if durationMinutes == 0 { durationMinutes = allDay ? 1440 : 60 }

        var title = tidy(rest)
        if let noun = eventNouns[triggerWord],
           firstMatch(#"^(?:with|con|w/|re|about|su|per|für|fuer)\b"#, in: title) != nil {
            title = "\(noun) \(title)"
        }
        title = titleCase(title)
        if title.isEmpty && trig != nil {
            title = eventNouns[triggerWord] ?? "Evento"
        }
        guard !title.isEmpty else { return nil }

        return ParsedEvent(
            title: title,
            start: start,
            end: start.addingTimeInterval(Double(durationMinutes) * 60.0),
            durationMinutes: durationMinutes,
            allDay: allDay,
            label: when?.label ?? labelFor(start, now: now, allDay: false, calendar: calendar)
        )
    }

    public static func formatDuration(_ minutes: Int) -> String {
        let m = max(1, minutes)
        if m < 60 { return "\(m) min" }
        let h = m / 60
        let rest = m % 60
        if m < 1440 { return rest > 0 ? "\(h)h \(rest)m" : "\(h)h" }
        let d = m / 1440
        let hRest = (m % 1440) / 60
        return hRest > 0 ? "\(d)d \(hRest)h" : "\(d)d"
    }

    public static func makeICS(for event: ParsedEvent) -> String {
        let uid = "\(UUID().uuidString)@spotlight.macos"
        let dtstamp = utcBasic(Date())
        let dtStart: String
        let dtEnd: String
        if event.allDay {
            dtStart = "DTSTART;VALUE=DATE:\(dateBasic(event.start))"
            dtEnd = "DTEND;VALUE=DATE:\(dateBasic(event.end))"
        } else {
            dtStart = "DTSTART:\(utcBasic(event.start))"
            dtEnd = "DTEND:\(utcBasic(event.end))"
        }
        let escapedTitle = event.title
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: "\n", with: "\\n")
        return [
            "BEGIN:VCALENDAR",
            "VERSION:2.0",
            "PRODID:-//Spotlight//macOS//EN",
            "BEGIN:VEVENT",
            "UID:\(uid)",
            "DTSTAMP:\(dtstamp)",
            dtStart,
            dtEnd,
            "SUMMARY:\(escapedTitle)",
            "END:VEVENT",
            "END:VCALENDAR"
        ].joined(separator: "\r\n") + "\r\n"
    }

    public static func utcBasic(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return f.string(from: date)
    }

    public static func dateBasic(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd"
        return f.string(from: date)
    }

    // MARK: - Internal matching

    private static func firstPhrase(_ s: String, now: Date, calendar: Calendar) -> PhraseHit? {
        let ns = s as NSString

        // "in 1h30", "in 2 hours and 15 minutes", "tra 2 ore e 15 minuti"
        if let m = firstMatch(#"\b(?:in|tra|fra)\s+(\d+)\s*(?:h|hr|hrs|hour|hours|ora|ore)\s*(?:(?:and|e)\s+)?(\d+)\s*(?:m|min|mins|minute|minutes|minuto|minuti)?\b"#, in: s) {
            let h = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let mins = h * 60 + (Int(ns.substring(with: m.range(at: 2))) ?? 0)
            let at = now.addingTimeInterval(Double(mins) * 60.0)
            return makeHit(at, range: m.range, now: now, allDay: false, weak: false, calendar: calendar)
        }

        // "in 20m", "tra 20m", "fra 3 giorni"
        if let m = firstMatch(#"\b(?:in|tra|fra)\s+(\d+(?:[.,]\d+)?)\s*(seconds|second|secs|sec|secondi|secondo|minutes|minute|mins|min|minuti|minuto|hours|hour|hrs|hr|ore|ora|days|day|giorni|giorno|weeks|week|settimane|settimana|s|m|h|d|g|w)\b"#, in: s) {
            let nStr = ns.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ".")
            let u = ns.substring(with: m.range(at: 2)).lowercased()
            if let n = Double(nStr), let per = unitMinutes[u], n.isFinite {
                let at = now.addingTimeInterval((n * per).rounded() * 60.0)
                return makeHit(at, range: m.range, now: now, allDay: per >= 1440, weak: false, calendar: calendar)
            }
        }

        // "in an hour", "tra un'ora", "tra un minuto"
        if let m = firstMatch(#"\b(?:in|tra|fra)\s+(?:a|an|one|un'|un|una)\s*(minute|minuto|hour|ora|day|giorno|week|settimana)\b"#, in: s) {
            let word = ns.substring(with: m.range(at: 1)).lowercased()
            let mins = unitMinutes[word] ?? 0
            let at = now.addingTimeInterval(mins * 60.0)
            return makeHit(at, range: m.range, now: now, allDay: mins >= 1440, weak: false, calendar: calendar)
        }

        // ISO date: "2026-09-12"
        if let m = firstMatch("\\b\(lead)(\\d{4})-(\\d{2})-(\\d{2})\\b", in: s) {
            let y = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let mo = Int(ns.substring(with: m.range(at: 2))) ?? 0
            let d = Int(ns.substring(with: m.range(at: 3))) ?? 0
            if let hit = dated(s, match: m, now: now, year: y, month: mo, day: d, calendar: calendar) { return hit }
        }

        // Dot date: "24.12.", "25.03.2027"
        if let m = firstMatch("\\b\(lead)(\\d{1,2})\\.(\\d{1,2})\\.(\\d{4}|\\d{2})?(?!\\d)", in: s) {
            let d = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let mo = Int(ns.substring(with: m.range(at: 2))) ?? 0
            let y: Int
            if m.range(at: 3).location != NSNotFound {
                let ys = ns.substring(with: m.range(at: 3))
                y = ys.count == 2 ? 2000 + (Int(ys) ?? 0) : (Int(ys) ?? -1)
            } else {
                y = -1
            }
            if let hit = dated(s, match: m, now: now, year: y, month: mo, day: d, calendar: calendar) { return hit }
        }

        // Month-name date: "25 september", "dec 24 at 6pm"
        let dateMonthPat = "\\b\(lead)(?:(\\d{1,2})(?:st|nd|rd|th)?\\.?\\s+(\(monthAlt))|(\(monthAlt))\\s+(\\d{1,2})(?:st|nd|rd|th)?)(?:\\s+(\\d{4}))?\\b"
        if let m = firstMatch(dateMonthPat, in: s) {
            let mName = (m.range(at: 2).location != NSNotFound ? ns.substring(with: m.range(at: 2)) : ns.substring(with: m.range(at: 3))).lowercased()
            let dStr = m.range(at: 1).location != NSNotFound ? ns.substring(with: m.range(at: 1)) : ns.substring(with: m.range(at: 4))
            let y = m.range(at: 5).location != NSNotFound ? (Int(ns.substring(with: m.range(at: 5))) ?? -1) : -1
            if let mo = months[mName], let d = Int(dStr),
               let hit = dated(s, match: m, now: now, year: y, month: mo, day: d, calendar: calendar) {
                return hit
            }
        }

        // "at noon" / "at midnight" / "a mezzogiorno" / "a mezzanotte"
        if let m = firstMatch("\\b\(lead)(?:(\(dayWords))\\s+)?(?:at|um|a|alle)\\s+(noon|midday|mezzogiorno|midnight|mezzanotte)\\b", in: s) {
            let dayWord = m.range(at: 1).location != NSNotFound ? ns.substring(with: m.range(at: 1)) : nil
            let anchor = dayAnchor(now, word: dayWord, calendar: calendar) ?? calendar.startOfDay(for: now)
            let kw = ns.substring(with: m.range(at: 2)).lowercased()
            let hour = (kw == "midnight" || kw == "mezzanotte") ? 0 : 12
            var at = applyClock(anchor, hour: hour, minute: 0, calendar: calendar)
            if dayWord == nil && at <= now {
                at = calendar.date(byAdding: .day, value: 1, to: at) ?? at
            }
            var hit = makeHit(at, range: m.range, now: now, allDay: false, weak: false, calendar: calendar)
            hit.floating = dayWord == nil
            hit.hour = hour
            hit.minute = 0
            return hit
        }

        // "[tomorrow] at 15:30" / "[domani] alle 15:30"
        if let m = firstMatch("\\b\(lead)(?:(\(dayWords))\\s+)?(?:at|um|alle)\\s+(\\d{1,2})(?::(\\d{2}))?\\s*(am|pm)?\\b", in: s) {
            if let hit = fromClockMatch(s, match: m, now: now, calendar: calendar) { return hit }
        }

        // "tomorrow 15:30"
        if let m = firstMatch("\\b\(lead)(\(dayWords))\\s+(\\d{1,2})(?::(\\d{2}))?\\s*(am|pm)?\\b", in: s) {
            if let hit = fromClockMatch(s, match: m, now: now, calendar: calendar) { return hit }
        }

        // Bare day word
        if let m = firstMatch("\\b\(lead)(\(dayWords))\\b", in: s) {
            let word = ns.substring(with: m.range(at: 1))
            if let anchor = dayAnchor(now, word: word, calendar: calendar) {
                let lower = word.lowercased()
                let tonight = lower == "tonight" || lower == "stasera"
                var at = applyClock(anchor, hour: tonight ? 20 : 9, minute: 0, calendar: calendar)
                if at <= now { at = now.addingTimeInterval(3600) }
                return makeHit(at, range: m.range, now: now, allDay: !tonight, weak: weekdays[lower] != nil, calendar: calendar)
            }
        }

        // Bare clock: "15:30" or "3pm"
        let clockHit = firstMatch(#"\b(\d{1,2}):(\d{2})\s*(am|pm)?\b"#, in: s)
            ?? firstMatch(#"\b(\d{1,2})()\s*(am|pm)\b"#, in: s)
        if let m = clockHit {
            let rawH = Int(ns.substring(with: m.range(at: 1))) ?? 99
            let minStr = ns.substring(with: m.range(at: 2))
            let minute = minStr.isEmpty ? 0 : (Int(minStr) ?? 99)
            let meridiem = m.range(at: 3).location != NSNotFound ? ns.substring(with: m.range(at: 3)).lowercased() : ""
            let hour = normalizeHour(rawH, meridiem: meridiem)
            if hour <= 23 && minute <= 59 {
                let today = calendar.startOfDay(for: now)
                var at = applyClock(today, hour: hour, minute: minute, calendar: calendar)
                if at <= now {
                    if meridiem.isEmpty && hour < 12 {
                        at = applyClock(today, hour: hour + 12, minute: minute, calendar: calendar)
                        if at <= now { at = calendar.date(byAdding: .day, value: 1, to: at) ?? at }
                    } else {
                        at = calendar.date(byAdding: .day, value: 1, to: at) ?? at
                    }
                }
                var hit = makeHit(at, range: m.range, now: now, allDay: false, weak: false, calendar: calendar)
                hit.floating = true
                hit.hour = hour
                hit.minute = minute
                return hit
            }
        }

        // "in 20" / "tra 20" (default minutes)
        if let m = firstMatch(#"\b(?:in|tra|fra)\s+(\d{1,4})\b"#, in: s) {
            let mins = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let at = now.addingTimeInterval(Double(mins) * 60.0)
            return makeHit(at, range: m.range, now: now, allDay: false, weak: false, calendar: calendar)
        }

        return nil
    }

    private static func dated(
        _ text: String,
        match: NSTextCheckingResult,
        now: Date,
        year: Int,
        month: Int,
        day: Int,
        calendar: Calendar
    ) -> PhraseHit? {
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        let end = match.range.location + match.range.length
        let tail = (text as NSString).substring(from: end)
        var clockHour = 9
        var clockMin = 0
        var clockLen = 0
        var hasClock = false
        if let cm = firstMatch(#"^[\s,]*(?:(at|@|um|alle)\s*)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?"#, in: tail) {
            let tns = tail as NSString
            let hasAt = cm.range(at: 1).location != NSNotFound
            let hasMin = cm.range(at: 3).location != NSNotFound
            let meridiem = cm.range(at: 4).location != NSNotFound ? tns.substring(with: cm.range(at: 4)).lowercased() : ""
            if hasAt || hasMin || !meridiem.isEmpty {
                let h = normalizeHour(Int(tns.substring(with: cm.range(at: 2))) ?? 99, meridiem: meridiem)
                let mi = hasMin ? (Int(tns.substring(with: cm.range(at: 3))) ?? 99) : 0
                if h <= 23 && mi <= 59 {
                    clockHour = h
                    clockMin = mi
                    clockLen = cm.range.length
                    hasClock = true
                }
            }
        }

        var comps = DateComponents()
        comps.year = year < 0 ? calendar.component(.year, from: now) : year
        comps.month = month
        comps.day = day
        comps.hour = clockHour
        comps.minute = clockMin
        comps.second = 0
        guard var at = calendar.date(from: comps), calendar.component(.month, from: at) == month else { return nil }
        if year < 0 && at < now {
            comps.year = (comps.year ?? 2026) + 1
            at = calendar.date(from: comps) ?? at
        }
        let fullRange = NSRange(location: match.range.location, length: match.range.length + clockLen)
        return makeHit(at, range: fullRange, now: now, allDay: !hasClock, weak: false, calendar: calendar)
    }

    private static func fromClockMatch(_ text: String, match: NSTextCheckingResult, now: Date, calendar: Calendar) -> PhraseHit? {
        let ns = text as NSString
        let dayWord = match.range(at: 1).location != NSNotFound ? ns.substring(with: match.range(at: 1)) : nil
        let rawHour = Int(ns.substring(with: match.range(at: 2))) ?? 99
        let minute = match.range(at: 3).location != NSNotFound ? (Int(ns.substring(with: match.range(at: 3))) ?? 99) : 0
        let meridiem = match.range(at: 4).location != NSNotFound ? ns.substring(with: match.range(at: 4)).lowercased() : ""
        let hour = normalizeHour(rawHour, meridiem: meridiem)
        guard hour <= 23 && minute <= 59 else { return nil }

        let anchor = dayAnchor(now, word: dayWord, calendar: calendar)
        let lowerDay = (dayWord ?? "").lowercased()
        let explicitDay = anchor != nil && lowerDay != "today" && lowerDay != "tonight"
        let baseDay = anchor ?? calendar.startOfDay(for: now)

        var at = applyClock(baseDay, hour: hour, minute: minute, calendar: calendar)
        if !explicitDay && at <= now {
            if meridiem.isEmpty && rawHour < 12 {
                at = applyClock(baseDay, hour: rawHour + 12, minute: minute, calendar: calendar)
                if at <= now { at = calendar.date(byAdding: .day, value: 1, to: at) ?? at }
            } else {
                at = calendar.date(byAdding: .day, value: 1, to: at) ?? at
            }
        }
        var hit = makeHit(at, range: match.range, now: now, allDay: false, weak: false, calendar: calendar)
        hit.floating = dayWord == nil
        hit.hour = hour
        hit.minute = minute
        return hit
    }

    private static func mergeDayAndClock(_ first: PhraseHit, _ second: PhraseHit, now: Date, calendar: Calendar) -> PhraseHit? {
        let day = first.allDay ? first : (second.allDay ? second : nil)
        let clock = first.floating ? first : (second.floating ? second : nil)
        guard let d = day, let c = clock, d.range != c.range else { return nil }
        let at = applyClock(calendar.startOfDay(for: d.at), hour: c.hour, minute: c.minute, calendar: calendar)
        return PhraseHit(
            at: at,
            range: d.range,
            label: labelFor(at, now: now, allDay: false, calendar: calendar),
            allDay: false,
            floating: false,
            hour: c.hour,
            minute: c.minute,
            strong: d.strong || c.strong
        )
    }

    private static func dayAnchor(_ now: Date, word: String?, calendar: Calendar) -> Date? {
        guard let word else { return nil }
        var w = word.lowercased().replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        if w == "today" || w == "tonight" || w == "oggi" || w == "stasera" { return calendar.startOfDay(for: now) }
        if w == "tomorrow" || w == "tmr" || w == "morgen" || w == "domani" {
            return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
        }
        if w == "dopodomani" {
            return calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now))
        }
        if w == "next week" || w == "prossima settimana" || w == "settimana prossima" {
            return nextWeekday(now, targetWeekday: 2, calendar: calendar)
        }
        if w.hasPrefix("next ") { w = String(w.dropFirst(5)).trimmingCharacters(in: .whitespaces) }
        if w.hasPrefix("prossimo ") { w = String(w.dropFirst(9)).trimmingCharacters(in: .whitespaces) }
        if w.hasPrefix("prossima ") { w = String(w.dropFirst(9)).trimmingCharacters(in: .whitespaces) }
        if let wd = weekdays[w] { return nextWeekday(now, targetWeekday: wd, calendar: calendar) }
        return nil
    }

    private static func nextWeekday(_ now: Date, targetWeekday: Int, calendar: Calendar) -> Date {
        let current = calendar.component(.weekday, from: now)
        var delta = (targetWeekday - current + 7) % 7
        if delta == 0 { delta = 7 }
        return calendar.date(byAdding: .day, value: delta, to: calendar.startOfDay(for: now)) ?? now
    }

    private static func applyClock(_ day: Date, hour: Int, minute: Int, calendar: Calendar) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: day)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return calendar.date(from: comps) ?? day
    }

    private static func normalizeHour(_ hour: Int, meridiem: String) -> Int {
        guard !meridiem.isEmpty else { return hour }
        let h = hour % 12
        return meridiem == "pm" ? h + 12 : h
    }

    private static func labelFor(_ at: Date, now: Date, allDay: Bool, calendar: Calendar) -> String {
        let startAt = calendar.startOfDay(for: at)
        let startNow = calendar.startOfDay(for: now)
        let startTomorrow = calendar.date(byAdding: .day, value: 1, to: startNow)
        let hh = String(format: "%02d", calendar.component(.hour, from: at))
        let mm = String(format: "%02d", calendar.component(.minute, from: at))
        let clock = allDay ? "" : " alle \(hh):\(mm)"
        if startAt == startNow { return "oggi\(clock)" }
        if startAt == startTomorrow { return "domani\(clock)" }
        if at.timeIntervalSince(now) < 7 * 86400 && at >= now {
            let wd = calendar.component(.weekday, from: at) - 1
            return "\(weekdayNames[max(0, min(6, wd))])\(clock)"
        }
        let d = calendar.component(.day, from: at)
        let m = calendar.component(.month, from: at) - 1
        var str = "\(d) \(monthNames[max(0, min(11, m))])"
        if calendar.component(.year, from: at) != calendar.component(.year, from: now) {
            str += " \(calendar.component(.year, from: at))"
        }
        return str + clock
    }

    private static func makeHit(_ at: Date, range: NSRange, now: Date, allDay: Bool, weak: Bool, calendar: Calendar) -> PhraseHit {
        PhraseHit(
            at: at,
            range: range,
            label: labelFor(at, now: now, allDay: allDay, calendar: calendar),
            allDay: allDay,
            floating: false,
            hour: calendar.component(.hour, from: at),
            minute: calendar.component(.minute, from: at),
            strong: !weak
        )
    }

    private static func blank(_ text: String, range: NSRange) -> String {
        let ns = text as NSString
        let prefix = ns.substring(to: range.location)
        let mid = ns.substring(with: range).replacingOccurrences(of: #"\S"#, with: " ", options: .regularExpression)
        let suffix = ns.substring(from: range.location + range.length)
        return prefix + mid + suffix
    }

    private static func cut(_ text: String, range: NSRange) -> String {
        let ns = text as NSString
        let combined = ns.substring(to: range.location) + " " + ns.substring(from: range.location + range.length)
        return combined.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    private static func tidy(_ text: String) -> String {
        var s = text
        s = s.replacingOccurrences(of: #"^(?:to|that|about|for|di|che|per|su|:|-|–|,)\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: #"\s+(?:to|that|about|at|on|for|di|alle|il|per|su)$"#, with: "", options: [.regularExpression, .caseInsensitive])
        s = s.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ":,-")))
        return s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    private static func titleCase(_ text: String) -> String {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = s.first else { return s }
        return String(first).uppercased() + s.dropFirst()
    }

    private static func firstMatch(_ pattern: String, in text: String) -> NSTextCheckingResult? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        return re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length))
    }
}
