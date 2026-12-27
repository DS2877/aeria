import Foundation
import Observation

/// A programme the user asked to be told about when it starts.
public struct Reminder: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let channelID: String
    public let channelName: String
    public let title: String
    public let start: Date
}

/// Programme reminders. tvOS shows no notification banners, so the app shows
/// its own when one starts (see `ReminderBanner`). `UserDefaults`-backed, like
/// the other small stores; past reminders are dropped on load.
@MainActor
@Observable
public final class ReminderStore {
    public private(set) var items: [Reminder] = []
    /// A player is on screen: it shows due reminders itself, so the shell's
    /// banner (hidden under it) holds back.
    public var playerActive = false
    /// Reminders shown and dealt with — kept out of `due` until they expire.
    private var handled: Set<String> = []
    private let defaults: UserDefaults
    private static let key = "reminders.v1"
    /// How long after its start a reminder is still worth showing.
    static let grace: TimeInterval = 10 * 60

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Reminder].self, from: data) {
            items = saved.filter { $0.start > Date().addingTimeInterval(-Self.grace) }
        }
    }

    public static func id(channelID: CatalogID, start: Date) -> String {
        "\(channelID.rawValue)@\(Int(start.timeIntervalSince1970))"
    }

    public func isSet(channelID: CatalogID, start: Date) -> Bool {
        let id = Self.id(channelID: channelID, start: start)
        return items.contains { $0.id == id }
    }

    /// Adds the reminder, or removes it if it was already set. Returns whether
    /// it is set afterwards.
    @discardableResult
    public func toggle(channelID: CatalogID, channelName: String, title: String, start: Date) -> Bool {
        let id = Self.id(channelID: channelID, start: start)
        if let index = items.firstIndex(where: { $0.id == id }) {
            items.remove(at: index)
            save()
            return false
        }
        guard start > Date() else { return false }
        items.append(Reminder(id: id, channelID: channelID.rawValue, channelName: channelName,
                              title: title, start: start))
        items.sort { $0.start < $1.start }
        save()
        return true
    }

    /// The reminder to show now: starting within the minute, or started in
    /// the last few minutes and not yet dealt with.
    public func due(at now: Date) -> Reminder? {
        items.first {
            !handled.contains($0.id)
                && $0.start <= now.addingTimeInterval(60)
                && $0.start > now.addingTimeInterval(-Self.grace)
        }
    }

    /// Done with: watched or dismissed.
    public func finish(_ reminder: Reminder) {
        handled.insert(reminder.id)
        items.removeAll { $0.id == reminder.id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
