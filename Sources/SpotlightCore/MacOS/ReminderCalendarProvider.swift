import Foundation
import AppKit
import EventKit

/// Creates native macOS Reminders and Calendar events (EventKit with AppleScript/ICS fallback),
/// plus Spotify Jam desktop opener.
public enum ReminderCalendarProvider {
    private static let store = EKEventStore()

    public static func createReminder(title: String, dueDate: Date, completion: @escaping (Result<String, Error>) -> Void) {
        let cleanTitle = title.isEmpty ? "Promemoria" : title
        store.requestFullAccessToReminders { granted, error in
            if granted, let cal = store.defaultCalendarForNewReminders() {
                let reminder = EKReminder(eventStore: store)
                reminder.title = cleanTitle
                reminder.calendar = cal
                reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: dueDate)
                reminder.addAlarm(EKAlarm(absoluteDate: dueDate))
                do {
                    try store.save(reminder, commit: true)
                    DispatchQueue.main.async { completion(.success("Promemoria creato: \(cleanTitle)")) }
                    return
                } catch {
                    // Fall through to AppleScript fallback
                }
            }
            // Fallback via osascript to Reminders.app
            let secondsFromNow = max(60, Int(dueDate.timeIntervalSinceNow))
            let escaped = cleanTitle.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            let script = """
            tell application "Reminders"
                make new reminder with properties {name:"\(escaped)", remind me date:(current date) + \(secondsFromNow)}
            end tell
            """
            let res = ProcessRunner.run(executable: "/usr/bin/osascript", arguments: ["-e", script], timeout: 3.0)
            DispatchQueue.main.async {
                if res.exitCode == 0 {
                    completion(.success("Promemoria creato: \(cleanTitle)"))
                } else {
                    completion(.failure(error ?? NSError(domain: "Spotlight", code: 1, userInfo: [NSLocalizedDescriptionKey: "Abilita l'accesso a Promemoria in Impostazioni di Sistema → Privacy e sicurezza."])))
                }
            }
        }
    }

    public static func createCalendarEvent(_ event: ParsedEvent, completion: @escaping (Result<String, Error>) -> Void) {
        store.requestFullAccessToEvents { granted, _ in
            if granted, let cal = store.defaultCalendarForNewEvents {
                let ekEvent = EKEvent(eventStore: store)
                ekEvent.title = event.title
                ekEvent.startDate = event.start
                ekEvent.endDate = event.end
                ekEvent.isAllDay = event.allDay
                ekEvent.calendar = cal
                do {
                    try store.save(ekEvent, span: .thisEvent, commit: true)
                    DispatchQueue.main.async { completion(.success("Evento aggiunto: \(event.title)")) }
                    return
                } catch {
                    // Fall through to ICS
                }
            }
            // Fallback: write .ics to temp and open in Calendar.app
            let ics = NaturalTimeEngine.makeICS(for: event)
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("spotlight-\(UUID().uuidString).ics")
            do {
                try ics.write(to: tmp, atomically: true, encoding: .utf8)
                DispatchQueue.main.async {
                    NSWorkspace.shared.open(tmp)
                    completion(.success("Evento aperto in Calendario: \(event.title)"))
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    public static func openSpotifyJam(urlString: String) {
        if let url = URL(string: urlString) {
            // Try opening directly in Spotify desktop app if installed, else default handler
            if let spotifyApp = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") {
                NSWorkspace.shared.open([url], withApplicationAt: spotifyApp, configuration: NSWorkspace.OpenConfiguration())
            } else {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
