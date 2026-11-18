import Foundation
import UserNotifications

/// Optional local reminders. Asking for notification access is confined to the
/// explicit settings toggle; restoring or scheduling a journey never prompts.
@MainActor
final class ArrivalNotifications {
    static let shared = ArrivalNotifications()
    static let preferenceKey = "arrivalRemindersEnabled"
    private static let requestID = "kanshan-arrival"

    private let center: UNUserNotificationCenter
    private let defaults: UserDefaults
    private var preferenceGeneration = UUID()
    private var scheduleGeneration = UUID()
    private var schedulingTask: Task<Void, Never>?
    private var targetJourney: Journey?
    private var targetDestinationName = ""

    private init(center: UNUserNotificationCenter = .current(), defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
    }

    /// Returns the actual enabled state, including the user's system permission.
    /// Only call this with `true` following a deliberate enable action.
    func setEnabled(_ enabled: Bool) async throws -> Bool {
        preferenceGeneration = UUID()
        let generation = preferenceGeneration
        guard enabled else {
            defaults.set(false, forKey: Self.preferenceKey)
            cancelAll()
            return false
        }

        do {
            var settings = await center.notificationSettings()
            guard !Task.isCancelled, generation == preferenceGeneration else {
                return defaults.bool(forKey: Self.preferenceKey)
            }
            if settings.authorizationStatus == .notDetermined {
                let granted = try await center.requestAuthorization(options: [.alert, .sound])
                guard !Task.isCancelled, generation == preferenceGeneration else {
                    return defaults.bool(forKey: Self.preferenceKey)
                }
                guard granted else {
                    defaults.set(false, forKey: Self.preferenceKey)
                    cancelAll()
                    return false
                }
                settings = await center.notificationSettings()
            }
            guard !Task.isCancelled, generation == preferenceGeneration else {
                return defaults.bool(forKey: Self.preferenceKey)
            }
            let authorized = Self.canDeliver(with: settings)
            defaults.set(authorized, forKey: Self.preferenceKey)
            if !authorized { cancelAll() }
            return authorized
        } catch {
            guard !Task.isCancelled, generation == preferenceGeneration else {
                return defaults.bool(forKey: Self.preferenceKey)
            }
            defaults.set(false, forKey: Self.preferenceKey)
            cancelAll()
            throw error
        }
    }

    /// Checks an already-enabled preference without ever presenting a prompt.
    /// This also keeps the switch honest if permission was revoked in Settings.
    func refreshAuthorization() async {
        guard defaults.bool(forKey: Self.preferenceKey) else { return }
        let generation = preferenceGeneration
        let settings = await center.notificationSettings()
        guard !Task.isCancelled, generation == preferenceGeneration,
              defaults.bool(forKey: Self.preferenceKey) else { return }
        if !Self.canDeliver(with: settings) {
            defaults.set(false, forKey: Self.preferenceKey)
            cancelAll()
        }
    }

    /// Starts a fresh demo without changing iOS's system-level permission.
    /// Pending authorization responses cannot restore the old preference.
    func resetForDemo() {
        preferenceGeneration = UUID()
        defaults.set(false, forKey: Self.preferenceKey)
        cancelAll()
    }

    func schedule(journey: Journey, destinationName: String) {
        // Cancels only our own previous journey reminder. A generation token
        // prevents an older asynchronous permission check from restoring it.
        cancelAll()
        guard defaults.bool(forKey: Self.preferenceKey), journey.returnsAt > Date() else { return }
        targetJourney = journey
        targetDestinationName = destinationName
        let generation = scheduleGeneration
        schedulingTask = Task { [weak self] in
            guard let self else { return }
            let settings = await center.notificationSettings()
            guard !Task.isCancelled, generation == scheduleGeneration,
                  defaults.bool(forKey: Self.preferenceKey) else { return }
            guard Self.canDeliver(with: settings) else {
                defaults.set(false, forKey: Self.preferenceKey)
                cancelAll()
                return
            }
            let remaining = journey.returnsAt.timeIntervalSinceNow
            guard remaining > 0 else { return }

            let content = UNMutableNotificationContent()
            content.title = "看山的归来提醒"
            content.body = "这趟旅行到时间啦，回小屋看看这次的故事吧。"
            content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: "Sounds/arrival-notification.caf"))
            content.threadIdentifier = "kanshan-journeys"
            content.userInfo = ["journeyID": journey.id.uuidString,
                                "destinationName": String(destinationName.prefix(80))]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, remaining), repeats: false)
            let request = UNNotificationRequest(identifier: Self.requestID, content: content, trigger: trigger)
            do {
                try await center.add(request)
                // If cancellation happened while add() was suspended, do not
                // leave a stale request behind. New schedules use the same ID.
                if Task.isCancelled || generation != scheduleGeneration {
                    // A stale add may have completed after cancellation or
                    // replaced a newer request. Reconcile with the latest target.
                    if let latest = targetJourney, defaults.bool(forKey: Self.preferenceKey) {
                        schedule(journey: latest, destinationName: targetDestinationName)
                    } else {
                        center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
                    }
                    return
                }
            } catch {
                guard !Task.isCancelled, generation == scheduleGeneration else { return }
                defaults.set(false, forKey: Self.preferenceKey)
                cancelAll()
            }
        }
    }

    func cancelAll() {
        targetJourney = nil
        targetDestinationName = ""
        schedulingTask?.cancel()
        schedulingTask = nil
        scheduleGeneration = UUID()
        center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
        center.removeDeliveredNotifications(withIdentifiers: [Self.requestID])
    }

    private static func canDeliver(with settings: UNNotificationSettings) -> Bool {
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied, .notDetermined: return false
        @unknown default: return false
        }
    }
}
